import AppKit
import CoreText
import SceneKit

struct GlyphOutline {
  let path: CGPath
  let font: String
}

struct SolidStyle {
  let face: SCNMaterial
  let side: SCNMaterial
}

private enum Outline {
  static let pointSize: CGFloat = 100
  static let missingFont = "LastResort"
}

private struct Kept {
  let bevel: Double
  let mended: Int
}

private struct Built {
  let text: String
  let asked: Double
  let kept: Kept?
}

final class GlyphCache {
  fileprivate var outlines: [String: GlyphOutline?] = [:]
  fileprivate var shapes: [String: SCNGeometry?] = [:]
  fileprivate var built: [Built] = []
}

struct SolidTally: Encodable {
  let built: Int
  let full: Int
  let lessened: [String: Double]
  let mended: [String: Int]
  let refused: [String]

  var line: String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    guard let data = try? encoder.encode(self) else { fatalError("could not write the tally of solids") }
    return String(decoding: data, as: UTF8.self)
  }
}

func solidTally(_ cache: GlyphCache) -> SolidTally {
  let kept = Dictionary(grouping: cache.built.filter { $0.asked > 0 }, by: \.text).mapValues { $0.compactMap(\.kept) }
  let made = kept.compactMapValues { builds in builds.map(\.bevel).min() }
  let lessened = made.filter { $0.value < 1 }
  let mended = kept.compactMapValues { builds in builds.map(\.mended).max() }.filter { $0.value > 0 }
  return SolidTally(built: made.count, full: made.count - lessened.count, lessened: Dictionary(uniqueKeysWithValues: lessened.map { (hexseq($0.key), $0.value) }),
                    mended: Dictionary(uniqueKeysWithValues: mended.map { (hexseq($0.key), $0.value) }), refused: kept.filter { $0.value.isEmpty }.keys.map(hexseq).sorted())
}

struct GlyphRun {
  let font: CTFont
  let paths: [CGPath]
}

func glyphRuns(_ line: CTLine) -> [GlyphRun] {
  (CTLineGetGlyphRuns(line) as! [CTRun]).map { run in
    let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
    let count = CTRunGetGlyphCount(run)
    var glyphs = [CGGlyph](repeating: 0, count: count)
    var places = [CGPoint](repeating: .zero, count: count)
    CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
    CTRunGetPositions(run, CFRange(location: 0, length: count), &places)
    let paths = (0..<count).compactMap { index -> CGPath? in
      guard let glyph = CTFontCreatePathForGlyph(font, glyphs[index], nil) else { return nil }
      var place = CGAffineTransform(translationX: places[index].x, y: places[index].y)
      return glyph.copy(using: &place) ?? glyph
    }
    return GlyphRun(font: font, paths: paths)
  }
}

private func lineOutline(_ text: String, face: String) -> GlyphOutline? {
  let base = CTFontCreateWithName(face as CFString, Outline.pointSize, nil)
  let attributed = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): base])
  let runs = glyphRuns(CTLineCreateWithAttributedString(attributed))
  let path = CGMutablePath()
  runs.flatMap(\.paths).forEach { path.addPath($0) }
  let fonts = runs.map { CTFontCopyPostScriptName($0.font) as String }
  if path.isEmpty || fonts.contains(Outline.missingFont) { return nil }
  return GlyphOutline(path: path.normalized(using: .winding), font: fonts[0])
}

func glyphOutline(_ cache: GlyphCache, _ text: String, face: String) -> GlyphOutline? {
  let key = face + "\u{0}" + text
  if let known = cache.outlines[key] { return known }
  let found = lineOutline(text, face: face).map { raw -> GlyphOutline in
    let box = raw.path.boundingBoxOfPath
    let scale = 1 / max(box.width, box.height)
    var fit = CGAffineTransform(scaleX: scale, y: scale).translatedBy(x: -box.midX, y: -box.midY)
    return GlyphOutline(path: raw.path.copy(using: &fit) ?? raw.path, font: raw.font)
  }
  cache.outlines[key] = found
  return found
}

private func dress(_ shape: SCNGeometry, _ style: SolidStyle) -> SCNGeometry {
  let dressed = shape.copy() as! SCNGeometry
  dressed.materials = [style.face, style.face, style.side, style.face, style.face]
  return dressed
}

private func extruded(_ cache: GlyphCache, _ text: String, face: String, depth: Double, chamfer: Double, flatness: Double) -> SCNGeometry? {
  let key = "\(face)\u{0}\(text)\u{0}\(depth)\u{0}\(chamfer)\u{0}\(flatness)"
  if let known = cache.shapes[key] { return known }
  let made = glyphOutline(cache, text, face: face).flatMap { extrude($0.path, depth: depth, chamfer: chamfer, flatness: flatness) }
  cache.shapes[key] = .some(made?.geometry)
  cache.built.append(Built(text: text, asked: chamfer, kept: made.map { Kept(bevel: $0.bevel, mended: $0.mended) }))
  return made?.geometry
}

func solidGeometry(_ world: World, _ text: String, face: String) -> SCNGeometry? {
  let solid = world.look.solid
  guard let outline = glyphOutline(world.glyphs, text, face: face) else { fatalError("\(text) has no installed outline in \(face) or any fallback on this Mac") }
  guard outline.font == face else { fatalError("\(text) is drawn by \(outline.font), not \(face); name a face that has it") }
  return extruded(world.glyphs, text, face: face, depth: solid.depth, chamfer: solid.chamfer, flatness: solid.flatness)
}

func faceSolid(_ world: World, _ text: String, face: String, style: SolidStyle) -> SCNNode {
  guard let geometry = solidGeometry(world, text, face: face) else { fatalError("SceneKit cannot extrude \(text) from \(face) without dropping or adding faces, at any bevel; show another character") }
  return SCNNode(geometry: dress(geometry, style))
}

func faceSolid(_ world: World, _ text: String, face: String, style: String) -> SCNNode { faceSolid(world, text, face: face, style: world.style(style)) }

func glyphSolid(_ cache: GlyphCache, _ text: String, face: String, height: Double, depth: Double, chamfer: Double, flatness: Double, style: SolidStyle) -> SCNNode? {
  guard let shape = extruded(cache, text, face: face, depth: depth, chamfer: chamfer, flatness: flatness) else { return nil }
  let node = SCNNode(geometry: dress(shape, style))
  node.simdScale = SIMD3<Float>(repeating: Float(height))
  return node
}
