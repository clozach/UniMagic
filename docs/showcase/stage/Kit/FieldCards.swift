import AppKit
import Metal
import SceneKit

struct FieldShades {
  let bands: [Shade]
  let hot: Shade
  let sweep: Shade
}

struct FieldMoment {
  let time: Double
  let camera: Vec
  let sweep: Double?
}

private enum Quad {
  static let corners = 4
  static let positionFloats = 3
  static let colourFloats = 4
  static let textureFloats = 2
  static let floatBytes = MemoryLayout<Float>.size
  static let corner: [(Double, Double)] = [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)]
  static let fan: [UInt32] = [0, 1, 2, 0, 2, 3]
  static let worldUp = Vec(0, 1, 0)
}

func fieldShades(_ look: Look, _ tokens: FieldTokens) -> FieldShades {
  guard !tokens.shine.bands.isEmpty else { fatalError("field.json needs at least one band colour") }
  return FieldShades(bands: tokens.shine.bands.map { linearShade(look.colour($0)) }, hot: linearShade(look.colour(tokens.shine.hot)), sweep: linearShade(look.colour(tokens.sweep.colour)))
}

func sweepGlow(_ x: Double, _ sweep: Double?, _ tokens: FieldTokens) -> Double {
  guard let sweep else { return 0 }
  let reach = tokens.sweep.reach
  let offset = (x - mix(-reach, reach, sweep)) / tokens.sweep.width
  return exp(-offset * offset)
}

private func facing(_ centre: Vec, camera: Vec) -> (right: Vec, up: Vec) {
  let toward = simd_normalize(camera - centre)
  let right = simd_normalize(simd_cross(Quad.worldUp, toward))
  return (right, simd_cross(toward, right))
}

struct CardSheet {
  let node: SCNNode
  private let page: AtlasPage
  private let texture: SCNGeometrySource
  private let element: SCNGeometryElement
  private let material: SCNMaterial
  private let tints: [Shade]

  init(_ page: AtlasPage, homes: [FieldHome], shades: FieldShades, tokens: FieldTokens, order: Int, anisotropy: Double) {
    self.page = page
    let count = page.members.count
    element = SCNGeometryElement(indices: (0..<count).flatMap { quad in Quad.fan.map { UInt32(quad * Quad.corners) + $0 } }, primitiveType: .triangles)
    material = cardMaterial(page.texture, cutoff: tokens.atlas.cutoff, anisotropy: anisotropy)
    let uv = page.cells.flatMap { cell in [cell.x, cell.w, cell.z, cell.w, cell.z, cell.y, cell.x, cell.y] }
    texture = floatSource(uv, .texcoord, Quad.textureFloats)
    tints = page.members.map { member in
      let letter = homes[member].lettering
      return letter.drawn == .colour ? Shade(repeating: tokens.shine.emojiBright) : shades.bands[letter.band % shades.bands.count] * tokens.shine.bright
    }
    node = SCNNode()
    node.renderingOrder = order
    node.castsShadow = false
  }

  func geometry(_ moment: FieldMoment, homes: [FieldHome], trips: [FieldTrip], tokens: FieldTokens, shades: FieldShades, waves: Drift) -> SCNGeometry {
    let count = page.members.count
    var positions = [Float](repeating: 0, count: count * Quad.corners * Quad.positionFloats)
    var colours = [Float](repeating: 0, count: count * Quad.corners * Quad.colourFloats)
    for (quad, member) in page.members.enumerated() {
      let home = homes[member]
      guard let flight = flown(trips[member], phase: home.phase, at: moment.time, camera: moment.camera, tokens, waves), flight.scale > 0 else { continue }
      let glow = sweepGlow(flight.centre.x, moment.sweep, tokens) * (1 - flight.heat)
      let cool: Shade = mix(tints[quad], shades.sweep, glow * tokens.sweep.tint) * (1 + tokens.sweep.gain * glow)
      let hot: Shade = mix(tints[quad], shades.hot, tokens.shine.hotShare) * tokens.shine.heat
      let colour: Shade = mix(cool, hot, flight.heat)
      let (right, up) = facing(flight.centre, camera: moment.camera)
      let size = home.size * flight.scale
      for (corner, (across, along)) in Quad.corner.enumerated() {
        let point = flight.centre + (right * across + up * along) * size
        let p = (quad * Quad.corners + corner) * Quad.positionFloats
        positions[p] = Float(point.x)
        positions[p + 1] = Float(point.y)
        positions[p + 2] = Float(point.z)
        let c = (quad * Quad.corners + corner) * Quad.colourFloats
        colours[c] = Float(colour.x)
        colours[c + 1] = Float(colour.y)
        colours[c + 2] = Float(colour.z)
        colours[c + 3] = 1
      }
    }
    let geometry = SCNGeometry(sources: [floatSource(positions, .vertex, Quad.positionFloats), floatSource(colours, .color, Quad.colourFloats), texture], elements: [element])
    geometry.materials = [material]
    return geometry
  }
}

private func floatSource(_ values: [Float], _ semantic: SCNGeometrySource.Semantic, _ width: Int) -> SCNGeometrySource {
  SCNGeometrySource(data: values.withUnsafeBufferPointer { Data(buffer: $0) }, semantic: semantic, vectorCount: values.count / width, usesFloatComponents: true,
                    componentsPerVector: width, bytesPerComponent: Quad.floatBytes, dataOffset: 0, dataStride: width * Quad.floatBytes)
}

private func cardMaterial(_ texture: MTLTexture, cutoff: Double, anisotropy: Double) -> SCNMaterial {
  let material = SCNMaterial()
  material.lightingModel = .constant
  material.diffuse.contents = texture
  material.diffuse.mipFilter = .linear
  material.diffuse.minificationFilter = .linear
  material.diffuse.magnificationFilter = .linear
  material.diffuse.maxAnisotropy = CGFloat(anisotropy)
  material.blendMode = .alpha
  material.writesToDepthBuffer = true
  material.readsFromDepthBuffer = true
  material.isDoubleSided = false
  material.shaderModifiers = [.fragment: "#pragma body\nif (_output.color.a < \(cutoff)) { discard_fragment(); }\n"]
  return material
}
