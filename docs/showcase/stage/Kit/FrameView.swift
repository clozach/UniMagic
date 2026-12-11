import Foundation
import SceneKit

struct Patch {
  static let frame = -1.0...1.0

  let across: ClosedRange<Double>
  let up: ClosedRange<Double>

  func shares(_ other: Patch) -> Bool {
    min(across.upperBound, other.across.upperBound) > max(across.lowerBound, other.across.lowerBound)
      && min(up.upperBound, other.up.upperBound) > max(up.lowerBound, other.up.lowerBound)
  }
}

struct FrameView {
  let lens: Pose
  let halfTall: Double
  let halfWide: Double

  init(_ rail: Rail, _ look: Look, at time: Double) {
    lens = pose(rail, at: time, lens: look.lens)
    halfTall = tan(radians(lens.fieldOfView) / 2)
    halfWide = halfTall * Double(look.film.width) / Double(look.film.height)
  }

  private func seen(_ point: Vec) -> (ahead: Double, right: Double, up: Double) {
    let ahead = simd_normalize(lens.target - lens.position)
    let right = simd_normalize(simd_cross(ahead, Vec(0, 1, 0)))
    let offset = point - lens.position
    return (simd_dot(offset, ahead), simd_dot(offset, right), simd_dot(offset, simd_cross(right, ahead)))
  }

  func outside(_ point: Vec, extent: Double) -> Bool {
    let at = seen(point), depth = max(0, at.ahead)
    return at.ahead + extent < 0 || abs(at.right) - extent > halfWide * depth || abs(at.up) - extent > halfTall * depth
  }

  func patch(_ point: Vec, extent: Double) -> Patch? {
    let at = seen(point)
    guard at.ahead > extent else { return nil }
    let wide = halfWide * at.ahead, tall = halfTall * at.ahead
    let across = ((at.right - extent) / wide)...((at.right + extent) / wide)
    let up = ((at.up - extent) / tall)...((at.up + extent) / tall)
    guard across.overlaps(Patch.frame), up.overlaps(Patch.frame) else { return nil }
    return Patch(across: across.clamped(to: Patch.frame), up: up.clamped(to: Patch.frame))
  }

  func holds(_ point: Vec, extent: Double) -> Bool {
    let at = seen(point)
    return at.ahead - extent > 0 && abs(at.right) + extent <= halfWide * at.ahead && abs(at.up) + extent <= halfTall * at.ahead
  }
}
