import SceneKit

enum HopPath: Decodable {
  case arc(Double)
  case via(Vec)

  private enum Key: String, CodingKey { case arc, via }

  init(from decoder: Decoder) throws {
    let box = try decoder.container(keyedBy: Key.self)
    if let height = try box.decodeIfPresent(Double.self, forKey: .arc) {
      self = .arc(height)
    } else {
      guard let point = threeVec(try box.decode([Double].self, forKey: .via)) else { throw DecodingError.dataCorruptedError(forKey: .via, in: box, debugDescription: "a hop's via point needs x, y and z") }
      self = .via(point)
    }
  }

  func point(from start: Vec, to end: Vec, _ progress: Double) -> Vec {
    switch self {
    case .arc(let height): return mix(start, end, progress) + Vec(0, sin(.pi * progress) * height, 0)
    case .via(let around):
      let left = 1 - progress
      return start * (left * left) + around * (2 * left * progress) + end * (progress * progress)
    }
  }
}

enum Departure: Decodable {
  case at(String)
  case afterLanding(String)

  private enum Key: String, CodingKey { case lands }

  init(from decoder: Decoder) throws {
    if let box = try? decoder.container(keyedBy: Key.self) {
      self = .afterLanding(try box.decode(String.self, forKey: .lands))
    } else {
      self = .at(try decoder.singleValueContainer().decode(String.self))
    }
  }
}

struct Hop: Decodable {
  let name: String
  let when: Departure
  let delay: Double
  let over: Double
  let place: Place
  let brim: Double
  let lean: Double
  let roll: Double
  let yaw: Double
  let path: HopPath
}

enum Puff: Decodable {
  case at(Instant)
  case landing(String)
  case leaving(String)

  private enum Key: String, CodingKey { case lands, leaves }

  init(from decoder: Decoder) throws {
    let box = try decoder.container(keyedBy: Key.self)
    if let hop = try box.decodeIfPresent(String.self, forKey: .lands) {
      self = .landing(hop)
    } else if let hop = try box.decodeIfPresent(String.self, forKey: .leaves) {
      self = .leaving(hop)
    } else {
      self = .at(try Instant(from: decoder))
    }
  }
}

struct HatGlow: Decodable {
  let day: Double
  let flare: Double
  let night: Double
  let lands: String
  let rise: Double
  let settle: Double
  let power: Double

  func levels(landing: Double) -> [Level] {
    [Level(at: 0, value: day), Level(at: landing, value: day), Level(at: landing + rise, value: flare), Level(at: landing + rise + settle, value: night)]
  }
}

struct Journey: Decodable {
  let hops: [Hop]
  let puffs: [Puff]
  let glow: HatGlow
  let power: Double
  let brimOvershoot: Double
}

struct HatPose {
  let position: Vec
  let brim: Double
  let lean: Double
  let roll: Double
  let yaw: Double
}

struct Ride {
  let pose: (Double) -> HatPose
  let mouth: (Double) -> Vec
  let up: (Double) -> Vec
  let radius: (Double) -> Double
  let leaving: (String) -> Double
  let landing: (String) -> Double
  let leavesAgain: (String) -> Double
  let night: (Double) -> Double
  let update: Update
}

private typealias Leg = (start: Double, hop: Hop, pose: HatPose)

private func planLegs(_ hops: [Hop], _ timeline: Timeline) -> [Leg] {
  guard Set(hops.map(\.name)).count == hops.count else { fatalError("the hat's journey names a hop twice: \(hops.map(\.name))") }
  return hops.reduce(into: [Leg]()) { legs, hop in
    let base: Double
    switch hop.when {
    case .at(let moment): base = timeline.time(moment)
    case .afterLanding(let name):
      guard let earlier = legs.first(where: { $0.hop.name == name }) else { fatalError("hop \(hop.name) leaves after hop \(name) lands, but no earlier hop has that name. Earlier: \(legs.map(\.hop.name))") }
      base = earlier.start + earlier.hop.over
    }
    legs.append((start: base + hop.delay, hop: hop, pose: HatPose(position: timeline.point(hop.place), brim: hop.brim, lean: hop.lean, roll: hop.roll, yaw: hop.yaw)))
  }
}

