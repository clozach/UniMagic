import AppKit
import SceneKit

enum KeycapMesh {
  static let keyHeight = 1.0
  static let panelHeight = 1.0
  static let corners = 4
  static let quarter = Double.pi / 2
  static let nudge = 1e-5
}

struct KeycapOutline {
  let halfWidth: Double
  let halfHeight: Double
  let radius: Double
}

private func rim(_ outline: KeycapOutline, _ u: Double, arcShare: Double) -> (x: Double, y: Double) {
  let turns = u * Double(KeycapMesh.corners)
  let quadrant = (Int(floor(turns)) % KeycapMesh.corners + KeycapMesh.corners) % KeycapMesh.corners
  let along = turns - floor(turns)
  let a = outline.halfWidth - outline.radius
  let b = outline.halfHeight - outline.radius
  let centres = [(a, b), (-a, b), (-a, -b), (a, -b)]
  func arc(_ index: Int, _ angle: Double) -> (x: Double, y: Double) {
    (centres[index].0 + outline.radius * cos(angle), centres[index].1 + outline.radius * sin(angle))
  }
  let start = Double(quadrant) * KeycapMesh.quarter
  if along < arcShare { return arc(quadrant, start + along / arcShare * KeycapMesh.quarter) }
  let from = arc(quadrant, start + KeycapMesh.quarter)
  let to = arc((quadrant + 1) % KeycapMesh.corners, start + KeycapMesh.quarter)
  let t = (along - arcShare) / (1 - arcShare)
  return (mix(from.x, to.x, t), mix(from.y, to.y, t))
}

private struct Profile {
  let cap: DeskTokens.Cap
  let mesh: DeskTokens.Mesh
  let base: KeycapOutline

  var rows: Int { mesh.wallRows.count + mesh.edgeRows.count + mesh.topRows.count }
  var wallEnd: Double { Double(mesh.wallRows.count) / Double(rows) }
  var edgeEnd: Double { Double(mesh.wallRows.count + mesh.edgeRows.count) / Double(rows) }
  var top: KeycapOutline {
    let inset = cap.taper + cap.edge
    return KeycapOutline(halfWidth: base.halfWidth - inset, halfHeight: base.halfHeight - inset, radius: max(mesh.leastRadius, base.radius - inset))
  }

  func dish(_ x: Double, _ y: Double) -> Double {
    let face = top
    let across = max(0, abs(x) - (face.halfWidth - face.halfHeight)) / face.halfHeight
    return -cap.dish * max(0, 1 - across * across) * max(0, 1 - (y / face.halfHeight) * (y / face.halfHeight))
  }

  func point(_ u: Double, _ v: Double) -> Vec {
    if v >= edgeEnd {
      let scale = 1 - (v - edgeEnd) / (1 - edgeEnd)
      let p = rim(top, u, arcShare: mesh.arcShare)
      return Vec(p.x * scale, p.y * scale, dish(p.x * scale, p.y * scale))
    }
    let inset: Double
    let z: Double
    if v < wallEnd {
      let t = v / wallEnd
      inset = cap.taper * t
      z = -cap.height + (cap.height - cap.edge) * t
    } else {
      let angle = (v - wallEnd) / (edgeEnd - wallEnd) * KeycapMesh.quarter
      inset = cap.taper + cap.edge * (1 - cos(angle))
      z = -cap.edge + cap.edge * sin(angle)
    }
    let p = rim(KeycapOutline(halfWidth: base.halfWidth - inset, halfHeight: base.halfHeight - inset, radius: max(mesh.leastRadius, base.radius - inset)), u, arcShare: mesh.arcShare)
    return Vec(p.x, p.y, z)
  }

  func normal(_ u: Double, _ v: Double) -> Vec {
    if v >= edgeEnd {
      let p = point(u, v)
      let slopeX = (dish(p.x + KeycapMesh.nudge, p.y) - dish(p.x - KeycapMesh.nudge, p.y)) / (2 * KeycapMesh.nudge)
      let slopeY = (dish(p.x, p.y + KeycapMesh.nudge) - dish(p.x, p.y - KeycapMesh.nudge)) / (2 * KeycapMesh.nudge)
      return simd_normalize(Vec(-slopeX, -slopeY, 1))
    }
    let alongU = point(u + KeycapMesh.nudge, v) - point(u - KeycapMesh.nudge, v)
    let alongV = point(u, min(edgeEnd, v + KeycapMesh.nudge)) - point(u, max(0, v - KeycapMesh.nudge))
    return simd_normalize(simd_cross(alongU, alongV))
  }
}

func capGeometry(_ cap: DeskTokens.Cap, mesh: DeskTokens.Mesh, base: KeycapOutline) -> SCNGeometry {
  let profile = Profile(cap: cap, mesh: mesh, base: base)
  let columns = mesh.columns.count
  let grid = (0...profile.rows).flatMap { row in (0..<columns).map { column in (Double(column) / Double(columns), Double(row) / Double(profile.rows)) } }
  let positions = grid.map { profile.point($0.0, $0.1) }
  let normals = grid.map { profile.normal($0.0, $0.1) }
  let planar = positions.map { CGPoint(x: ($0.x + base.halfWidth) / (2 * base.halfWidth), y: (base.halfHeight - $0.y) / (2 * base.halfHeight)) }
  let indices = (0..<profile.rows).flatMap { row in
    (0..<columns).flatMap { column -> [Int32] in
      let next = (column + 1) % columns
      let a = Int32(row * columns + column)
      let b = Int32(row * columns + next)
      let c = Int32((row + 1) * columns + column)
      let d = Int32((row + 1) * columns + next)
      return [a, b, c, b, d, c]
    }
  }
  return SCNGeometry(sources: [SCNGeometrySource(vertices: positions.map(SCNVector3.init)), SCNGeometrySource(normals: normals.map(SCNVector3.init)), SCNGeometrySource(textureCoordinates: planar)],
                     elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
}

func keycapRoundedSlab(width: Double, height: Double, corner: Double, depth: Double, chamfer: Double, flatness: Double, hole: KeycapOutline? = nil) -> SCNShape {
  let path = NSBezierPath(roundedRect: NSRect(x: -width / 2, y: -height / 2, width: width, height: height), xRadius: corner, yRadius: corner)
  if let hole {
    path.appendRoundedRect(NSRect(x: -hole.halfWidth, y: -hole.halfHeight, width: hole.halfWidth * 2, height: hole.halfHeight * 2), xRadius: hole.radius, yRadius: hole.radius)
    path.windingRule = .evenOdd
  }
  path.flatness = CGFloat(flatness)
  let shape = SCNShape(path: path, extrusionDepth: depth)
  shape.chamferRadius = chamfer
  shape.chamferMode = .front
  return shape
}
