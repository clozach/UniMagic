import AppKit
import CoreText
import SceneKit

struct Counter { let node: SCNNode; let show: (Int) -> Void; let night: (Double) -> Void }

struct Caption { let node: SCNNode; let night: (Double) -> Void }

struct WordTokens: Decodable {
  struct Solid: Decodable { let depth: Double; let chamfer: Double; let flatness: Double }
  struct Star: Decodable { let colour: String; let size: Double; let x: Double; let y: Double }
  struct Crescent: Decodable { let colour: String; let size: Double; let turn: Double; let lift: Double; let biteX: Double; let biteY: Double; let biteInset: Double }
  struct Mark: Decodable {
    let text: String
    let face: String
    let pointSize: Double
    let gap: Double
    let day: [String]
    let night: [String]
    let glow: Double
    let roughness: Double
    let sideShade: Double
    let sideRoughness: Double
    let edgeLift: Double
    let letters: Solid
    let ornaments: Solid
    let crescent: Crescent
    let starFrame: Double
    let pinch: Double
    let stars: [Star]
  }
  struct Count: Decodable { let face: String; let separator: String; let separatorPad: Double; let separatorScale: Double; let separatorTuck: Double; let separatorNest: Double; let digitPad: Double; let group: AtLeastOne; let tint: String; let edge: String; let edgeRoughness: Double; let solid: Solid }
  struct Line: Decodable { let face: String; let day: String; let night: String; let flatness: Double }
  let wordmark: Mark
  let counter: Count
  let caption: Line
}

enum Typeset {
  static let pointSize: CGFloat = 100
  static let rampPixels = 512
  static let digits = Array("0123456789")
}

func namedFont(_ face: String, size: CGFloat, for user: String) -> CTFont {
  let font = CTFontCreateWithName(face as CFString, size, nil)
  let found = CTFontCopyPostScriptName(font) as String
  guard found == face else { fatalError("\(user) names the face \(face), but this Mac gives \(found) for it; name a face this Mac has") }
  return font
}

func glyphPaths(_ text: String, font: CTFont) -> (paths: [CGPath], advance: CGFloat) {
  let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]))
  let runs = glyphRuns(line)
  let face = CTFontCopyPostScriptName(font) as String
  if let other = runs.map({ CTFontCopyPostScriptName($0.font) as String }).first(where: { $0 != face }) {
    fatalError("\(text) is drawn by \(other), not by \(face); name a face that has every character of it")
  }
  return (runs.flatMap(\.paths), CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)))
}

private func linePath(_ text: String, font: CTFont) -> (path: CGPath, advance: CGFloat) {
  let glyphs = glyphPaths(text, font: font)
  let path = CGMutablePath()
  glyphs.paths.forEach { path.addPath($0) }
  return (path.normalized(using: .winding), glyphs.advance)
}

func moved(_ path: CGPath, _ transform: CGAffineTransform) -> CGPath {
  var t = transform
  return path.copy(using: &t) ?? path
}

private func inked(_ path: CGPath, pad: Double) -> (path: CGPath, advance: CGFloat) {
  let ink = path.boundingBoxOfPath
  return (moved(path, CGAffineTransform(translationX: pad - ink.minX, y: 0)), ink.width + 2 * pad)
}

func shape(_ path: CGPath, _ solid: WordTokens.Solid) -> SCNGeometry {
  guard let made = extrude(path, depth: solid.depth, chamfer: solid.chamfer, flatness: solid.flatness) else { fatalError("SceneKit cannot extrude one of the film's letters or digits without dropping or adding faces, at any bevel") }
  return made.geometry
}

func dressed(_ geometry: SCNGeometry, face: SCNMaterial, back: SCNMaterial, side: SCNMaterial, edge: SCNMaterial? = nil) -> SCNNode {
  geometry.materials = [face, back, side, edge ?? face, back]
  return SCNNode(geometry: geometry)
}

private struct CountDigit {
  let geometry: SCNGeometry
  let advance: CGFloat
  let overhang: CGFloat
}

