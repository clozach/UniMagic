import SceneKit

private enum Mesh {
  static let nudge = 1e-4
}

func surface(columns: Int, rows: Int, wraps: Bool, flipped: Bool = false, point: (Double, Double) -> Vec) -> SCNGeometry {
  let across = wraps ? columns : columns + 1
  var positions: [SCNVector3] = []
  var normals: [SCNVector3] = []
  var texture: [CGPoint] = []
  for row in 0...rows {
    let v = Double(row) / Double(rows)
    for column in 0..<across {
      let u = Double(column) / Double(columns)
      let here = point(u, v)
      let alongU = point(u + Mesh.nudge, v) - point(u - Mesh.nudge, v)
      let alongV = point(u, min(1, v + Mesh.nudge)) - point(u, max(0, v - Mesh.nudge))
      let raw = simd_cross(alongU, alongV)
      let length = simd_length(raw)
      let normal = length > 0 ? raw / length * (flipped ? -1 : 1) : Vec(0, 1, 0)
      positions.append(SCNVector3(here))
      normals.append(SCNVector3(normal))
      texture.append(CGPoint(x: u, y: v))
    }
  }
  var indices: [Int32] = []
  for row in 0..<rows {
    for column in 0..<columns {
      let next = wraps ? (column + 1) % columns : column + 1
      let a = Int32(row * across + column)
      let b = Int32(row * across + next)
      let c = Int32((row + 1) * across + column)
      let d = Int32((row + 1) * across + next)
      indices += flipped ? [a, b, c, b, d, c] : [a, c, b, b, c, d]
    }
  }
  return SCNGeometry(sources: [SCNGeometrySource(vertices: positions), SCNGeometrySource(normals: normals), SCNGeometrySource(textureCoordinates: texture)],
                     elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
}

extension SCNVector3 {
  init(_ v: Vec) { self.init(v.x, v.y, v.z) }
}
