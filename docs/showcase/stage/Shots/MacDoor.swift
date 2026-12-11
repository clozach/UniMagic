import SceneKit

struct DoorClearance: Decodable {
  let reach: Double
  let below: Double
  let lens: Double
  let hidden: ZeroOrMore
}

struct Door: Decodable {
  struct Pillars: Decodable {
    let across: [Double]
    let base: Double
    let rise: Double
    let tall: AtLeastOne
    let turn: Double
  }

  struct Lintel: Decodable {
    let half: Double
    let rows: [Double]
  }

  let passes: String
  let after: Double
  let stagger: Double
  let flight: Double
  let out: Double
  let lead: Double
  let z: Double
  let pillars: Pillars
  let lintel: Lintel
  let small: Double
  let size: Double
  let style: String
  let power: Double
  let swell: Double
  let overshoot: Double
  let clear: DoorClearance
}

struct MacGlass {
  let panel: Panel
  let take: MacTake

  var facing: simd_quatf { panel.node.simdOrientation }
  var normal: Vec { Vec(facing.act(SIMD3<Float>(0, 0, 1))) }

  func tile(_ index: Int) -> Vec {
    let centre = take.centre(index)
    return Vec(panel.node.simdConvertPosition(SIMD3<Float>(panel.point(centre.x, centre.y, 0)), to: nil))
  }
}

private struct Seat {
  let at: Vec
  let yaw: Double
}

private func corner(_ door: Door) -> Double { door.size * Square.diagonal / 2 }

private func seats(_ door: Door, for count: Int) -> [Seat] {
  let pillars = door.pillars
  let side = { (sign: Double) -> [Seat] in
    (0..<pillars.tall.count).flatMap { row in
      pillars.across.map { Seat(at: Vec(sign * $0, pillars.base + Double(row) * pillars.rise, door.z), yaw: -sign * pillars.turn) }
    }
  }
  let left = side(-1), right = Array(side(1).reversed())
  let over = count - left.count - right.count, rows = door.lintel.rows
  guard !pillars.across.isEmpty, !rows.isEmpty, over >= 2 * rows.count else {
    fatalError("the Mac door has \(count) tiles for two pillars of \(left.count) and \(rows.count) lintel rows; each row needs at least 2. Lower beats.mac.door pillars tall or across")
  }
  let widest = over / rows.count + (over % rows.count > 0 ? 1 : 0)
  let pitch = 2 * door.lintel.half / Double(widest - 1)
  let beam = rows.enumerated().flatMap { index, y -> [Seat] in
    let seated = over / rows.count + (index < over % rows.count ? 1 : 0)
    return (0..<seated).map { Seat(at: Vec((Double($0) - Double(seated - 1) / 2) * pitch, y, door.z), yaw: 0) }
  }.sorted { ($0.at.x, -$0.at.y) < ($1.at.x, -$1.at.y) }
  let all = left + beam + right
  for (index, seat) in all.enumerated() {
    if let near = all[(index + 1)...].first(where: { abs($0.at.x - seat.at.x) < door.size && abs($0.at.y - seat.at.y) < door.size }) {
      fatalError("two of the Mac door's seats, at \(seat.at) and \(near.at), are less than a tile's size \(door.size) apart both across and up, so their tiles would overlap; spread beats.mac.door pillars and lintel")
    }
  }
  return all
}

private func around(_ glass: MacGlass, _ tiles: [MacTake.Tile]) -> [MacTake.Tile] {
  let centres = tiles.map { glass.take.centre($0.index) }
  let middle = (x: centres.map(\.x).reduce(0, +) / Double(tiles.count), y: centres.map(\.y).reduce(0, +) / Double(tiles.count))
  let angle = { (tile: MacTake.Tile) -> Double in
    let centre = glass.take.centre(tile.index)
    let swept = atan2(-(centre.x - middle.x), centre.y - middle.y)
    return swept < 0 ? swept + 2 * .pi : swept
  }
  return tiles.sorted { (angle($0), $0.index) < (angle($1), $1.index) }
}

private func checkClear(_ seat: Vec, _ tile: MacTake.Tile, _ door: Door, _ ride: Ride, instants: [Double], eye: (Double) -> Vec) {
  for time in instants {
    let pose = ride.pose(time)
    let radius = pose.brim / 2
    let body = pose.position - ride.up(time) * (door.clear.below * radius)
    let reach = door.clear.reach * radius
    let gap = simd_length(seat - body) - reach - corner(door)
    if gap < 0 {
      fatalError("the Mac tile \(tile.index) \(tile.name) is \(String(format: "%.2f", -gap)) m inside the hat's path at \(String(format: "%.2f", time)) s; widen or raise beats.mac.door")
    }
    let toHat = body - eye(time), toTile = seat - eye(time)
    let hatAway = simd_length(toHat), tileAway = simd_length(toTile)
    guard toTile.z < 0, tileAway < hatAway else { continue }
    let apart = acos(max(-1, min(1, simd_dot(toHat, toTile) / (hatAway * tileAway))))
    let needed = asin(min(1, reach / hatAway)) + asin(min(1, corner(door) / tileAway))
    if apart < needed {
      fatalError("the Mac tile \(tile.index) \(tile.name) stands between the camera and the hat at \(String(format: "%.2f", time)) s, \(String(format: "%.1f", degrees(needed - apart)))° inside its outline; widen or raise beats.mac.door")
    }
  }
}

