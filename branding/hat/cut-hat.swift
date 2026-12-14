import Foundation
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
import AppKit

let args = CommandLine.arguments
let input = URL(fileURLWithPath: args[1]), outDir = URL(fileURLWithPath: args[2])
let source = CIImage(contentsOf: input)!
let size = source.extent.size
let handler = VNImageRequestHandler(ciImage: source)
let request = VNGenerateForegroundInstanceMaskRequest()
try handler.perform([request])
let result = request.results!.first!
let subject = CIImage(cvPixelBuffer: try result.generateScaledMaskForImage(forInstances: result.allInstances, from: handler))

let rim: [(CGFloat, CGFloat)] = [(100, 800), (135, 760), (200, 703), (300, 661), (400, 638), (500, 626), (600, 616), (700, 611), (800, 610), (900, 623), (970, 663), (1004, 713), (1060, 760), (1254, 760)]
let space = CGColorSpaceCreateDeviceGray()
let bitmap = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.none.rawValue)!
bitmap.setFillColor(gray: 0, alpha: 1); bitmap.fill(CGRect(origin: .zero, size: size))
bitmap.setFillColor(gray: 1, alpha: 1)
bitmap.beginPath()
bitmap.move(to: CGPoint(x: 0, y: 0)); bitmap.addLine(to: CGPoint(x: 0, y: size.height - 800))
for (x, y) in rim { bitmap.addLine(to: CGPoint(x: x, y: size.height - y)) }
bitmap.addLine(to: CGPoint(x: size.width, y: 0)); bitmap.closePath(); bitmap.fillPath()
let below = CIImage(cgImage: bitmap.makeImage()!).applyingGaussianBlur(sigma: 1.5).cropped(to: source.extent)
let multiply = CIFilter.multiplyCompositing()
multiply.inputImage = subject; multiply.backgroundImage = below
let mask = multiply.outputImage!.cropped(to: source.extent)

func tone(_ dark: CIColor, _ light: CIColor, contrast: Float) -> CIImage {
    let controls = CIFilter.colorControls()
    controls.inputImage = source; controls.saturation = 0; controls.contrast = contrast
    let map = CIFilter.falseColor()
    map.inputImage = controls.outputImage; map.color0 = dark; map.color1 = light
    let blend = CIFilter.blendWithMask()
    blend.inputImage = map.outputImage; blend.backgroundImage = CIImage(color: .clear).cropped(to: source.extent); blend.maskImage = mask
    return blend.outputImage!
}
func hex(_ value: UInt32) -> CIColor {
    CIColor(red: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255, blue: CGFloat(value & 0xFF) / 255)
}
let box = CGRect(x: 96, y: size.height - 1212, width: 936, height: 612)
let context = CIContext()
for (name, image) in [("hat-light", tone(hex(0x2A1F18), hex(0xFBF6EC), contrast: 1.08)), ("hat-dark", tone(hex(0x0E0A08), hex(0xF0E2CC), contrast: 1.0))] {
    let scale = 468 / box.width
    let cropped = image.cropped(to: box).transformed(by: CGAffineTransform(translationX: -box.minX, y: -box.minY))
    let lanczos = CIFilter.lanczosScaleTransform()
    lanczos.inputImage = cropped; lanczos.scale = Float(scale); lanczos.aspectRatio = 1
    let output = lanczos.outputImage!
    try context.writePNGRepresentation(of: output, to: outDir.appendingPathComponent(name + ".png"), format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
    print(name, output.extent)
}
