import SceneKit

private enum Limits {
  static let sway = 20.0
}

struct Hover: Decodable {
  let size: Double
  let small: Double
  let perch: Double
  let flight: Double
  let apex: Double
  let power: Double
}

struct Sway: Decodable {
  let degrees: Double
  let rate: Double
  let bob: Double
}

struct Drop: Decodable {
  let from: Instant
  let into: Instant
  let power: Double
}

struct Homecoming: Decodable {
  let from: Instant
  let tiles: String
  let over: Double
  let size: Double
  let small: Double
  let apex: Double
  let out: Double
  let power: Double
}

struct Teach: Decodable {
  let station: StationSpec
  let tiles: String
  let glyph: String
  let style: String
  let lifts: Instant
  let hover: Hover
  let sway: Sway
  let drop: Drop
  let returns: Homecoming
}

private enum Follows {
  case notBefore
  case after
}

private enum Flight {
  case hidden
  case lifting(Double)
  case hovering
  case dropping(Double)
  case returning(Double)
}

private struct Times {
  let lifts: Double
  let lifted: Double
  let drops: Double
  let dropped: Double
  let returns: Double
  let returned: Double

  func flight(at time: Double) -> Flight {
    if time < lifts || (time >= dropped && time < returns) || time >= returned { return .hidden }
    if time < lifted { return .lifting(span(time, from: lifts, for: lifted - lifts)) }
    if time < drops { return .hovering }
    if time < dropped { return .dropping(span(time, from: drops, for: dropped - drops)) }
    return .returning(span(time, from: returns, for: returned - returns))
  }

  func check() {
    let steps: [(does: String, at: Double, follows: Follows)] = [
      ("lifts", lifts, .notBefore), ("hovers", lifted, .notBefore), ("drops", drops, .notBefore),
      ("is in the hat", dropped, .after), ("comes back out", returns, .notBefore), ("is on its tile", returned, .notBefore),
    ]
    for (a, b) in zip(steps, steps.dropFirst()) {
      switch b.follows {
      case .notBefore where b.at < a.at: fatalError("the teach glyph \(b.does) at \(b.at) s, before it \(a.does) at \(a.at) s; change beats.teach")
      case .after where b.at <= a.at: fatalError("the teach glyph \(b.does) at \(b.at) s, which is not after it \(a.does) at \(a.at) s; change beats.teach")
      case .notBefore, .after: continue
      }
    }
  }
}

private func centre(of glyph: String, in take: Take, at read: String, on station: Station, lift: Double) -> Vec {
  guard let tile = take.tiles(at: read).first(where: { $0.text == glyph }) else { fatalError("take \(take.id) shows no \(glyph) at \(read)") }
  return station.world(x: tile.x + tile.width / 2, y: tile.y + tile.height / 2, out: lift)
}

func teach(_ stage: Stage, _ beat: Teach, _ station: Station, _ ride: Ride, _ timeline: Timeline) -> [Update] {
  guard beat.sway.degrees <= Limits.sway else { fatalError("the teach glyph sways \(beat.sway.degrees)°; at most \(Limits.sway)° keeps its face to the camera") }
  let node = stage.solid(beat.glyph, style: beat.style, for: "beats.teach.glyph")
  node.isHidden = true
  stage.world.root.addChildNode(node)
  let source = centre(of: beat.glyph, in: station.take, at: beat.tiles, on: station, lift: stage.look.cue.lift)
  let target = centre(of: beat.glyph, in: station.take, at: beat.returns.tiles, on: station, lift: stage.look.cue.lift)
  let lifts = timeline.time(beat.lifts)
  let returns = timeline.time(beat.returns.from)
  let times = Times(lifts: lifts, lifted: lifts + beat.hover.flight, drops: timeline.time(beat.drop.from), dropped: timeline.time(beat.drop.into), returns: returns, returned: returns + beat.returns.over)
  times.check()

  func hovering(_ time: Double) -> Vec {
    ride.mouth(time) + ride.up(time) * (beat.hover.perch * ride.radius(time) + beat.hover.size / 2) + Vec(0, sin(time * beat.sway.rate * 2 * .pi) * beat.sway.bob, 0)
  }

  return [{ time in
    let place: Vec
    let size: Double
    switch times.flight(at: time) {
    case .hidden:
      node.isHidden = true
      return
    case .lifting(let progress):
      let end = hovering(time)
      let eased = Ease.out(progress, power: beat.hover.power)
      place = curve(source, source + station.normal * beat.hover.apex, midpoint(source, end) + Vec(0, beat.hover.apex, 0), end, eased)
      size = mix(beat.hover.small, beat.hover.size, eased)
    case .hovering:
      place = hovering(time)
      size = beat.hover.size
    case .dropping(let progress):
      place = mix(hovering(time), ride.mouth(time), Ease.into(progress, power: beat.drop.power))
      size = beat.hover.size * (1 - Ease.into(progress, power: beat.drop.power))
    case .returning(let progress):
      let mouth = ride.mouth(time)
      place = curve(mouth, mouth + ride.up(time) * beat.returns.apex, target + station.normal * beat.returns.out, target, Ease.inOut(progress, power: beat.returns.power))
      size = mix(beat.returns.small, beat.returns.size, sin(.pi * progress))
    }
    node.isHidden = false
    node.simdPosition = SIMD3<Float>(place)
    node.simdScale = SIMD3<Float>(repeating: Float(size))
    facing(node, stage, at: time, sway: beat.sway.degrees * sin(time * beat.sway.rate * 2 * .pi))
  }]
}
