import SceneKit

struct Pour: Decodable {
  let tiles: String
  let clears: String
  let from: Instant
  let spread: Double
  let flight: Double
  let gate: Double
  let apex: Double
  let spin: Double
  let style: String
  let power: Double
  let swell: Double
  let swellOvershoot: Double
}

struct Ring: Decodable {
  struct Circle: Decodable {
    let radius: Double
    let turn: Double
  }

  let centre: Position
  let circles: [Circle]
  let start: Double
  let size: Double
  let sway: Double
  let passes: String
  let clear: Double
  let gone: Instant
}

struct Hero: Decodable {
  let glyph: String
  let tap: String
  let style: String
  let swell: Double
  let settle: Double
  let settlePower: Double
  let over: Double
}

struct Browse: Decodable {
  let station: StationSpec
  let mouth: String
  let pour: Pour
  let ring: Ring
  let hero: Hero
}

private enum RingFit {
  static let fullTurn = 2 * Double.pi
}

private struct RingSeat {
  let circle: Ring.Circle
  let angle: Double
}

private struct RingPlan {
  let seats: [RingSeat]
  let hole: Double
}

private func chord(_ radius: Double, among seated: Int) -> Double { 2 * radius * sin(.pi / Double(seated)) }

private func ringPlan(_ ring: Ring, for count: Int) -> RingPlan {
  let radii = ring.circles.map(\.radius).sorted(by: >)
  let apart = ring.size * Square.diagonal
  guard let hole = radii.last, hole > 0 else { fatalError("beats.browse.ring needs at least one circle, each with a radius above 0") }
  if let pair = zip(radii, radii.dropFirst()).first(where: { $0 - $1 < apart }) {
    fatalError("two of the ring's circles, of radius \(pair.0) and \(pair.1), are closer than a symbol's box measures corner to corner, \(apart) m; spread beats.browse.ring circles or lower its size")
  }
  let around = radii.reduce(0, +)
  let shares = ring.circles.map { Double(count) * $0.radius / around }
  let spare = count - shares.reduce(0) { $0 + Int($1) }
  let topped = Set(shares.indices.sorted { shares[$0].truncatingRemainder(dividingBy: 1) > shares[$1].truncatingRemainder(dividingBy: 1) }.prefix(spare))
  let seats = zip(ring.circles, shares).enumerated().flatMap { index, pair -> [RingSeat] in
    let (circle, share) = pair
    let seated = Int(share) + (topped.contains(index) ? 1 : 0)
    if seated > 1, chord(circle.radius, among: seated) < apart {
      fatalError("the ring's circle of radius \(circle.radius) seats \(seated) symbols \(chord(circle.radius, among: seated)) m apart, closer than a symbol's box measures corner to corner, \(apart) m; widen beats.browse.ring circles or lower its size")
    }
    return (0..<seated).map { RingSeat(circle: circle, angle: RingFit.fullTurn * Double($0) / Double(seated)) }
  }.sorted { ($0.angle, $0.circle.radius) < ($1.angle, $1.circle.radius) }
  return RingPlan(seats: seats, hole: hole)
}

private func checkRing(_ ring: Ring, hole: Double, _ homes: [(Double) -> Vec], _ stage: Stage, _ ride: Ride, formed: Double, gone: Double) {
  let rail = stage.board.rail, centre = ring.centre.vec, half = ring.size / 2
  let whole = FrameView(rail, stage.look, at: formed)
  if let cut = homes.firstIndex(where: { !whole.holds($0(formed), extent: half) }) {
    fatalError("the ring's symbol \(cut) is outside the frame when the last one lands at \(formed) s; tighten beats.browse.ring circles or move its centre toward the middle of the frame")
  }
  let film = stage.look.film
  let step = 1 / (film.framesPerSecond * Double(film.samples.count))
  let behind = stride(from: gone, through: stage.board.seconds, by: step).first { eye(rail, at: $0).z < centre.z - ring.size } ?? stage.board.seconds
  for time in film.instants(from: gone, through: behind) {
    let view = FrameView(rail, stage.look, at: time)
    if let seen = homes.firstIndex(where: { !view.outside($0(time), extent: half) }) {
      fatalError("the ring's symbol \(seen) is still in the frame at \(time) s, after \(ring.gone.when) at \(gone) s; bring beats.browse.ring nearer the camera or widen its circles")
    }
  }
  let free = hole - ring.size * Square.diagonal / 2 - ring.clear
  let lens = hypot(rail.x - centre.x, rail.y - centre.y)
  if lens > free {
    fatalError("the camera passes \(lens) m from the ring's middle, and its inner circle leaves \(free) m free; move beats.browse.ring centre toward the rail")
  }
  let leaves = ride.leaving(ring.passes)
  guard ride.pose(leaves).position.z > centre.z, let crossing = stride(from: leaves, through: ride.landing(ring.passes), by: step).first(where: { ride.pose($0).position.z <= centre.z }) else {
    fatalError("hop \(ring.passes) does not carry the hat through the ring's plane at z \(centre.z)")
  }
  let pose = ride.pose(crossing)
  let reach = hypot(pose.position.x - centre.x, pose.position.y - centre.y) + pose.brim / 2
  if reach > free {
    fatalError("the hat crosses the ring's plane at \(crossing) s reaching \(reach) m from its middle (at \(pose.position), brim \(pose.brim)), and the inner circle leaves \(free) m free; steer hop \(ring.passes) with its via point")
  }
}

