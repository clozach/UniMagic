import AppKit
import SceneKit

enum Pixel {
  static let bytes = 4
  static let channelBits = 8
  static let channelMax = 255
  static let channelMask: UInt32 = 0xFF
  static let hexDigits = 6
}

extension NSColor {
  convenience init(hex: String) {
    let digits = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    guard digits.count == Pixel.hexDigits, let value = UInt32(digits, radix: 16) else { fatalError("not a colour: \(hex)") }
    let channel = { (shift: Int) in CGFloat((value >> UInt32(shift)) & Pixel.channelMask) / CGFloat(Pixel.channelMax) }
    self.init(srgbRed: channel(Pixel.channelBits * 2), green: channel(Pixel.channelBits), blue: channel(0), alpha: 1)
  }

  func mixed(_ other: NSColor, _ amount: Double) -> NSColor {
    blended(withFraction: CGFloat(clamp01(amount)), of: other) ?? self
  }
}

typealias Shade = SIMD3<Double>

private enum Transfer {
  static let knee = 0.04045
  static let slope = 12.92
  static let offset = 0.055
  static let power = 2.4
}

func linearShade(_ colour: NSColor) -> Shade {
  guard let rgb = colour.usingColorSpace(.sRGB) else { fatalError("colour without sRGB form") }
  func line(_ c: CGFloat) -> Double {
    let v = Double(c)
    return v <= Transfer.knee ? v / Transfer.slope : pow((v + Transfer.offset) / (1 + Transfer.offset), Transfer.power)
  }
  return Shade(line(rgb.redComponent), line(rgb.greenComponent), line(rgb.blueComponent))
}

func shaderColour(_ colour: NSColor) -> NSValue { NSValue(scnVector3: SCNVector3(linearShade(colour))) }

private enum Dielectric {
  static let metalness = 0.0
}

func matte(_ colour: NSColor, roughness: Double) -> SCNMaterial {
  physical(colour, roughness: roughness, metalness: Dielectric.metalness)
}

func physical(_ colour: NSColor, roughness: Double, metalness: Double) -> SCNMaterial {
  let material = SCNMaterial()
  material.lightingModel = .physicallyBased
  material.diffuse.contents = colour
  material.roughness.contents = roughness
  material.metalness.contents = metalness
  return material
}

private enum Mirror {
  static let floorHeight = 0.0
  static let skip = "#pragma body\nif (scn_frame.inverseViewTransform[3].y < \(floorHeight)) { discard_fragment(); }\n"
}

func hideFromMirror(_ material: SCNMaterial) {
  var modifiers = material.shaderModifiers ?? [:]
  guard modifiers[.surface] == nil else { fatalError("a material hidden from the floor's mirror needs its surface shader free") }
  modifiers[.surface] = Mirror.skip
  material.shaderModifiers = modifiers
}

func lit(_ contents: Any) -> SCNMaterial {
  let material = SCNMaterial()
  material.lightingModel = .constant
  material.diffuse.contents = contents
  return material
}

func screenGlass(anisotropy: Double) -> SCNMaterial {
  let glass = lit(NSColor.black)
  glass.diffuse.mipFilter = .linear
  glass.diffuse.maxAnisotropy = CGFloat(anisotropy)
  return glass
}

private func solidStyle(_ look: Look, _ name: String) -> SolidStyle {
  let tint = look.colour(name)
  let face = matte(tint, roughness: look.solid.roughness)
  let side = matte(tint.mixed(.black, look.solid.sideShade), roughness: look.solid.sideRoughness)
  face.emission.contents = tint
  side.emission.contents = tint
  return SolidStyle(face: face, side: side)
}

func makeStyles(_ look: Look) -> [String: SolidStyle] {
  Dictionary(uniqueKeysWithValues: look.palette.keys.map { ($0, solidStyle(look, $0)) })
}

func glow(_ styles: [String: SolidStyle], _ amount: Double) {
  for style in styles.values {
    style.face.emission.intensity = amount
    style.side.emission.intensity = amount
  }
}
