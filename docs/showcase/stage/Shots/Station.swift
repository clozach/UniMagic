import SceneKit

struct Spring: Decodable {
  let hop: String
  let grow: Double
  let growPower: Double
  let small: Double
  let overshoot: Double
  let close: Double
  let closePower: Double
}

enum Entrance: Decodable {
  case standing
  case springs(Spring)

  private static let standingWord = "standing"
  private enum Key: String, CodingKey { case springs }

  init(from decoder: Decoder) throws {
    if let word = try? decoder.singleValueContainer().decode(String.self) {
      guard word == Entrance.standingWord else { throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "a station enters \"\(Entrance.standingWord)\" or {\"springs\": …}, not \"\(word)\"")) }
      self = .standing
    } else {
      self = .springs(try decoder.container(keyedBy: Key.self).decode(Spring.self, forKey: .springs))
    }
  }
}

struct StationSpec: Decodable {
  let clip: Clip
  let start: Double
  let at: Position
  let yaw: Double
  let lean: Double
  let enters: Entrance
  let seen: [Take.Mark]
}

struct Station {
  let name: String
  let spec: StationSpec
  let footage: Footage
  let phone: Phone

  var take: Take { footage.take }

  var normal: Vec { simd_normalize(Vec(phone.node.simdConvertVector(SIMD3<Float>(0, 0, 1), to: nil))) }

  func film(_ seconds: Double) -> Double { spec.clip.film(seconds, start: spec.start) }

  func onGlass(x: Double, y: Double, out: Double = 0) -> Vec { local(phone, x: x, y: y, screen: take.screen, above: out) }

  func world(x: Double, y: Double, out: Double = 0) -> Vec {
    Vec(phone.node.simdConvertPosition(SIMD3<Float>(onGlass(x: x, y: y, out: out)), to: nil))
  }

  var played: [Take.Touch] { take.touches.filter { spec.clip.plays($0.down...$0.up) } }

  func touch(_ name: String) -> Take.Touch {
    guard let found = played.first(where: { $0.name == name }) else {
      fatalError("station \(self.name) plays no touch named \(name) between \(spec.clip.from) and \(spec.clip.until) s of take \(take.id). Played: \(played.map(\.name))")
    }
    return found
  }

  var moments: [String: Double] {
    let touches = played.flatMap { [("\(name).\($0.name)", film($0.down)), ("\(name).\($0.name).up", film($0.up))] }
    let marks = (take.marks + spec.seen).filter { spec.clip.plays($0.at...$0.at) }.map { ("\(name).\($0.name)", film($0.at)) }
    return Dictionary(touches + marks, uniquingKeysWith: { first, _ in first })
  }

  var anchors: [String: Anchor] {
    Dictionary(take.touches.map { ("\(name).\($0.name)", Anchor(point: world(x: $0.x, y: $0.y), normal: normal)) }, uniquingKeysWith: { first, _ in first })
  }
}

func makeStation(_ stage: Stage, name: String, _ spec: StationSpec) -> (station: Station, update: Update) {
  let look = stage.look
  let footage = stage.footage(spec.clip.take)
  spec.clip.check(footage.take.video)
  for mark in spec.seen where mark.at < spec.clip.from || mark.at > spec.clip.until {
    fatalError("station \(name) says it saw \(mark.name) at \(mark.at) s of take \(footage.take.id), outside the clip \(spec.clip.from)–\(spec.clip.until)")
  }
  for touch in footage.take.touches where spec.clip.plays(touch.down...touch.down) != spec.clip.plays(touch.up...touch.up) {
    fatalError("station \(name) cuts the touch \(touch.name) (\(touch.down) to \(touch.up) s of take \(footage.take.id)) at the edge of its clip; move the clip's from or until off that touch")
  }
  let phone = makePhone(look, device: look.phone, cue: look.cue, screen: footage.take.screen)
  phone.node.simdPosition = SIMD3<Float>(spec.at.vec)
  phone.node.simdOrientation = turn(yaw: spec.yaw, lean: -spec.lean)
  stage.world.root.addChildNode(phone.node)
  let station = Station(name: name, spec: spec, footage: footage, phone: phone)
  let exposure = look.film.shutter / 2 / look.film.framesPerSecond
  let played = station.played
  checkCues(played, clip: spec.clip, cue: look.cue, station: name)
  return (station, { time in
    show(phone, footage, at: spec.clip.time(stage.frameStart(time) + exposure - spec.start))
    showCues(phone, played, screen: footage.take.screen, at: spec.clip.time(time - spec.start), speed: spec.clip.speed, cue: look.cue)
  })
}

func entrance(_ stage: Stage, _ station: Station, _ ride: Ride) -> Update {
  switch station.spec.enters {
  case .standing: return { _ in }
  case .springs(let spring):
    let node = station.phone.node
    let home = station.spec.at.vec
    let lands = ride.landing(spring.hop)
    let up = lands + spring.grow
    guard station.spec.start >= lands else {
      fatalError("station \(station.name) starts its clip at \(station.spec.start) s, before hop \(spring.hop) lands at \(lands) s and the phone springs out; set its start to the landing or later")
    }
    guard let first = station.played.map(\.down).min() else { fatalError("station \(station.name) plays no touch") }
    let firstCue = station.film(first) - stage.look.cue.lead
    guard up <= firstCue else { fatalError("station \(station.name) is fully up at \(up) s, after its first touch cue at \(firstCue) s; land hop \(spring.hop) earlier or grow faster") }
    let source = ride.mouth(lands)
    let returns = ride.leavesAgain(spring.hop)
    guard let last = station.played.map(\.up).max(), station.film(last) <= returns else {
      fatalError("station \(station.name) goes back into the hat at \(returns) s, before its last touch is over; send the hop after \(spring.hop) later")
    }
    return { time in
      let grown = span(time, from: lands, for: spring.grow)
      let closed = Ease.into(span(time, from: returns, for: spring.close), power: spring.closePower)
      node.isHidden = time < lands || closed >= 1
      node.simdPosition = SIMD3<Float>(mix(mix(source, home, Ease.out(grown, power: spring.growPower)), ride.mouth(time), closed))
      node.simdScale = SIMD3<Float>(repeating: Float(mix(spring.small, 1, Ease.back(grown, overshoot: spring.overshoot)) * (1 - closed)))
    }
  }
}

func facing(_ node: SCNNode, _ stage: Stage, at time: Double, sway degrees: Double) {
  node.simdLook(at: SIMD3<Float>(eye(stage.board.rail, at: time)), up: SIMD3<Float>(0, 1, 0), localFront: SIMD3<Float>(0, 0, 1))
  node.simdOrientation = node.simdOrientation * turn(yaw: degrees)
}
