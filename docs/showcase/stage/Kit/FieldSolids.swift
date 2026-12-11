import SceneKit

struct FieldSolid {
  let home: Int
  let node: SCNNode
}

private func outlineFont(_ home: FieldHome) -> String {
  guard case .outline(let font) = home.lettering.drawn else { fatalError("\(home.lettering.symbol) is a colour emoji; only outline characters become solids") }
  return font
}

func makeSolids(_ homes: [FieldHome], world: World) -> [FieldSolid] {
  homes.indices.compactMap { index -> FieldSolid? in
    let home = homes[index]
    guard case .solid(let colour) = home.body else { return nil }
    let glyph = faceSolid(world, home.lettering.symbol, face: outlineFont(home), style: colour)
    let holder = SCNNode()
    holder.addChildNode(glyph)
    holder.isHidden = true
    return FieldSolid(home: index, node: holder)
  }
}

func placeSolid(_ solid: FieldSolid, _ home: FieldHome, _ trip: FieldTrip, moment: FieldMoment, _ tokens: FieldTokens, _ waves: Drift) {
  guard let flight = flown(trip, phase: home.phase, at: moment.time, camera: moment.camera, tokens, waves), flight.scale > 0 else {
    solid.node.isHidden = true
    return
  }
  solid.node.isHidden = false
  let (yaw, pitch) = aim(moment.camera - flight.centre)
  let wobble = drift(moment.time, seed: home.phase + .pi, waves) * tokens.solids.sway
  solid.node.simdPosition = SIMD3<Float>(flight.centre)
  solid.node.simdOrientation = simd_quatf(angle: Float(yaw + wobble.x), axis: SIMD3<Float>(0, 1, 0)) * simd_quatf(angle: Float(pitch + wobble.y), axis: SIMD3<Float>(1, 0, 0))
  solid.node.simdScale = SIMD3<Float>(repeating: Float(home.size * flight.scale))
}
