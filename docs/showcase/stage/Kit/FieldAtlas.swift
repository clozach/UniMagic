import AppKit
import CoreText
import Metal

enum PageInk {
  case glyph
  case colour
}

struct AtlasPage {
  let members: [Int]
  let cells: [SIMD4<Float>]
  let texture: MTLTexture
}

private struct Plan {
  let ink: PageInk
  let cell: Int
  var members: [Int]
}

private enum Sheet {
  static let whole = MTLTextureSwizzleChannels(red: .one, green: .one, blue: .one, alpha: .red)
  static let full = UInt32(Pixel.channelMax)
  static let texelInset: Float = 0.5
  static let hiddenFont = "."
}

private func plan(_ homes: [FieldHome], _ atlas: FieldTokens.Atlas) -> [Plan] {
  var plans: [Plan] = []
  let cards = homes.indices.filter { if case .card = homes[$0].body { return true } else { return false } }
  let ordered = cards.sorted { (homes[$0].lettering.drawn == .colour ? 1 : 0, homes[$0].aside >= atlas.sharpReach ? 1 : 0, $0) < (homes[$1].lettering.drawn == .colour ? 1 : 0, homes[$1].aside >= atlas.sharpReach ? 1 : 0, $1) }
  for index in ordered {
    let ink: PageInk = homes[index].lettering.drawn == .colour ? .colour : .glyph
    let cell = (homes[index].aside < atlas.sharpReach ? atlas.sharpCell : atlas.softCell).count
    guard cell <= atlas.page.count else { fatalError("tokens/field.json atlas: a cell of \(cell) pixels does not fit a page of \(atlas.page.count)") }
    let capacity = (atlas.page.count / cell) * (atlas.page.count / cell)
    if let open = plans.last, open.ink == ink, open.cell == cell, open.members.count < capacity {
      plans[plans.count - 1].members.append(index)
    } else {
      plans.append(Plan(ink: ink, cell: cell, members: [index]))
    }
  }
  return plans
}

private func drawCell(_ lettering: Lettering, in context: CGContext, rect: CGRect, font: CTFont, ink: CGColor, atlas: FieldTokens.Atlas) {
  context.textPosition = .zero
  let attributed = NSAttributedString(string: lettering.symbol, attributes: [
    NSAttributedString.Key(kCTFontAttributeName as String): font,
    NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink,
  ])
  let line = CTLineCreateWithAttributedString(attributed)
  let bounds = CTLineGetImageBounds(line, context)
  guard bounds.width > 0, bounds.height > 0 else {
    fatalError("the census counted \(lettering.symbol) (\(lettering.hexseq)) as drawn, but its card draws nothing in \(CTFontCopyPostScriptName(font) as String)")
  }
  let scale = min(rect.width * CGFloat(atlas.fit) / max(bounds.width, bounds.height), CGFloat(atlas.grow))
  context.saveGState()
  context.clip(to: rect)
  context.translateBy(x: rect.midX, y: rect.midY)
  context.scaleBy(x: scale, y: scale)
  context.textPosition = CGPoint(x: -bounds.midX, y: -bounds.midY)
  CTLineDraw(line, context)
  context.restoreGState()
}

private func unpremultiply(_ bytes: UnsafeMutablePointer<UInt8>, count: Int) {
  for pixel in 0..<count {
    let base = pixel * Pixel.bytes
    let alpha = UInt32(bytes[base + 3])
    guard alpha > 0, alpha < Sheet.full else { continue }
    for channel in 0..<3 { bytes[base + channel] = UInt8(min(Sheet.full, (UInt32(bytes[base + channel]) * Sheet.full + alpha / 2) / alpha)) }
  }
}

private func face(_ drawn: Drawn, _ atlas: FieldTokens.Atlas) -> String {
  switch drawn {
  case .outline(let font): return font.hasPrefix(Sheet.hiddenFont) ? atlas.cascade : font
  case .colour: return atlas.emoji
  }
}

private func render(_ plan: Plan, _ homes: [FieldHome], _ atlas: FieldTokens.Atlas, device: MTLDevice) -> AtlasPage {
  let columns = atlas.page.count / plan.cell
  let rows = (plan.members.count + columns - 1) / columns
  let width = columns * plan.cell
  let height = rows * plan.cell
  let colour = plan.ink == .colour
  let bytesPerRow = colour ? width * Pixel.bytes : width
  guard let context = colour
    ? CGContext(data: nil, width: width, height: height, bitsPerComponent: Pixel.channelBits, bytesPerRow: bytesPerRow, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    : CGContext(data: nil, width: width, height: height, bitsPerComponent: Pixel.channelBits, bytesPerRow: bytesPerRow, space: CGColorSpace(name: CGColorSpace.linearGray)!, bitmapInfo: CGImageAlphaInfo.none.rawValue)
  else { fatalError("no atlas page of \(width)x\(height)") }
  context.setShouldSmoothFonts(false)
  var fonts: [String: CTFont] = [:]
  let ink = CGColor(gray: 1, alpha: 1)
  let cells = plan.members.enumerated().map { place, member -> SIMD4<Float> in
    let column = place % columns
    let row = place / columns
    let rect = CGRect(x: column * plan.cell, y: height - (row + 1) * plan.cell, width: plan.cell, height: plan.cell)
    let name = face(homes[member].lettering.drawn, atlas)
    let font = fonts[name] ?? namedFont(name, size: CGFloat(plan.cell) * CGFloat(atlas.fill), for: "the card of \(homes[member].lettering.hexseq)")
    fonts[name] = font
    drawCell(homes[member].lettering, in: context, rect: rect, font: font, ink: ink, atlas: atlas)
    let inset = Sheet.texelInset
    return SIMD4(
      (Float(column * plan.cell) + inset) / Float(width), (Float(row * plan.cell) + inset) / Float(height),
      (Float((column + 1) * plan.cell) - inset) / Float(width), (Float((row + 1) * plan.cell) - inset) / Float(height))
  }
  let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: colour ? .rgba8Unorm_srgb : .r8Unorm, width: width, height: height, mipmapped: true)
  descriptor.usage = [.shaderRead]
  if !colour { descriptor.swizzle = Sheet.whole }
  guard let texture = device.makeTexture(descriptor: descriptor), let pixels = context.data else { fatalError("no texture for an atlas page") }
  if colour { unpremultiply(pixels.assumingMemoryBound(to: UInt8.self), count: width * height) }
  texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: pixels, bytesPerRow: bytesPerRow)
  return AtlasPage(members: plan.members, cells: cells, texture: texture)
}

func buildAtlas(_ homes: [FieldHome], _ atlas: FieldTokens.Atlas, device: MTLDevice) -> [AtlasPage] {
  let plans = plan(homes, atlas)
  var pages = [AtlasPage?](repeating: nil, count: plans.count)
  let lock = NSLock()
  DispatchQueue.concurrentPerform(iterations: plans.count) { index in
    let page = render(plans[index], homes, atlas, device: device)
    lock.lock()
    pages[index] = page
    lock.unlock()
  }
  guard let queue = device.makeCommandQueue(), let commands = queue.makeCommandBuffer(), let blit = commands.makeBlitCommandEncoder() else { fatalError("no Metal queue for the atlas") }
  let built = pages.compactMap { $0 }
  built.forEach { blit.generateMipmaps(for: $0.texture) }
  blit.endEncoding()
  commands.commit()
  commands.waitUntilCompleted()
  return built
}