func makeRide(_ stage: Stage, _ journey: Journey, _ timeline: Timeline, alsoPuffs: ((String) -> Double) -> [Double]) -> Ride {
  let hat = makeHat(stage.world)
  stage.world.root.addChildNode(hat.node)
  let legs = planLegs(journey.hops, timeline)
  guard let first = legs.first else { fatalError("the hat's journey has no hops") }
  for (a, b) in zip(legs, legs.dropFirst()) where b.start < a.start + a.hop.over { fatalError("the hat's hop at \(b.start) starts before the hop at \(a.start) is over") }

  func place(_ name: String) -> Int {
    guard let index = legs.firstIndex(where: { $0.hop.name == name }) else { fatalError("the hat's journey has no hop named \(name); it has \(legs.map(\.hop.name))") }
    return index
  }

  let leaving: (String) -> Double = { legs[place($0)].start }
  let landing: (String) -> Double = { legs[place($0)].start + legs[place($0)].hop.over }
  let leavesAgain: (String) -> Double = { name in
    let next = place(name) + 1
    guard legs.indices.contains(next) else { fatalError("hop \(name) is the hat's last, so the hat never leaves the place it lands") }
    return legs[next].start
  }
  let falls = landing(stage.board.night.lands) + stage.board.night.delay
  let night: (Double) -> Double = { Ease.inOut(span($0, from: falls, for: stage.board.night.over), power: stage.board.night.power) }
  let puffs = (journey.puffs.map { puff -> Double in
    switch puff {
    case .at(let instant): return timeline.time(instant)
    case .landing(let hop): return landing(hop)
    case .leaving(let hop): return leaving(hop)
    }
  } + alsoPuffs(landing)).sorted()
  let glow = journey.glow.levels(landing: landing(journey.glow.lands))

  func pose(_ time: Double) -> HatPose {
    guard let index = legs.lastIndex(where: { $0.start <= time }) else {
      return HatPose(position: first.pose.position, brim: 0, lean: first.pose.lean, roll: first.pose.roll, yaw: first.pose.yaw)
    }
    let leg = legs[index]
    let progress = span(time, from: leg.start, for: leg.hop.over)
    guard index > 0 else {
      return HatPose(position: leg.pose.position, brim: leg.pose.brim * Ease.back(progress, overshoot: journey.brimOvershoot), lean: leg.pose.lean, roll: leg.pose.roll, yaw: leg.pose.yaw)
    }
    let from = legs[index - 1].pose
    let eased = Ease.inOut(progress, power: journey.power)
    return HatPose(position: leg.hop.path.point(from: from.position, to: leg.pose.position, eased), brim: mix(from.brim, leg.pose.brim, eased),
                   lean: mix(from.lean, leg.pose.lean, eased), roll: mix(from.roll, leg.pose.roll, eased), yaw: mix(from.yaw, leg.pose.yaw, eased))
  }

  func facing(_ pose: HatPose) -> simd_quatf { turn(yaw: pose.yaw, lean: pose.lean, roll: pose.roll) }

  return Ride(pose: pose, mouth: { pose($0).position }, up: { Vec(facing(pose($0)).act(SIMD3<Float>(0, 1, 0))) }, radius: { pose($0).brim / 2 / hat.brim },
              leaving: leaving, landing: landing, leavesAgain: leavesAgain, night: night) { time in
    let now = pose(time)
    hat.node.isHidden = now.brim <= 0
    hat.node.simdPosition = SIMD3<Float>(now.position)
    hat.node.simdOrientation = facing(now)
    hat.node.simdScale = SIMD3<Float>(repeating: Float(now.brim / 2 / hat.brim))
    hat.animate(HatState(puff: puffs.last(where: { $0 <= time }).map { time - $0 }, glow: level(glow, at: time, power: journey.glow.power), night: night(time), twinkle: time))
  }
}
