import AppKit
import SceneKit

struct HatSpine {
  let knots: [(point: Vec, tangent: Vec)]

  func at(_ s: Double) -> (point: Vec, tangent: Vec) {
    let scaled = clamp01(s) * Double(knots.count - 1)
    let index = min(knots.count - 2, Int(scaled))
    let part = scaled - Double(index)
    let here = knots[index], next = knots[index + 1]
    return (mix(here.point, next.point, part), simd_normalize(mix(here.tangent, next.tangent, part)))
  }
}

func hatSmooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
  let c = clamp01((x - a) / (b - a))
  return c * c * (3 - 2 * c)
}

func hatSpine(_ shape: HatTokens.Shape, steps: Int) -> HatSpine {
  let step = shape.length / Double(steps)
  let tangents = (0...steps).map { index -> Vec in
    let s = Double(index) / Double(steps)
    let angle = radians(shape.bend * hatSmooth(shape.bendFrom, shape.bendTo, s) + shape.curl * pow(s, shape.curlPower))
    return Vec(sin(angle), -cos(angle), 0)
  }
  let points = tangents.dropLast().reduce(into: [Vec(0, 0, 0)]) { line, tangent in line.append(line[line.count - 1] + tangent * step) }
  return HatSpine(knots: zip(points, tangents).map { (point: $0, tangent: $1) })
}

func hatGirth(_ shape: HatTokens.Shape, _ s: Double) -> Double {
  shape.tip + (1 - shape.tip) * pow(1 - pow(clamp01(s), shape.taperReach), shape.taperPower) * (1 + shape.bulge * sin(.pi * s))
}

private func crease(_ shape: HatTokens.Shape, _ s: Double, _ angle: Double) -> Double {
  1 + shape.crease * hatSmooth(shape.creaseFrom, shape.bendTo, s) * sin(shape.creases * angle + shape.creaseTwist * s)
}

func conePoint(_ line: HatSpine, _ shape: HatTokens.Shape, _ s: Double, _ angle: Double, wall: Double) -> Vec {
  let place = line.at(s)
  let side = simd_normalize(simd_cross(HatCraft.across, place.tangent))
  return place.point + (side * cos(angle) + HatCraft.across * sin(angle)) * hatGirth(shape, s) * (1 + wall) * crease(shape, s, angle)
}

private func chaikin(_ points: [SIMD2<Double>], rounds: Int) -> [SIMD2<Double>] {
  (0..<rounds).reduce(points) { line, _ in
    let inner = zip(line, line.dropFirst()).flatMap { a, b in [a * HatCraft.near + b * (1 - HatCraft.near), a * (1 - HatCraft.near) + b * HatCraft.near] }
    return [line[0]] + inner + [line[line.count - 1]]
  }
}

private func resample(_ points: [SIMD2<Double>], count: Int) -> [SIMD2<Double>] {
  let lengths = zip(points, points.dropFirst()).map { simd_length($1 - $0) }
  let total = lengths.reduce(0, +)
  var walked = 0.0
  var index = 0
  return (0..<count).map { step in
    let target = total * Double(step) / Double(count - 1)
    while index < lengths.count - 1 && walked + lengths[index] < target {
      walked += lengths[index]
      index += 1
    }
    let part = lengths[index] > 0 ? clamp01((target - walked) / lengths[index]) : 0
    return points[index] + (points[index + 1] - points[index]) * part
  }
}

private func brimMiddle(_ shape: HatTokens.Shape, _ x: Double) -> (point: SIMD2<Double>, normal: SIMD2<Double>) {
  let point = SIMD2(1 + x * (shape.brim - 1), shape.brimLift * pow(x, shape.liftPower))
  let slope = shape.brimLift * shape.liftPower * pow(x, shape.liftPower - 1) / (shape.brim - 1)
  return (point, simd_normalize(SIMD2(-slope, 1)))
}

