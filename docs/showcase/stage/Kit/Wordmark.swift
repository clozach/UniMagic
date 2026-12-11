import AppKit
import CoreText
import SceneKit

struct Wordmark { let node: SCNNode; let night: (Double) -> Void }

private func ramp(_ colours: [NSColor], toward tone: NSColor, by shade: Double) -> CGImage {
  let image = NSImage(size: NSSize(width: Typeset.rampPixels, height: 1))
  image.lockFocus()
  NSGradient(colors: colours.map { $0.mixed(tone, shade) })?.draw(in: NSRect(x: 0, y: 0, width: Typeset.rampPixels, height: 1), angle: 0)
  image.unlockFocus()
  guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { fatalError("no gradient for the wordmark") }
  return cg
}

private func sweep(_ shape: SCNGeometry, from left: CGFloat, across width: CGFloat) -> SCNGeometry {
  guard let vertices = shape.sources(for: .vertex).first, vertices.vectorCount > 0, let normals = shape.sources(for: .normal).first else { fatalError("the wordmark has no vertices") }
  let texture = vertices.data.withUnsafeBytes { raw in
    (0..<vertices.vectorCount).map { index -> CGPoint in
      let x = raw.load(fromByteOffset: index * vertices.dataStride + vertices.dataOffset, as: Float.self)
      return CGPoint(x: (CGFloat(x) - left) / width, y: 0.5)
    }
  }
  return SCNGeometry(sources: [vertices, normals, SCNGeometrySource(textureCoordinates: texture)], elements: shape.elements)
}

private func gradientMaterial(_ look: Look, _ mark: WordTokens.Mark, toward tone: NSColor, by shade: Double, roughness: Double) -> SCNMaterial {
  let material = matte(.white, roughness: roughness)
  material.diffuse.contents = ramp(mark.day.map(look.colour), toward: tone, by: shade)
  material.emission.contents = ramp(mark.night.map(look.colour), toward: tone, by: shade)
  material.emission.intensity = mark.glow
  for property in [material.diffuse, material.emission] { property.wrapS = .clamp; property.wrapT = .clamp }
  moodAware(material, entry: .surface, body: NightShader.glow)
  return material
}

private func crescentPath(_ c: WordTokens.Crescent, centre: CGPoint) -> CGPath {
  let disc = CGRect(x: -c.size / 2, y: -c.size / 2, width: c.size, height: c.size)
  let bite = disc.offsetBy(dx: c.size * c.biteX, dy: c.size * c.biteY).insetBy(dx: c.size * c.biteInset, dy: c.size * c.biteInset)
  let moon = moonPath(disc: disc, bite: bite)
  return moved(moon, CGAffineTransform(translationX: centre.x, y: centre.y).rotated(by: radians(c.turn)))
}

private func starPath(size: CGFloat, centre: CGPoint, pinch: CGFloat) -> CGPath {
  let r = size / 2
  let tips = [CGPoint(x: 0, y: r), CGPoint(x: r, y: 0), CGPoint(x: 0, y: -r), CGPoint(x: -r, y: 0)].map { CGPoint(x: $0.x + centre.x, y: $0.y + centre.y) }
  let path = CGMutablePath()
  path.move(to: tips[0])
  for index in 1...4 {
    let tip = tips[index % 4], previous = tips[index - 1]
    path.addQuadCurve(to: tip, control: CGPoint(x: centre.x + (previous.x + tip.x - 2 * centre.x) * pinch, y: centre.y + (previous.y + tip.y - 2 * centre.y) * pinch))
  }
  path.closeSubpath()
  return path
}

func makeWordmark(_ world: World) -> Wordmark {
  let look = world.look
  let mark: WordTokens.Mark = (world.tokens.load("words") as WordTokens).wordmark
  let font = namedFont(mark.face, size: mark.pointSize, for: "tokens/words.json wordmark.face")
  let cap = CTFontGetCapHeight(font)
  let middle = (CTFontGetAscent(font) - CTFontGetDescent(font)) / 2
  let letters = glyphPaths(mark.text, font: font)
  let textLeft = mark.crescent.size + mark.gap
  let starMiddle = textLeft + letters.advance + mark.gap + mark.starFrame / 2
  let moon = crescentPath(mark.crescent, centre: CGPoint(x: mark.crescent.size / 2, y: middle + mark.crescent.lift))
  let stars = mark.stars.map { (star: $0, path: starPath(size: $0.size, centre: CGPoint(x: starMiddle + $0.x, y: middle + $0.y), pinch: mark.pinch)) }
  let text = letters.paths.map { moved($0, CGAffineTransform(translationX: textLeft, y: 0)) }
  let bounds = ([moon] + text + stars.map(\.path)).map(\.boundingBoxOfPath).reduce(CGRect.null) { $0.union($1) }
  let fit = CGAffineTransform(scaleX: 1 / cap, y: 1 / cap).translatedBy(x: -bounds.midX, y: -cap / 2)
  let node = SCNNode()
  let face = gradientMaterial(look, mark, toward: .black, by: 0, roughness: mark.roughness)
  let side = gradientMaterial(look, mark, toward: .black, by: mark.sideShade, roughness: mark.sideRoughness)
  let edge = gradientMaterial(look, mark, toward: .white, by: mark.edgeLift, roughness: mark.roughness)
  let fitted = CGRect(x: textLeft, y: 0, width: letters.advance, height: cap).applying(fit)
  for letter in text {
    node.addChildNode(dressed(sweep(shape(moved(letter, fit), mark.letters), from: fitted.minX, across: fitted.width), face: face, back: side, side: side, edge: edge))
  }
  let ornaments = [(mark.crescent.colour, moon)] + stars.map { ($0.star.colour, $0.path) }
  for (colour, path) in ornaments {
    let style = world.style(colour)
    node.addChildNode(dressed(shape(moved(path, fit), mark.ornaments), face: style.face, back: style.side, side: style.side))
  }
  return Wordmark(node: node, night: nightfall([face, side, edge]))
}
