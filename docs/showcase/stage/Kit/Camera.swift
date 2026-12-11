import Foundation
import SceneKit

enum Tie: Decodable {
  case lands(hop: String)
  case leaves(hop: String)
  case ends
}

struct Stop: Decodable {
  let at: Double
  let z: Double
  let speed: Double
  let focus: Double
  let tied: Tie?
}

struct Rail: Decodable {
  let x: Double
  let y: Double
  let pitch: Double
  let stops: [Stop]
}

struct Pose {
  let position: Vec
  let target: Vec
  let fieldOfView: Double
  let focus: Double
}

private enum Quintic {
  static func fromPlace(_ s: Double) -> Double { 1 - 10 * pow(s, 3) + 15 * pow(s, 4) - 6 * pow(s, 5) }
  static func fromSpeed(_ s: Double) -> Double { s - 6 * pow(s, 3) + 8 * pow(s, 4) - 3 * pow(s, 5) }
  static func toPlace(_ s: Double) -> Double { 10 * pow(s, 3) - 15 * pow(s, 4) + 6 * pow(s, 5) }
  static func toSpeed(_ s: Double) -> Double { -4 * pow(s, 3) + 7 * pow(s, 4) - 3 * pow(s, 5) }
}

func travel(_ rail: Rail, at time: Double) -> Double {
  guard let first = rail.stops.first, let last = rail.stops.last else { fatalError("the rail has no stops") }
  if time <= first.at { return first.z - first.speed * (time - first.at) }
  if time >= last.at { return last.z - last.speed * (time - last.at) }
  for (a, b) in zip(rail.stops, rail.stops.dropFirst()) where time <= b.at {
    let length = b.at - a.at
    let s = (time - a.at) / length
    return Quintic.fromPlace(s) * a.z + Quintic.fromSpeed(s) * length * -a.speed + Quintic.toPlace(s) * b.z + Quintic.toSpeed(s) * length * -b.speed
  }
  return last.z
}

func checkRail(_ rail: Rail, seconds: Double, framesPerSecond: Double) {
  let frames = Int((seconds * framesPerSecond).rounded())
  for (a, b) in zip(rail.stops, rail.stops.dropFirst()) where b.at <= a.at { fatalError("rail stops are out of order at \(b.at)") }
  for frame in 1...max(1, frames) {
    let before = travel(rail, at: Double(frame - 1) / framesPerSecond), now = travel(rail, at: Double(frame) / framesPerSecond)
    if now > before { fatalError("the camera moves backwards at \(Double(frame) / framesPerSecond) s; change the rail's stops") }
  }
}

func checkTies(_ rail: Rail, landing: (String) -> Double, leaving: (String) -> Double, ends: Double, slack: Double) {
  for stop in rail.stops {
    guard let tied = stop.tied else { continue }
    let event: Double, name: String
    switch tied {
    case .lands(let hop): (event, name) = (landing(hop), "hop \(hop) lands")
    case .leaves(let hop): (event, name) = (leaving(hop), "hop \(hop) leaves")
    case .ends: (event, name) = (ends, "the film ends")
    }
    if abs(stop.at - event) > slack { fatalError("the rail stop at \(stop.at) s is tied to when \(name), which is \(event) s; set its at to that") }
  }
}

func eye(_ rail: Rail, at time: Double) -> Vec { Vec(rail.x, rail.y, travel(rail, at: time)) }

func pose(_ rail: Rail, at time: Double, lens: Look.Lens) -> Pose {
  let position = eye(rail, at: time)
  let pitch = radians(rail.pitch)
  let focus = level(rail.stops.map { Level(at: $0.at, value: $0.focus) }, at: time, power: lens.focusPower)
  return Pose(position: position, target: position + Vec(0, sin(pitch), -cos(pitch)), fieldOfView: lens.fieldOfView, focus: focus)
}

func place(_ world: World, _ pose: Pose) {
  world.cameraNode.simdPosition = SIMD3<Float>(pose.position)
  world.cameraNode.simdLook(at: SIMD3<Float>(pose.target), up: SIMD3<Float>(0, 1, 0), localFront: SIMD3<Float>(0, 0, -1))
  world.camera.fieldOfView = CGFloat(pose.fieldOfView)
  world.camera.focusDistance = CGFloat(pose.focus)
}
