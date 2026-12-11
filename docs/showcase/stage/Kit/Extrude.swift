import AppKit
import SceneKit
import SceneKit.ModelIO

private enum Bevel {
  static let scales: [Double] = [1, 100]
  static let shares: [Double] = [1, 0.5, 0.25, 0]
  static let tolerance = 0.01
  static let corners = 3
  static let axes = 3
  static let forward = SIMD3<Float>(0, 0, 1)
}

struct Extruded {
  let geometry: SCNGeometry
  let bevel: Double
  let mended: Int
}

private struct Facing {
  let sources: [SCNGeometrySource]
  let mended: Int
}

private struct Build {
  let shape: SCNShape
  let scale: Double
  let error: Double
}

private func inkArea(_ path: CGPath, flatness: Double) -> Double {
  var area = 0.0, start = CGPoint.zero, last = CGPoint.zero
  let swept = { (from: CGPoint, to: CGPoint) in Double(from.x * to.y - to.x * from.y) / 2 }
  path.flattened(threshold: CGFloat(flatness)).applyWithBlock { element in
    let points = element.pointee.points
    switch element.pointee.type {
    case .moveToPoint:
      area += swept(last, start)
      start = points[0]
      last = start
    case .addLineToPoint:
      area += swept(last, points[0])
      last = points[0]
    case .closeSubpath:
      area += swept(last, start)
      last = start
    default: break
    }
  }
  return abs(area + swept(last, start))
}

private func faceAreas(_ shape: SCNShape) -> (front: Double, back: Double) {
  let mesh = MDLMesh(scnGeometry: shape)
  guard let positions = mesh.vertexAttributeData(forAttributeNamed: MDLVertexAttributePosition, as: .float3) else { fatalError("an extruded outline has no vertex positions to check") }
  let points = (0..<mesh.vertexCount).map { index -> SIMD2<Double> in
    let place = (positions.dataStart + index * positions.stride).assumingMemoryBound(to: Float.self)
    return SIMD2(Double(place[0]), Double(place[1]))
  }
  return (mesh.submeshes ?? []).reduce((front: 0.0, back: 0.0)) { total, any in
    guard let part = any as? MDLSubmesh, part.geometryType == .triangles else { fatalError("an extruded outline is not made of triangles") }
    let bytes = part.indexBuffer.map().bytes
    let corner = { (place: Int) -> SIMD2<Double> in
      switch part.indexType {
      case .uInt8: return points[Int(bytes.loadUnaligned(fromByteOffset: place, as: UInt8.self))]
      case .uInt16: return points[Int(bytes.loadUnaligned(fromByteOffset: place * MemoryLayout<UInt16>.size, as: UInt16.self))]
      case .uInt32: return points[Int(bytes.loadUnaligned(fromByteOffset: place * MemoryLayout<UInt32>.size, as: UInt32.self))]
      default: fatalError("an extruded outline has no triangle indices to check")
      }
    }
    return stride(from: 0, to: part.indexCount, by: Bevel.corners).reduce(total) { sum, first in
      let a = corner(first), b = corner(first + 1), c = corner(first + 2)
      let area = ((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)) / 2
      return area > 0 ? (front: sum.front + area, back: sum.back) : (front: sum.front, back: sum.back - area)
    }
  }
}

private func build(_ path: CGPath, depth: Double, radius: Double, flatness: Double, scale: Double, ink: Double) -> Build {
  var grow = CGAffineTransform(scaleX: scale, y: scale)
  let bezier = NSBezierPath(cgPath: path.copy(using: &grow) ?? path)
  bezier.flatness = flatness * scale
  let shape = SCNShape(path: bezier, extrusionDepth: depth * scale)
  shape.chamferRadius = radius * scale
  shape.chamferMode = .both
  let areas = faceAreas(shape), whole = ink * scale * scale
  return Build(shape: shape, scale: scale, error: max(abs(areas.front / whole - 1), abs(areas.back / whole - 1)))
}

private func vectors(_ source: SCNGeometrySource) -> [SIMD3<Float>] {
  guard source.usesFloatComponents, source.componentsPerVector == Bevel.axes, source.bytesPerComponent == MemoryLayout<Float>.size else {
    fatalError("an extruded outline keeps its points or normals in a form the stage does not read; it reads three 32-bit floats each")
  }
  return source.data.withUnsafeBytes { raw in
    (0..<source.vectorCount).map { index in
      let at = index * source.dataStride + source.dataOffset
      let axis = { (step: Int) in raw.loadUnaligned(fromByteOffset: at + step * MemoryLayout<Float>.size, as: Float.self) }
      return SIMD3(axis(0), axis(1), axis(2))
    }
  }
}

