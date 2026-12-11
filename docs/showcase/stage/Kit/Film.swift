import AppKit
import CoreImage
import Metal
import SceneKit

struct Reel {
  let renderer: SCNRenderer
  let context: CIContext
  let film: Look.Film
  let size: CGSize
  let sRGB: CGColorSpace
}

func makeReel(_ world: World) -> Reel {
  guard let device = MTLCreateSystemDefaultDevice() else { fatalError("no Metal device") }
  let renderer = SCNRenderer(device: device, options: nil)
  renderer.scene = world.scene
  renderer.pointOfView = world.cameraNode
  let linear = CGColorSpace(name: CGColorSpace.linearSRGB)!
  let context = CIContext(mtlDevice: device, options: [.workingColorSpace: linear, .workingFormat: CIFormat.RGBAh])
  let film = world.look.film
  return Reel(renderer: renderer, context: context, film: film, size: CGSize(width: film.width, height: film.height), sRGB: CGColorSpace(name: CGColorSpace.sRGB)!)
}

private enum Slice {
  static let middle = 0.5
}

extension Look.Film {
  func instant(frame: Int, sample: Int, of count: Int) -> Double {
    (Double(frame) + (Double(sample) + Slice.middle) / Double(count) * shutter) / framesPerSecond
  }

  func exposure(at time: Double) -> Double {
    let frames = time * framesPerSecond
    return (frames - frames.rounded(.down)) / shutter
  }

  func instants(from start: Double, through end: Double) -> [Double] {
    guard start <= end else { return [] }
    let frames = Int((start * framesPerSecond).rounded(.down))...Int((end * framesPerSecond).rounded(.down))
    return frames.flatMap { frame in (0..<samples.count).map { instant(frame: frame, sample: $0, of: samples.count) } }.filter { $0 >= start && $0 <= end }
  }
}

struct Finish {
  let vignette: Double
  let veil: Double
  let veilColour: NSColor
}

private enum Dither {
  static let step = 1.0 / Double(Pixel.channelMax)
  static let stride = (x: 131, y: 71)
}

func exposeFrame(_ reel: Reel, index: Int, samples: Int, finish: Finish, update: (Double) -> Void) -> CIImage {
  let share = CGFloat(1) / CGFloat(samples)
  var sum: CIImage?
  for sample in 0..<samples {
    let time = reel.film.instant(frame: index, sample: sample, of: samples)
    update(time)
    let shot = reel.renderer.snapshot(atTime: time, with: reel.size, antialiasingMode: .multisampling4X)
    guard let cg = shot.cgImage(forProposedRect: nil, context: nil, hints: nil) else { fatalError("no frame at \(time)") }
    let weighted = CIImage(cgImage: cg).applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: share)])
    sum = sum.map { weighted.applyingFilter("CIAdditionCompositing", parameters: [kCIInputBackgroundImageKey: $0]) } ?? weighted
  }
  guard let exposed = sum else { fatalError("a frame needs at least one sample") }
  let frame = CGRect(origin: .zero, size: reel.size)
  let graded = shaded(exposed, reel, strength: finish.vignette).cropped(to: frame)
  if finish.veil <= 0 { return dithered(graded, index: index, frame: frame) }
  let cover = CIImage(color: CIColor(cgColor: finish.veilColour.cgColor)).cropped(to: frame)
  let veiled = graded.applyingFilter("CIDissolveTransition", parameters: [kCIInputTargetImageKey: cover, kCIInputTimeKey: finish.veil]).cropped(to: frame)
  return dithered(veiled, index: index, frame: frame)
}

private func dithered(_ image: CIImage, index: Int, frame: CGRect) -> CIImage {
  guard let noise = CIFilter(name: "CIRandomGenerator")?.outputImage else { fatalError("no noise for the dither") }
  let step = CGFloat(Dither.step)
  let grain = noise
    .transformed(by: CGAffineTransform(translationX: CGFloat(index * Dither.stride.x), y: CGFloat(index * Dither.stride.y)))
    .cropped(to: frame)
    .settingAlphaOne(in: frame)
    .applyingFilter("CIColorMatrix", parameters: ["inputRVector": CIVector(x: step, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: step, z: 0, w: 0), "inputBVector": CIVector(x: 0, y: 0, z: step, w: 0)])
  return image
    .applyingFilter("CILinearToSRGBToneCurve")
    .applyingFilter("CILinearDodgeBlendMode", parameters: [kCIInputBackgroundImageKey: grain])
    .applyingFilter("CIColorMatrix", parameters: ["inputBiasVector": CIVector(x: -step / 2, y: -step / 2, z: -step / 2, w: 0)])
    .applyingFilter("CISRGBToneCurveToLinear")
    .cropped(to: frame)
}

private func shaded(_ image: CIImage, _ reel: Reel, strength: Double) -> CIImage {
  guard strength > 0 else { return image }
  let reach = hypot(reel.size.width, reel.size.height) / 2
  let edge = CIColor(red: CGFloat(1 - strength), green: CGFloat(1 - strength), blue: CGFloat(1 - strength))
  let mask = CIFilter(name: "CIRadialGradient", parameters: [
    "inputCenter": CIVector(x: reel.size.width / 2, y: reel.size.height / 2),
    "inputRadius0": reach * CGFloat(reel.film.vignetteInner),
    "inputRadius1": reach * CGFloat(reel.film.vignetteRadius),
    "inputColor0": CIColor(red: 1, green: 1, blue: 1),
    "inputColor1": edge,
  ])?.outputImage
  guard let mask else { fatalError("no radial gradient for the vignette") }
  return image.applyingFilter("CIMultiplyCompositing", parameters: [kCIInputBackgroundImageKey: mask.cropped(to: CGRect(origin: .zero, size: reel.size))])
}
