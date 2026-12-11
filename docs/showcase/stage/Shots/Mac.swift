import ImageIO
import SceneKit

struct Picker: Decodable {
  let at: Position
  let yaw: Double
  let lean: Double
  let height: Double
  let grow: Double
  let growPower: Double
  let overshoot: Double
  let lingers: Double
  let close: Double
  let closePower: Double
}

struct MacGilding: Decodable {
  let from: Double
  let over: Double
}

struct Dive: Decodable {
  let tile: Int
  let into: String
  let after: Double
  let slack: Double
  let style: String
  let small: Double
  let size: Double
  let flight: Double
  let out: Double
  let apex: Double
  let rolls: Double
  let peak: Double
  let power: Double
  let gold: MacGilding
}

struct Mac: Decodable {
  let take: String
  let picker: Picker
  let keys: Keys
  let door: Door
  let dive: Dive
}

private enum Shape {
  static let fullTurn = 360.0
}

private func picture(_ url: URL) -> CGImage {
  guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fatalError("no picture at \(url.path)") }
  return image
}

private func screens(_ shown: [MacShown], _ take: MacTake, folder: URL) -> [(at: Double, image: CGImage)] {
  let files = Dictionary(uniqueKeysWithValues: take.stills.map { ($0.name, $0.file) })
  return shown.map { show in
    guard let file = files[show.picture] else { fatalError("the Mac beat shows \(show.picture), which the Mac take does not have. Known: \(files.keys.sorted())") }
    return (show.at, picture(folder.appendingPathComponent(file)))
  }
}

private func gilded(_ stage: Stage, _ tile: MacTake.Tile, from: String, to: String) -> (node: SCNNode, gild: (Double) -> Void) {
  let look = stage.look
  let shared = stage.world.style(from)
  let face = shared.face.copy() as! SCNMaterial, side = shared.side.copy() as! SCNMaterial
  let node = stage.solid(tile.text, style: SolidStyle(face: face, side: side), for: "the Mac take's dive tile \(tile.index) \(tile.code) \(tile.name)")
  let plain = look.colour(from), gold = look.colour(to)
  return (node, { amount in
    let tint = plain.mixed(gold, amount)
    face.diffuse.contents = tint
    face.emission.contents = tint
    side.diffuse.contents = tint.mixed(.black, look.solid.sideShade)
    side.emission.contents = tint
    face.emission.intensity = shared.face.emission.intensity
    side.emission.intensity = shared.side.emission.intensity
  })
}

private func dive(_ stage: Stage, _ dive: Dive, _ glass: MacGlass, _ ride: Ride, from plain: String, shown: Double) -> (update: Update, leaves: Double) {
  let chosen = glass.take.tile(dive.tile)
  let hero = gilded(stage, chosen, from: plain, to: dive.style)
  hero.node.isHidden = true
  stage.world.root.addChildNode(hero.node)
  let leaves = shown + dive.after
  let arrives = leaves + dive.flight
  let enters = ride.leaving(dive.into)
  if arrives > enters { fatalError("the Mac beat's dive tile reaches the hat at \(arrives) s, after the hat leaves on hop \(dive.into) at \(enters) s; send it sooner or shorten dive.flight") }
  if enters - arrives > dive.slack { fatalError("the hat waits \(enters - arrives) s after the Mac beat's dive tile reaches it at \(arrives) s before hop \(dive.into) leaves at \(enters) s; set that hop's delay so it leaves within \(dive.slack) s") }
  let from = glass.tile(dive.tile)
  let facing = glass.facing, normal = glass.normal
  return ({ time in
    let age = (time - leaves) / dive.flight
    hero.node.isHidden = age < 0 || age >= 1
    if hero.node.isHidden { return }
    let eased = Ease.inOut(age, power: dive.power)
    let mouth = ride.mouth(time)
    hero.gild(span(age, from: dive.gold.from, for: dive.gold.over))
    hero.node.simdPosition = SIMD3<Float>(curve(from, from + normal * dive.out, mouth + ride.up(time) * dive.apex, mouth, eased))
    hero.node.simdOrientation = facing * turn(roll: dive.rolls * Shape.fullTurn * eased)
    hero.node.simdScale = SIMD3<Float>(repeating: Float(mix(dive.small, dive.size, sin(.pi * min(1, age / dive.peak) / 2)) * (1 - span(age, from: dive.peak, for: 1 - dive.peak))))
  }, leaves)
}

func mac(_ stage: Stage, _ beat: Mac, _ ride: Ride) -> [Update] {
  let folder = stage.takes.appendingPathComponent(beat.take)
  let take = loadMacTake(folder)
  let keys = keyRow(stage, beat.keys, ride)
  let shown = screens(keys.shown, take, folder: folder)
  guard let tiled = keys.shown.first(where: { $0.picture == take.tiles.still }) else {
    fatalError("the Mac take reads its tiles from \(take.tiles.still), but no press in the Mac beat shows that picture")
  }
  let picker = beat.picker
  let panel = makePanel(stage.world, pixels: CGSize(width: shown[0].image.width, height: shown[0].image.height))
  let home = picker.at.vec, birth = keys.shown[0].from
  panel.node.simdOrientation = turn(yaw: picker.yaw, lean: -picker.lean)
  panel.node.simdPosition = SIMD3<Float>(home)
  panel.node.simdScale = SIMD3<Float>(repeating: Float(picker.height))
  stage.world.root.addChildNode(panel.node)
  let glass = MacGlass(panel: panel, take: take)
  let lifts = tiled.at + beat.door.after
  let flyers = macDoor(stage, beat.door, glass, ride, lifts: lifts, skipping: beat.dive.tile)
  let hero = dive(stage, beat.dive, glass, ride, from: beat.door.style, shown: tiled.at)
  let appears = shown[0].at
  let closes = hero.leaves + picker.lingers
  if closes < flyers.lifted { fatalError("the Mac picker starts closing at \(closes) s, before its last door tile lifts off it at \(flyers.lifted) s; raise beats.mac.picker lingers or lift the door's tiles sooner") }
  return [keys.update] + flyers.updates + [hero.update, { time in
    let grown = span(time, from: appears, for: picker.grow)
    let closed = Ease.into(span(time, from: closes, for: picker.close), power: picker.closePower)
    panel.node.isHidden = time < appears || closed >= 1
    if panel.node.isHidden { return }
    let size = Ease.back(grown, overshoot: picker.overshoot) * (1 - closed)
    panel.node.simdPosition = SIMD3<Float>(mix(mix(birth, home, Ease.out(grown, power: picker.growPower)), birth, closed))
    panel.node.simdScale = SIMD3<Float>(repeating: Float(picker.height * size))
    let frame = stage.frameStart(time)
    if let now = shown.last(where: { $0.at <= frame }) { panel.show(now.image) }
  }]
}
