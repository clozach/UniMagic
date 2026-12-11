import AppKit
import SceneKit

func makeTunnel(_ world: World) -> SCNNode {
  let look = world.look
  let t = checkedHat(world.tokens.load("hat"))
  let tunnel = t.tunnel
  let sheet = HatSheet(width: tunnel.pixels, height: Int(Double(tunnel.pixels) * tunnel.length / (2 * .pi)), span: { _ in 2 * .pi }, length: tunnel.length)
  let image = paintLining(look, t.mouth, t.motif, sheet, warmth: look.colour(tunnel.warm), fadeFrom: tunnel.fadeFrom, fadeTo: 1, warm: { v in tunnel.warmth * exp(-v * tunnel.length / tunnel.warmReach) }, count: tunnel.stars, seed: t.seeds.tunnel)
  let tube = hatOutward(surface(columns: tunnel.columns.count, rows: tunnel.rows.count, wraps: false, flipped: true) { u, v in
    let angle = u * 2 * .pi
    return Vec(cos(angle), sin(angle), v * tunnel.length)
  })
  tube.materials = [lit(image)]
  let rim = hatRope(ring: 1, pipe: tunnel.rimPipe, bulge: tunnel.rimBulge, ropes: t.ropes, columns: t.mesh.ropeColumns.count, rows: t.mesh.ropeRows.count, centre: Vec(0, 0, 0), axis: Vec(0, 0, -1), side: Vec(1, 0, 0))
  let rimMaterial = lit(hatRopeImage(look, tunnel, t.ropes, facing: radians(tunnel.rimFacing)))
  rimMaterial.diffuse.wrapS = .repeat
  rim.materials = [rimMaterial]
  let node = SCNNode()
  [SCNNode(geometry: tube), SCNNode(geometry: rim)].forEach {
    $0.castsShadow = false
    node.addChildNode($0)
  }
  return node
}
