import Foundation
import simd

struct BurstBounds: Decodable {
  let low: Double
  let high: Double

  private enum Keys: String, CodingKey { case low, high }

  init(from decoder: Decoder) throws {
    let box = try decoder.container(keyedBy: Keys.self)
    low = try box.decode(Double.self, forKey: .low)
    high = try box.decode(Double.self, forKey: .high)
    guard low <= high else { throw DecodingError.dataCorruptedError(forKey: .high, in: box, debugDescription: "high \(high) is below low \(low)") }
  }

  func pick(_ dice: inout Dice) -> Double { dice.between(low, high) }

  func share(_ x: Double) -> Double { mix(low, high, x) }

  func holds(_ value: Double) -> Bool { value >= low && value <= high }
}

struct BurstCharacter: Decodable {
  let hexseq: String
  let colour: String
}

struct BurstTokens: Decodable {
  struct Push: Decodable {
    let start: BurstBounds
    let pull: BurstBounds
    let lift: Double
  }

  struct Tumble: Decodable {
    let yaw: Double
    let pitch: Double
    let rate: BurstBounds
    let spin: BurstBounds
    let pitchBeat: Double
  }

  let characters: [BurstCharacter]
  let reserved: [String]
  let count: BurstBounds
  let launches: BurstBounds
  let behind: BurstBounds
  let speed: BurstBounds
  let offset: BurstBounds
  let spread: BurstBounds
  let arc: BurstBounds
  let push: Push
  let height: BurstBounds
  let clearance: Double
  let rimGap: Double
  let tumble: Tumble
  let seed: UInt64
}

struct BurstGlyph {
  let symbol: String
  let font: String
  let colour: String
}

struct BurstSway {
  let yaw: Double
  let pitch: Double
  let rate: Double
  let yawPhase: Double
  let pitchPhase: Double
  let spin: Double
  let pitchBeat: Double
}

struct BurstFlight {
  let glyph: BurstGlyph
  let launch: Double
  let startDepth: Double
  let speed: Double
  let side: SIMD2<Double>
  let offset: Double
  let slope: Double
  let push: SIMD2<Double>
  let pushStart: Double
  let pull: Double
  let height: Double
  let sway: BurstSway
}

struct BurstMouth {
  let centre: Vec
  let radius: Double
}

enum BurstShape {
  static let reach = 0.5.squareRoot()
  static let golden = (5.0.squareRoot() - 1) / 2
}

private func unit(_ v: SIMD2<Double>) -> SIMD2<Double> { v / simd_length(v) }

func planFlights(_ glyphs: [BurstGlyph], _ t: BurstTokens, mouth: BurstMouth, rail: Rail) -> [BurstFlight] {
  var dice = Dice(t.seed)
  let last = Double(max(1, glyphs.count - 1))
  return glyphs.enumerated().map { index, glyph in
    let launch = t.launches.share(Double(index) / last)
    let angle = radians(t.arc.share((Double(index) * BurstShape.golden).truncatingRemainder(dividingBy: 1)))
    let side = SIMD2<Double>(cos(angle), sin(angle))
    let offset = t.offset.pick(&dice)
    let room = min(mouth.radius - t.rimGap - offset, offset - t.clearance) / BurstShape.reach
    guard room > 0 else { fatalError("tokens/opening.json: offset \(offset) leaves no room inside a mouth of radius \(mouth.radius); narrow offset, clearance or rimGap") }
    let sway = BurstSway(yaw: radians(t.tumble.yaw), pitch: radians(t.tumble.pitch), rate: t.tumble.rate.pick(&dice),
                         yawPhase: dice.between(0, 2 * .pi), pitchPhase: dice.between(0, 2 * .pi), spin: radians(t.tumble.spin.pick(&dice)), pitchBeat: t.tumble.pitchBeat)
    return BurstFlight(glyph: glyph, launch: launch, startDepth: travel(rail, at: launch) + t.behind.pick(&dice), speed: t.speed.pick(&dice), side: side,
                       offset: offset, slope: tan(radians(t.spread.pick(&dice))), push: unit(side + SIMD2<Double>(0, t.push.lift)),
                       pushStart: t.push.start.pick(&dice), pull: t.push.pull.pick(&dice), height: min(t.height.pick(&dice), room), sway: sway)
  }
}

func burstCentre(_ flight: BurstFlight, _ mouth: BurstMouth, at time: Double) -> Vec {
  let depth = flight.startDepth - flight.speed * (time - flight.launch)
  let out = max(0, mouth.centre.z - depth)
  let radial = flight.side * (flight.offset + flight.slope * out) + flight.push * (flight.pull * pow(max(0, time - flight.pushStart), 2))
  return Vec(mouth.centre.x + radial.x, mouth.centre.y + radial.y, depth)
}

func burstTurn(_ flight: BurstFlight, at time: Double) -> simd_quatf {
  let age = time - flight.launch
  let s = flight.sway
  let yaw = s.yaw * sin(s.rate * age + s.yawPhase)
  let pitch = s.pitch * sin(s.rate * s.pitchBeat * age + s.pitchPhase)
  return simd_quatf(angle: Float(yaw), axis: SIMD3<Float>(0, 1, 0)) * simd_quatf(angle: Float(pitch), axis: SIMD3<Float>(1, 0, 0))
    * simd_quatf(angle: Float(s.spin * age), axis: SIMD3<Float>(0, 0, 1))
}
