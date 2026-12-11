import Metal
import SceneKit

struct Field {
  let node: SCNNode
  let total: Int
  let last: Lettering
  let stream: Geyser
  let update: (FieldMoment) -> Void
}

struct FieldSpout {
  let start: Double
  let over: Double
  let power: Double
  let mouth: (Double) -> Vec
  let up: (Double) -> Vec
  let camera: (Double) -> Vec
  let sight: FieldSight
}

func makeField(_ world: World, census: Census, pour: FieldSpout) -> Field {
  let tokens = checkedField(world.tokens.load("field"))
  let roster = readRoster(census, tokens) { letter in
    guard case .outline(let font) = letter.drawn else { return false }
    return solidGeometry(world, letter.symbol, face: font) != nil
  }
  let plots = layPlots(roster, tokens, mouth: pour.mouth(pour.start))
  let stream = Geyser(start: pour.start, over: pour.over, power: pour.power, count: plots.count)
  let trips = planTrips(plots, stream: stream, mouth: pour.mouth, up: pour.up, tokens)
  checkClearance(trips, plots, camera: pour.camera, tokens)
  let homes = settleHomes(plots, trips, sight: pour.sight, tokens.solids)
  guard let device = MTLCreateSystemDefaultDevice() else { fatalError("no Metal device for the field") }
  let pages = buildAtlas(homes, tokens.atlas, device: device)
  let solids = makeSolids(homes, world: world)
  guard pages.reduce(0, { $0 + $1.members.count }) + solids.count == homes.count else { fatalError("the field lost characters between its homes and its pictures") }
  let shades = fieldShades(world.look, tokens)
  let sheets = pages.enumerated().map { CardSheet($1, homes: homes, shades: shades, tokens: tokens, order: tokens.renderingOrder + $0, anisotropy: world.look.film.anisotropy) }
  let node = SCNNode()
  sheets.forEach { node.addChildNode($0.node) }
  solids.forEach { node.addChildNode($0.node) }
  return Field(node: node, total: roster.total, last: roster.last, stream: stream) { moment in
    node.isHidden = moment.time < stream.start
    if node.isHidden { return }
    var shapes = [SCNGeometry?](repeating: nil, count: sheets.count)
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: sheets.count) { index in
      let shape = sheets[index].geometry(moment, homes: homes, trips: trips, tokens: tokens, shades: shades, waves: world.look.drift)
      lock.lock()
      shapes[index] = shape
      lock.unlock()
    }
    zip(sheets, shapes).forEach { $0.node.geometry = $1 }
    solids.forEach { placeSolid($0, homes[$0.home], trips[$0.home], moment: moment, tokens, world.look.drift) }
  }
}