func makeCounter(_ world: World, upTo: Int) -> Counter {
  let look = world.look
  let count: WordTokens.Count = (world.tokens.load("words") as WordTokens).counter
  let font = namedFont(count.face, size: Typeset.pointSize, for: "tokens/words.json counter.face")
  let raw = Typeset.digits.map { linePath(String($0), font: font) }
  let band = raw.map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
  let scale = 1 / band.height
  let unit = CGAffineTransform(scaleX: scale, y: scale).translatedBy(x: 0, y: -band.midY)
  guard count.separatorScale > 0 else { fatalError("tokens/words.json counter.separatorScale must be above 0") }
  let natural = moved(linePath(count.separator, font: font).path, unit)
  let drawn = natural.boundingBoxOfPath
  let rested = CGAffineTransform(translationX: 0, y: band.applying(unit).minY).scaledBy(x: count.separatorScale, y: count.separatorScale).translatedBy(x: -drawn.minX, y: -drawn.minY)
  let separatorGlyph = inked(moved(natural, rested), pad: count.separatorPad)
  let separatorInk = separatorGlyph.path.boundingBoxOfPath
  let faces = raw.map { glyph -> CountDigit in
    let set = inked(moved(glyph.path, unit), pad: count.digitPad)
    let ink = set.path.boundingBoxOfPath
    let beside = set.path.intersection(CGPath(rect: CGRect(x: ink.minX, y: separatorInk.minY, width: ink.width, height: separatorInk.height), transform: nil))
    return CountDigit(geometry: shape(set.path, count.solid), advance: set.advance, overhang: beside.isEmpty ? ink.width : ink.maxX - beside.boundingBoxOfPath.maxX)
  }
  let slot = faces.map(\.advance).max() ?? 0
  let widest = String(max(0, upTo)).count
  let commas = (widest - 1) / count.group.count
  let width = CGFloat(widest) * slot + CGFloat(commas) * separatorGlyph.advance
  let face = world.style(count.tint).face.copy() as! SCNMaterial
  let edge = matte(look.colour(count.edge), roughness: count.edgeRoughness)
  [face, edge].forEach(hideFromMirror)
  let comma = shape(separatorGlyph.path, count.solid)
  let node = SCNNode()
  let row = SCNNode()
  node.addChildNode(row)
  let placed = { (geometry: SCNGeometry, left: CGFloat, own: CGFloat, room: CGFloat) -> SCNNode in
    let glyph = dressed(geometry.copy() as! SCNGeometry, face: face, back: edge, side: edge)
    glyph.simdPosition = SIMD3<Float>(Float(-width / 2 + left + (room - own) / 2), 0, 0)
    glyph.isHidden = true
    row.addChildNode(glyph)
    return glyph
  }
  var left: CGFloat = 0
  var columns: [[SCNNode]] = []
  var separators: [(node: SCNNode, home: Float)] = []
  for place in (0..<widest).reversed() {
    columns.insert(faces.map { placed($0.geometry, left, $0.advance, slot) }, at: 0)
    left += slot
    if place > 0 && place % count.group.count == 0 {
      let separator = placed(comma, left, separatorGlyph.advance, separatorGlyph.advance)
      separators.insert((separator, separator.simdPosition.x), at: 0)
      left += separatorGlyph.advance
    }
  }
  let show = { (value: Int) in
    let digits = Array(String(min(max(0, value), max(0, upTo)))).compactMap(\.wholeNumberValue)
    let unused = CGFloat(widest - digits.count) * slot + CGFloat(commas - (digits.count - 1) / count.group.count) * separatorGlyph.advance
    row.simdPosition.x = -Float(unused / 2)
    for (place, column) in columns.enumerated() {
      let shown = place < digits.count ? digits[digits.count - 1 - place] : nil
      for (digit, node) in column.enumerated() where node.isHidden != (digit != shown) { node.isHidden = digit != shown }
    }
    for (index, separator) in separators.enumerated() {
      let place = (index + 1) * count.group.count
      separator.node.isHidden = digits.count <= place
      if digits.count > place {
        let before = faces[digits[digits.count - 1 - place]]
        separator.node.simdPosition.x = separator.home - Float((slot - before.advance) / 2) * Float(count.separatorTuck) - Float(before.overhang) * Float(count.separatorNest)
      }
    }
  }
  return Counter(node: node, show: show, night: { night in face.emission.intensity = CGFloat(ember(look, night: night)) })
}

func makeCaption(_ world: World, _ text: String) -> Caption {
  let look = world.look
  let line: WordTokens.Line = (world.tokens.load("words") as WordTokens).caption
  let font = namedFont(line.face, size: Typeset.pointSize, for: "tokens/words.json caption.face")
  let cap = CTFontGetCapHeight(font)
  let raw = linePath(text, font: font)
  let box = raw.path.boundingBoxOfPath
  let fit = CGAffineTransform(scaleX: 1 / cap, y: 1 / cap).translatedBy(x: -box.midX, y: -cap / 2)
  let bezier = NSBezierPath(cgPath: moved(raw.path, fit))
  bezier.flatness = line.flatness
  let flat = SCNShape(path: bezier, extrusionDepth: 0)
  let material = lit(NSColor.white)
  moodAware(material, entry: .fragment, body: NightShader.ink)
  material.setValue(shaderColour(look.colour(line.day)), forKey: "dayInk")
  material.setValue(shaderColour(look.colour(line.night)), forKey: "nightInk")
  hideFromMirror(material)
  flat.materials = [material]
  let node = SCNNode(geometry: flat)
  node.castsShadow = false
  return Caption(node: node, night: nightfall([material]))
}
