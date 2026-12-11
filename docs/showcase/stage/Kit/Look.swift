import AppKit
import SceneKit

struct Look: Decodable {
  struct Film: Decodable {
    let width: Int
    let height: Int
    let framesPerSecond: Double
    let samples: AtLeastOne
    let shutter: Double
    let vignetteInner: Double
    let vignetteRadius: Double
    let anisotropy: Double
    let quality: Int
    let effort: String
  }

  struct Environment: Decodable {
    let top: String
    let middle: String
    let bottom: String
    let pixels: Int
  }

  struct Mood: Decodable {
    let background: String
    let floor: String
    let floorReflection: Double
    let environment: Double
    let key: Double
    let keyTint: String
    let fill: Double
    let fillTint: String
    let shadow: Double
    let bloom: Double
    let bloomThreshold: Double
    let exposure: Double
    let fogStart: Double
    let fogEnd: Double
    let vignette: Double
    let ember: Double
  }

  struct Lens: Decodable {
    let fieldOfView: Double
    let fStop: Double
    let focalLength: Double
    let apertureBlades: Int
    let bloomBlur: Double
    let occlusion: Double
    let occlusionRadius: Double
    let focusPower: Double
    let near: Double
    let far: Double
  }

  struct KeyLight: Decodable {
    let pitch: Double
    let yaw: Double
    let shadowRadius: Double
    let shadowSamples: Int
    let shadowMap: Int
    let fillPitch: Double
    let fillYaw: Double
    let shadowReach: Double
    let cascades: Int
  }

  struct Floor: Decodable {
    let reflectionFalloff: Double
    let shadowLift: Double
    let shadowSpan: Double
  }

  struct Solid: Decodable {
    let depth: Double
    let chamfer: Double
    let flatness: Double
    let roughness: Double
    let sideRoughness: Double
    let sideShade: Double
  }

  let film: Film
  let palette: [String: String]
  let environment: Environment
  let day: Mood
  let night: Mood
  let lens: Lens
  let light: KeyLight
  let solid: Solid
  let phone: Device
  let cue: Cue
  let spark: Spark
  let drift: Drift
  let floor: Floor
  let veil: String

  func colour(_ name: String) -> NSColor {
    guard let hex = palette[name] else { fatalError("look.json has no colour named \(name)") }
    return NSColor(hex: hex)
  }

  static func load(_ url: URL) -> Look {
    let look: Look = decodeFile(url)
    let spark = look.spark
    let pairs = [("count", Double(spark.countLow), Double(spark.countHigh)), ("size", spark.sizeLow, spark.sizeHigh), ("reach", spark.reachLow, spark.reachHigh), ("seconds", spark.secondsLow, spark.secondsHigh)]
    if let wrong = pairs.first(where: { $0.1 > $0.2 }) { fatalError("\(url.path): spark.\(wrong.0)Low \(wrong.1) is above spark.\(wrong.0)High \(wrong.2)") }
    guard spark.countLow >= 1 else { fatalError("\(url.path): spark.countLow must be at least 1") }
    return look
  }
}

func decodeFile<T: Decodable>(_ url: URL) -> T {
  do { return try JSONDecoder().decode(T.self, from: Data(contentsOf: url)) } catch { fatalError("\(url.path): \(error)") }
}

struct Tokens {
  let folder: URL

  func load<T: Decodable>(_ name: String) -> T {
    decodeFile(folder.appendingPathComponent("\(name).json"))
  }
}