func brimProfile(_ shape: HatTokens.Shape, _ mesh: HatTokens.Mesh) -> [SIMD2<Double>] {
  let half = shape.thickness / 2
  let hem = shape.hem
  let top = shape.samples.map { x -> SIMD2<Double> in let m = brimMiddle(shape, x); return m.point + m.normal * half }
  let bottom = shape.samples.reversed().map { x -> SIMD2<Double> in let m = brimMiddle(shape, x); return m.point - m.normal * half }
  let end = brimMiddle(shape, 1).point
  let bead = [end + SIMD2(0, half + hem * shape.bead.rise), end + SIMD2(hem, half + hem * shape.bead.crest), end + SIMD2(hem * shape.bead.reach, -half * shape.bead.tuck), end + SIMD2(hem * shape.bead.under, -half - hem * shape.bead.under)]
  let inner = hatGirth(shape, shape.drop / shape.length) * (1 - half)
  let outer = hatGirth(shape, half / shape.length) * (1 + half)
  let control = [SIMD2(inner, -shape.drop), SIMD2(1 - half, 0), SIMD2(1 - half, half * 2)] + top + bead + bottom + [SIMD2(outer, -half), SIMD2(outer - shape.thickness, -shape.thickness)]
  return resample(chaikin(control, rounds: mesh.smoothing), count: mesh.brimRows.count + 1)
}

func brimWarp(_ shape: HatTokens.Shape, _ p: SIMD2<Double>, _ angle: Double) -> Vec {
  let ramp = hatSmooth(0, 1, (p.x - 1) / (shape.brim - 1))
  let wobble = 1 + shape.brimWobble * sin(shape.wobbleLobes * angle + shape.wobblePhase) * ramp
  let reach = p.x > 1 ? 1 + (p.x - 1) * wobble : p.x
  let wave = shape.waves.reduce(0) { $0 + $1.share * sin($1.lobes * angle + $1.phase) }
  return Vec(cos(angle) * reach, p.y + shape.brimWave * ramp * wave, sin(angle) * reach)
}

func hatProfileAt(_ profile: [SIMD2<Double>], _ v: Double) -> SIMD2<Double> {
  let scaled = clamp01(v) * Double(profile.count - 1)
  let index = min(profile.count - 2, Int(scaled))
  return profile[index] + (profile[index + 1] - profile[index]) * (scaled - Double(index))
}

func hatProfileLength(_ profile: [SIMD2<Double>]) -> Double { zip(profile, profile.dropFirst()).map { simd_length($1 - $0) }.reduce(0, +) }

func hatProfileFind(_ profile: [SIMD2<Double>], reach: Double, last: Bool) -> Double {
  let crossings = zip(profile.indices, zip(profile, profile.dropFirst())).filter { _, pair in (pair.0.x - reach) * (pair.1.x - reach) <= 0 }
  guard let hit = last ? crossings.last : crossings.first else { fatalError("tokens/hat.json puts a mark \(reach) crown radii from the axis, where the hat's outline never reaches") }
  let (a, b) = hit.1
  let part = b.x != a.x ? (reach - a.x) / (b.x - a.x) : 0
  return (Double(hit.0) + part) / Double(profile.count - 1)
}

func hatOutward(_ geometry: SCNGeometry) -> SCNGeometry {
  guard let element = geometry.elements.first else { return geometry }
  let count = element.primitiveCount * 3
  let indices = element.data.withUnsafeBytes { Array($0.bindMemory(to: Int32.self).prefix(count)) }
  let turned = stride(from: 0, to: count, by: 3).flatMap { [indices[$0], indices[$0 + 2], indices[$0 + 1]] }
  return SCNGeometry(sources: geometry.sources, elements: [SCNGeometryElement(indices: turned, primitiveType: .triangles)])
}

func hatRope(ring: Double, pipe: Double, bulge: Double, ropes: HatTokens.Ropes, columns: Int, rows: Int, centre: Vec, axis: Vec, side: Vec) -> SCNGeometry {
  let other = simd_cross(axis, side)
  return hatOutward(surface(columns: columns, rows: rows, wraps: false) { u, v in
    let a = u * 2 * .pi
    let b = v * 2 * .pi
    let thick = pipe * (1 + bulge * cos(ropes.strands * b + ropes.twists * a))
    let out = side * cos(a) + other * sin(a)
    return centre + out * (ring + thick * cos(b)) - axis * (thick * sin(b))
  })
}
