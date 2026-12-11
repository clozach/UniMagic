import Foundation
import simd

enum Square {
  static let diagonal = 2.0.squareRoot()
}

typealias Vec = SIMD3<Double>

func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }

func span(_ time: Double, from start: Double, for length: Double) -> Double {
  length <= 0 ? (time >= start ? 1 : 0) : clamp01((time - start) / length)
}

func mix(_ a: Double, _ b: Double, _ x: Double) -> Double { a + (b - a) * x }

func mix(_ a: Vec, _ b: Vec, _ x: Double) -> Vec { a + (b - a) * x }

func midpoint(_ a: Vec, _ b: Vec) -> Vec { mix(a, b, 0.5) }

enum Ease {
  static func out(_ x: Double, power: Double) -> Double { 1 - pow(1 - clamp01(x), power) }

  static func into(_ x: Double, power: Double) -> Double { pow(clamp01(x), power) }

  static func inOut(_ x: Double, power: Double) -> Double {
    let c = clamp01(x)
    return c < 0.5 ? pow(2 * c, power) / 2 : 1 - pow(2 - 2 * c, power) / 2
  }

  static func back(_ x: Double, overshoot: Double) -> Double {
    let c = clamp01(x) - 1
    return 1 + (overshoot + 1) * c * c * c + overshoot * c * c
  }
}

private enum Angle {
  static let halfTurnDegrees = 180.0
}

func radians(_ degrees: Double) -> Double { degrees * .pi / Angle.halfTurnDegrees }

func degrees(_ radians: Double) -> Double { radians * Angle.halfTurnDegrees / .pi }

func turn(yaw: Double = 0, lean: Double = 0, roll: Double = 0) -> simd_quatf {
  simd_quatf(angle: Float(radians(yaw)), axis: SIMD3<Float>(0, 1, 0)) * simd_quatf(angle: Float(radians(lean)), axis: SIMD3<Float>(1, 0, 0))
    * simd_quatf(angle: Float(radians(roll)), axis: SIMD3<Float>(0, 0, 1))
}

func aim(_ toward: Vec) -> (yaw: Double, pitch: Double) {
  (atan2(toward.x, toward.z), -atan2(toward.y, simd_length(SIMD2(toward.x, toward.z))))
}

func curve(_ a: Vec, _ b: Vec, _ c: Vec, _ d: Vec, _ x: Double) -> Vec {
  let y = 1 - x
  return a * (y * y * y) + b * (3 * y * y * x) + c * (3 * y * x * x) + d * (x * x * x)
}
