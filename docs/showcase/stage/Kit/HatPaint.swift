import AppKit
import SceneKit

enum HatInk {
  case felt(NSColor)
  case thread(NSColor)
  case shine(NSColor)
  case fibre(light: Bool, alpha: Double)
}

private enum HatChannel { case colour, roughness, height, glow }

struct HatSheet {
  let width: Int
  let height: Int
  let span: (Double) -> Double
  let length: Double

  func pixel(_ u: Double, _ v: Double) -> CGPoint { CGPoint(x: u * Double(width), y: (1 - v) * Double(height)) }

  func scale(_ v: Double) -> CGSize { CGSize(width: Double(width) / span(v), height: Double(height) / length) }
}

struct HatPlate {
  let colour: CGImage
  let roughness: CGImage
  let normal: CGImage
  let glow: CGImage
}

func hatCanvas(_ width: Int, _ height: Int, grey: Bool = false) -> CGContext {
  let space = grey ? CGColorSpaceCreateDeviceGray() : CGColorSpace(name: CGColorSpace.sRGB)!
  let info = grey ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
  guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: Pixel.channelBits, bytesPerRow: 0, space: space, bitmapInfo: info) else { fatalError("no hat canvas") }
  return context
}

func hatImage(_ context: CGContext) -> CGImage {
  guard let image = context.makeImage() else { fatalError("no hat image") }
  return image
}

private func tone(_ ink: HatInk, _ channel: HatChannel, _ felt: HatTokens.Felt) -> CGColor {
  switch (ink, channel) {
  case (.felt(let colour), .colour), (.thread(let colour), .colour), (.shine(let colour), .colour): return colour.cgColor
  case (.felt, .roughness): return CGColor(gray: CGFloat(felt.roughness), alpha: 1)
  case (.thread, .roughness): return CGColor(gray: CGFloat(felt.threadRoughness), alpha: 1)
  case (.shine, .roughness): return CGColor(gray: CGFloat(felt.shineRoughness), alpha: 1)
  case (.felt, .height): return CGColor(gray: CGFloat(felt.flat), alpha: 1)
  case (.thread, .height), (.shine, .height): return CGColor(gray: CGFloat(felt.raised), alpha: 1)
  case (.felt, .glow): return CGColor(gray: 0, alpha: 1)
  case (.thread(let colour), .glow): return colour.mixed(.black, 1 - felt.threadGlow).cgColor
  case (.shine(let colour), .glow): return colour.cgColor
  case (.fibre(let light, let alpha), .colour), (.fibre(let light, let alpha), .height): return CGColor(gray: light ? 1 : 0, alpha: CGFloat(alpha))
  case (.fibre, .roughness), (.fibre, .glow): return CGColor(gray: 0, alpha: 0)
  }
}

func hatPlate(_ sheet: HatSheet, felt: HatTokens.Felt, paint: (CGContext, (HatInk) -> CGColor) -> Void) -> HatPlate {
  func pass(_ channel: HatChannel, grey: Bool) -> CGContext {
    let context = hatCanvas(sheet.width, sheet.height, grey: grey)
    paint(context) { tone($0, channel, felt) }
    return context
  }
  let height = pass(.height, grey: true)
  return HatPlate(colour: hatImage(pass(.colour, grey: false)), roughness: hatImage(pass(.roughness, grey: true)), normal: hatNormals(height, bump: felt.bump), glow: hatImage(pass(.glow, grey: false)))
}

private func hatNormals(_ height: CGContext, bump: Double) -> CGImage {
  let width = height.width
  let rows = height.height
  guard let data = height.data else { fatalError("no hat height data") }
  let source = data.bindMemory(to: UInt8.self, capacity: height.bytesPerRow * rows)
  let stride = height.bytesPerRow
  let out = hatCanvas(width, rows)
  guard let target = out.data?.bindMemory(to: UInt8.self, capacity: out.bytesPerRow * rows) else { fatalError("no hat normal data") }
  func sample(_ x: Int, _ y: Int) -> Double { Double(source[((y + rows) % rows) * stride + (x + width) % width]) / Double(Pixel.channelMax) }
  for y in 0..<rows {
    for x in 0..<width {
      let dx = (sample(x + 1, y) - sample(x - 1, y)) * bump
      let dy = (sample(x, y - 1) - sample(x, y + 1)) * bump
      let normal = simd_normalize(Vec(-dx, -dy, 1))
      let index = y * out.bytesPerRow + x * Pixel.bytes
      target[index] = UInt8((normal.x * HatRaster.half + HatRaster.half) * Double(Pixel.channelMax))
      target[index + 1] = UInt8((normal.y * HatRaster.half + HatRaster.half) * Double(Pixel.channelMax))
      target[index + 2] = UInt8((normal.z * HatRaster.half + HatRaster.half) * Double(Pixel.channelMax))
      target[index + 3] = UInt8(Pixel.channelMax)
    }
  }
  return hatImage(out)
}