private func corners(_ element: SCNGeometryElement) -> [Int] {
  guard element.primitiveType == .triangles else { fatalError("an extruded outline is not made of triangles") }
  return element.data.withUnsafeBytes { raw in
    (0..<element.primitiveCount * Bevel.corners).map { place in
      switch element.bytesPerIndex {
      case MemoryLayout<UInt8>.size: return Int(raw.loadUnaligned(fromByteOffset: place, as: UInt8.self))
      case MemoryLayout<UInt16>.size: return Int(raw.loadUnaligned(fromByteOffset: place * MemoryLayout<UInt16>.size, as: UInt16.self))
      case MemoryLayout<UInt32>.size: return Int(raw.loadUnaligned(fromByteOffset: place * MemoryLayout<UInt32>.size, as: UInt32.self))
      default: fatalError("an extruded outline has no triangle indices to read")
      }
    }
  }
}

private func facing(_ shape: SCNShape) -> Facing {
  let kept = shape.sources(for: .normal)
  guard let aimed = kept.first, let placed = shape.sources(for: .vertex).first else { fatalError("an extruded outline has no normals to check") }
  let normals = vectors(aimed)
  let lost = Set(normals.indices.filter { index in
    let size = simd_length_squared(normals[index])
    return !(size > 0 && size.isFinite)
  })
  if lost.isEmpty { return Facing(sources: kept, mended: 0) }
  let places = vectors(placed)
  let around = shape.elements.reduce(into: [Int: SIMD3<Float>]()) { sums, element in
    let all = corners(element)
    for first in stride(from: 0, to: all.count, by: Bevel.corners) {
      let triangle = Array(all[first..<first + Bevel.corners])
      guard triangle.contains(where: lost.contains) else { continue }
      let face = simd_cross(places[triangle[1]] - places[triangle[0]], places[triangle[2]] - places[triangle[0]])
      for corner in triangle where lost.contains(corner) { sums[corner, default: .zero] += face }
    }
  }
  let sound = normals.indices.map { index -> SCNVector3 in
    guard lost.contains(index) else { return SCNVector3(normals[index]) }
    let sum = around[index] ?? .zero, length = simd_length(sum)
    return SCNVector3(length > 0 ? sum / length : Bevel.forward)
  }
  return Facing(sources: [SCNGeometrySource(normals: sound)], mended: lost.count)
}

private func settled(_ build: Build, bevel: Double) -> Extruded {
  let normals = facing(build.shape)
  if build.scale == 1 && normals.mended == 0 { return Extruded(geometry: build.shape, bevel: bevel, mended: 0) }
  let placed = build.scale == 1 ? build.shape.sources(for: .vertex) : [shrunk(build)]
  return Extruded(geometry: SCNGeometry(sources: placed + normals.sources + build.shape.sources(for: .texcoord), elements: build.shape.elements), bevel: bevel, mended: normals.mended)
}

private func shrunk(_ build: Build) -> SCNGeometrySource {
  guard let vertices = build.shape.sources(for: .vertex).first, vertices.vectorCount > 0 else { fatalError("an extruded outline kept no vertices to scale") }
  let shrunk = vertices.data.withUnsafeBytes { raw in
    (0..<vertices.vectorCount).map { index -> SCNVector3 in
      let at = index * vertices.dataStride + vertices.dataOffset
      let axis = { (step: Int) in CGFloat(Double(raw.loadUnaligned(fromByteOffset: at + step * MemoryLayout<Float>.size, as: Float.self)) / build.scale) }
      return SCNVector3(axis(0), axis(1), axis(2))
    }
  }
  return SCNGeometrySource(vertices: shrunk)
}

func extrude(_ path: CGPath, depth: Double, chamfer: Double, flatness: Double) -> Extruded? {
  let ink = inkArea(path, flatness: flatness)
  guard ink > 0 else { return nil }
  for share in Bevel.shares.prefix(chamfer > 0 ? Bevel.shares.count : 1) {
    let builds = Bevel.scales.map { build(path, depth: depth, radius: chamfer * share, flatness: flatness, scale: $0, ink: ink) }
    if let best = builds.min(by: { $0.error < $1.error }), best.error <= Bevel.tolerance { return settled(best, bevel: share) }
  }
  return nil
}
