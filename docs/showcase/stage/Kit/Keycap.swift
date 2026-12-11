import AppKit
import CoreText
import SceneKit

struct Keycap {
  let node: SCNNode
  let press: (Double) -> Void
}

enum KeyFace: Decodable {
  case blank
  case letter(String)
  case modifier(symbol: String, word: String)

  private enum Key: String, CodingKey { case letter, modifier }
  private struct Modifier: Decodable {
    let symbol: String
    let word: String
  }
  private static let blankName = "blank"

  init(from decoder: Decoder) throws {
    if let name = try? decoder.singleValueContainer().decode(String.self) {
      guard name == KeyFace.blankName else { throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "a key face is \"\(KeyFace.blankName)\", {\"letter\": …} or {\"modifier\": {\"symbol\", \"word\"}}, not \"\(name)\"")) }
      self = .blank
      return
    }
    let box = try decoder.container(keyedBy: Key.self)
    if let letter = try box.decodeIfPresent(String.self, forKey: .letter) {
      self = .letter(letter)
    } else {
      let modifier = try box.decode(Modifier.self, forKey: .modifier)
      self = .modifier(symbol: modifier.symbol, word: modifier.word)
    }
  }
}

private enum Corner {
  case centre
  case topRight
  case bottomRight
}

private func line(_ text: String, size: Double, tokens: DeskTokens.Legend, ink: NSColor) -> CTLine {
  let font = NSFont.systemFont(ofSize: CGFloat(size), weight: NSFont.Weight(rawValue: CGFloat(tokens.weight)))
  return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: ink]))
}

private func draw(_ line: CTLine, at corner: Corner, inset: Double, in size: CGSize, _ context: CGContext) {
  let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
  let margin = CGFloat(inset)
  switch corner {
  case .centre: context.textPosition = CGPoint(x: (size.width - bounds.width) / 2 - bounds.minX, y: (size.height - bounds.height) / 2 - bounds.minY)
  case .topRight: context.textPosition = CGPoint(x: size.width - margin - bounds.maxX, y: size.height - margin - bounds.maxY)
  case .bottomRight: context.textPosition = CGPoint(x: size.width - margin - bounds.maxX, y: margin - bounds.minY)
  }
  CTLineDraw(line, context)
}

private func capImage(_ face: KeyFace, tokens: DeskTokens.Legend, paper: NSColor, ink: NSColor, width: Double, height: Double) -> CGImage {
  let unit = Double(tokens.pixels)
  let size = CGSize(width: (width * unit).rounded(), height: (height * unit).rounded())
  guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: Pixel.channelBits, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { fatalError("no keycap bitmap") }
  context.setFillColor(paper.cgColor)
  context.fill(CGRect(origin: .zero, size: size))
  let inset = tokens.inset * unit
  switch face {
  case .blank: break
  case .letter(let text): draw(line(text, size: tokens.letterSize * unit, tokens: tokens, ink: ink), at: .centre, inset: inset, in: size, context)
  case .modifier(let symbol, let word):
    draw(line(symbol, size: tokens.symbolSize * unit, tokens: tokens, ink: ink), at: .topRight, inset: inset, in: size, context)
    draw(line(word, size: tokens.wordSize * unit, tokens: tokens, ink: ink), at: .bottomRight, inset: inset, in: size, context)
  }
  guard let image = context.makeImage() else { fatalError("no keycap bitmap") }
  return image
}

func makeKeycap(_ world: World, face legend: KeyFace, units: Double) -> Keycap {
  let tokens: DeskTokens = world.tokens.load("desk")
  let cap = tokens.cap
  let base = KeycapOutline(halfWidth: (units - cap.gap) / 2, halfHeight: (KeycapMesh.keyHeight - cap.gap) / 2, radius: cap.corner)
  let hole = KeycapOutline(halfWidth: base.halfWidth + tokens.housing.clearance, halfHeight: base.halfHeight + tokens.housing.clearance, radius: cap.corner + tokens.housing.clearance)
  let depth = cap.height + tokens.travel.depth - tokens.travel.rise + tokens.mesh.floorGap
  let node = SCNNode()

  let frame = keycapRoundedSlab(width: units, height: KeycapMesh.keyHeight, corner: tokens.housing.corner, depth: depth, chamfer: tokens.housing.chamfer, flatness: tokens.mesh.flatness, hole: hole)
  frame.materials = [matte(world.look.colour(tokens.housing.colour), roughness: tokens.housing.roughness)]
  let frameNode = SCNNode(geometry: frame)
  frameNode.position.z = CGFloat(-tokens.travel.rise - depth / 2)
  node.addChildNode(frameNode)

  let floor = SCNPlane(width: hole.halfWidth * 2, height: hole.halfHeight * 2)
  floor.cornerRadius = hole.radius
  floor.materials = [matte(world.look.colour(tokens.housing.well), roughness: tokens.housing.wellRoughness)]
  let floorNode = SCNNode(geometry: floor)
  floorNode.position.z = CGFloat(-tokens.travel.rise - depth)
  node.addChildNode(floorNode)

  let paper = world.look.colour(cap.colour)
  let face = matte(paper, roughness: cap.roughness)
  face.diffuse.contents = capImage(legend, tokens: tokens.legend, paper: paper, ink: world.look.colour(tokens.legend.ink),
                                   width: base.halfWidth * 2, height: base.halfHeight * 2)
  face.emission.contents = face.diffuse.contents
  let ember = world.style(cap.colour).face.emission
  face.diffuse.mipFilter = .linear
  face.diffuse.maxAnisotropy = CGFloat(world.look.film.anisotropy)
  let shape = capGeometry(cap, mesh: tokens.mesh, base: base)
  shape.materials = [face]
  let capNode = SCNNode(geometry: shape)
  node.addChildNode(capNode)

  let travel = tokens.travel.depth
  return Keycap(node: node) { amount in
    let down = clamp01(amount)
    capNode.position.z = CGFloat(-travel * down)
    face.multiply.contents = NSColor(white: CGFloat(1 - cap.sunk * down), alpha: 1)
    face.emission.intensity = ember.intensity * CGFloat(cap.glow)
  }
}