private func hides(_ seat: Vec, _ door: Door, _ ride: Ride, at time: Double, eye: Vec) -> Bool {
  let pose = ride.pose(time)
  let radius = pose.brim / 2
  let toHat = pose.position - ride.up(time) * (door.clear.below * radius) - eye, toTile = seat - eye
  let hatAway = simd_length(toHat), tileAway = simd_length(toTile)
  guard radius > 0, hatAway < tileAway else { return false }
  let apart = acos(max(-1, min(1, simd_dot(toHat, toTile) / (hatAway * tileAway))))
  return apart < asin(min(1, door.clear.reach * radius / hatAway)) + asin(min(1, corner(door) / tileAway))
}

private func checkStanding(_ seated: [(tile: MacTake.Tile, seat: Seat)], _ door: Door, _ ride: Ride, _ stage: Stage, stands: Double) {
  let rail = stage.board.rail
  let leaves = ride.leaving(door.passes), lands = ride.landing(door.passes)
  if stands > leaves {
    fatalError("the Mac door is still landing at \(stands) s when the hat leaves on hop \(door.passes) at \(leaves) s; lift its tiles sooner with beats.mac.door after, or shorten their flight")
  }
  if travel(rail, at: lands) > door.z {
    fatalError("the camera is still in front of the Mac door at z \(door.z) when hop \(door.passes) lands at \(lands) s; bring beats.mac.door z nearer than \(travel(rail, at: lands))")
  }
  let view = FrameView(rail, stage.look, at: stands)
  for (tile, seat) in seated {
    guard view.holds(seat.at, extent: door.size / 2) else {
      fatalError("the Mac tile \(tile.index) \(tile.name) lands outside the frame when the door stands at \(String(format: "%.2f", stands)) s; narrow or lower beats.mac.door")
    }
    let pass = simd_length(SIMD2<Double>(seat.at.x - rail.x, seat.at.y - rail.y)) - corner(door)
    if pass < door.clear.lens {
      fatalError("the Mac tile \(tile.index) \(tile.name) passes \(String(format: "%.2f", pass)) m from the lens as the camera goes through the door; beats.mac.door clear.lens asks for \(door.clear.lens) m. Widen or raise the door")
    }
  }
  for time in [stands, leaves] {
    let hidden = seated.filter { hides($0.seat.at, door, ride, at: time, eye: eye(rail, at: time)) }
    if hidden.count > door.clear.hidden.count {
      fatalError("the hat hides \(hidden.count) of the Mac door's tiles at \(String(format: "%.2f", time)) s (\(hidden.map(\.tile.name))); beats.mac.door clear.hidden allows \(door.clear.hidden.count). Move the door clear of the hat")
    }
  }
}

func macDoor(_ stage: Stage, _ door: Door, _ glass: MacGlass, _ ride: Ride, lifts: Double, skipping dive: Int) -> (updates: [Update], lifted: Double) {
  let tiles = around(glass, glass.take.tiles.tiles.filter { $0.index != dive })
  let seated = zip(tiles, seats(door, for: tiles.count)).map { (tile: $0, seat: $1) }
  let lifted = lifts + door.stagger * Double(max(0, tiles.count - 1))
  checkStanding(seated, door, ride, stage, stands: lifted + door.flight)
  let instants = stage.look.film.instants(from: ride.leaving(door.passes), through: ride.landing(door.passes))
  let eye = { (time: Double) in eye(stage.board.rail, at: time) }
  return (seated.enumerated().map { order, pair -> Update in
    let (tile, seat) = pair
    checkClear(seat.at, tile, door, ride, instants: instants, eye: eye)
    let node = stage.solid(tile.text, style: door.style, for: "the Mac take's tile \(tile.index) \(tile.code) \(tile.name)")
    node.isHidden = true
    stage.world.root.addChildNode(node)
    let from = glass.tile(tile.index)
    let leaves = lifts + door.stagger * Double(order)
    let facing = glass.facing, normal = glass.normal
    let settled = turn(yaw: seat.yaw)
    return { time in
      let age = (time - leaves) / door.flight
      node.isHidden = age < 0
      if node.isHidden { return }
      let eased = Ease.inOut(age, power: door.power)
      node.simdPosition = SIMD3<Float>(curve(from, from + normal * door.out, seat.at + Vec(0, 0, door.lead), seat.at, eased))
      node.simdOrientation = simd_slerp(facing, settled, Float(eased))
      node.simdScale = SIMD3<Float>(repeating: Float(mix(door.small, door.size, eased) * Ease.back(span(age, from: 0, for: door.swell), overshoot: door.overshoot)))
    }
  }, lifted)
}