func browse(_ stage: Stage, _ beat: Browse, _ station: Station, _ ride: Ride, _ timeline: Timeline) -> [Update] {
  let root = stage.world.root
  let button = station.take.frame(beat.mouth)
  let mouth = Take.Point(x: button.x + button.width / 2, y: button.y + button.height / 2)
  let source = station.world(x: mouth.x, y: mouth.y, out: stage.look.cue.lift)
  let poured = timeline.time(beat.pour.from)
  let centre = beat.ring.centre.vec
  let ceiling = station.take.frame(beat.pour.clears).y
  let tiles = station.take.tiles(at: beat.pour.tiles).filter { $0.y >= 0 && $0.y + $0.height <= ceiling }
  func reach(_ tile: Take.Tile) -> Double { hypot(tile.x + tile.width / 2 - mouth.x, tile.y + tile.height / 2 - mouth.y) }
  let farthest = max(.ulpOfOne, tiles.map(reach).max() ?? 1)
  let flown = station.film(station.touch(beat.hero.tap).up)
  let plan = ringPlan(beat.ring, for: tiles.count)
  let home = { (index: Int, time: Double) -> Vec in
    let seat = plan.seats[index]
    let around = seat.angle + radians(beat.ring.start) + radians(seat.circle.turn) * (time - poured)
    return centre + Vec(cos(around), sin(around), 0) * seat.circle.radius + drift(time, seed: Double(index), stage.look.drift) * beat.ring.sway
  }
  let formed = poured + beat.pour.spread / station.spec.clip.speed + beat.pour.flight
  checkRing(beat.ring, hole: plan.hole, plan.seats.indices.map { index in { home(index, $0) } }, stage, ride, formed: formed, gone: timeline.time(beat.ring.gone))

  guard tiles.contains(where: { $0.text == beat.hero.glyph }) else { fatalError("take \(station.take.id) poured no \(beat.hero.glyph) at \(beat.pour.tiles)") }
  func drawn(_ text: String, _ style: String) -> SCNNode { stage.solid(text, style: style, for: "take \(station.take.id)") }

  let flyers = tiles.enumerated().map { index, tile -> Update in
    let plain = drawn(tile.text, beat.pour.style)
    let lit = tile.text == beat.hero.glyph ? drawn(tile.text, beat.hero.style) : nil
    [plain, lit].compactMap { $0 }.forEach { $0.isHidden = true; root.addChildNode($0) }
    let leaves = poured + beat.pour.spread * reach(tile) / farthest / station.spec.clip.speed
    return { time in
      let age = (time - leaves) / beat.pour.flight
      let shown = age >= 0
      let flared = lit != nil && time >= flown
      plain.isHidden = !shown || flared
      lit?.isHidden = !shown || !flared
      guard shown, let node = flared ? lit : plain else { return }
      let home = home(index, time)
      let eased = Ease.out(age, power: beat.pour.power)
      let gate = ride.mouth(time) + ride.up(time) * beat.pour.gate
      node.simdPosition = SIMD3<Float>(curve(source, gate, midpoint(gate, home) + Vec(0, beat.pour.apex, 0), home, eased))
      let pulse = flared ? mix(beat.hero.swell, beat.hero.settle, Ease.out(span(time, from: flown, for: beat.hero.over), power: beat.hero.settlePower)) : 1
      node.simdScale = SIMD3<Float>(repeating: Float(beat.ring.size * Ease.back(span(age, from: 0, for: beat.pour.swell), overshoot: beat.pour.swellOvershoot) * pulse))
      node.eulerAngles.y = CGFloat(beat.pour.spin * 2 * .pi * (1 - eased))
    }
  }
  return flyers
}
