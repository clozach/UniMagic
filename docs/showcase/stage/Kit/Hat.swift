import AppKit
import SceneKit

struct HatState {
  let puff: Double?
  let glow: Double
  let night: Double
  let twinkle: Double
}

struct HatModel {
  let node: SCNNode
  let brim: Double
  let animate: (HatState) -> Void
}

enum HatCraft {
  static let hatLight = 1 << 9
  static let seenByAll = 1
  static let nudge = 1e-3
  static let up = Vec(0, 1, 0)
  static let across = Vec(0, 0, 1)
  static let afterSolids = 10
  static let near = 0.75
}

func makeHat(_ world: World) -> HatModel {
  let look = world.look
  let t = checkedHat(world.tokens.load("hat"))
  let shape = t.shape
  let mesh = t.mesh
  let line = hatSpine(shape, steps: mesh.spineSteps.count)
  let half = shape.thickness / 2
  let pixels = t.art.pixels

  let coneSheet = HatSheet(width: pixels, height: pixels, span: { 2 * .pi * hatGirth(shape, $0) }, length: shape.length)
  let felt = hatFelt(paintCone(look, t, coneSheet), t.felt, t.night, look, anisotropy: t.art.anisotropy)
  let cone = hatOutward(surface(columns: mesh.coneColumns.count, rows: mesh.coneRows.count, wraps: false) { u, v in conePoint(line, shape, v, u * 2 * .pi, wall: half) })
  cone.materials = [felt]

  let profile = brimProfile(shape, mesh)
  let brimSheet = HatSheet(width: pixels, height: pixels / 2, span: { 2 * .pi * hatProfileAt(profile, $0).x }, length: hatProfileLength(profile))
  let brimFelt = hatFelt(paintBrim(look, t, profile, brimSheet), t.felt, t.night, look, anisotropy: t.art.anisotropy)
  let brim = hatOutward(surface(columns: mesh.brimColumns.count, rows: mesh.brimRows.count, wraps: false) { u, v in brimWarp(shape, hatProfileAt(profile, v), u * 2 * .pi) })
  brim.materials = [brimFelt]

  let start = shape.drop / shape.length
  let liningLength = shape.length * (1 - start)
  let liningSheet = HatSheet(width: t.mouth.liningPixels, height: t.mouth.liningPixels, span: { 2 * .pi * hatGirth(shape, mix(start, 1, $0)) }, length: liningLength)
  let liningImage = paintLining(look, t.mouth, t.motif, liningSheet, warmth: look.colour(t.mouth.glow), fadeFrom: 0, fadeTo: t.mouth.liningFade, warm: { _ in 0 }, count: t.mouth.liningStarCount, seed: t.seeds.lining)
  let lining = hatLining(liningImage, reach: t.mouth.warmthReach / liningLength, boost: t.mouth.warmthBoost, saturation: t.mouth.saturation, anisotropy: t.art.anisotropy)
  let inside = hatOutward(surface(columns: mesh.liningColumns.count, rows: mesh.liningRows.count, wraps: false, flipped: true) { u, v in conePoint(line, shape, mix(start, 1, v), u * 2 * .pi, wall: -half) })
  inside.materials = [lining]

  let cord = hatCord(look, t.ropes, t.night)
  let ropes = t.ropes.at.all.map { s -> SCNNode in
    let place = line.at(s)
    let side = simd_normalize(simd_cross(HatCraft.across, place.tangent))
    let geometry = hatRope(ring: hatGirth(shape, s) * (1 + half) + t.ropes.pipe * (1 - t.ropes.sink), pipe: t.ropes.pipe, bulge: t.ropes.bulge, ropes: t.ropes, columns: mesh.ropeColumns.count, rows: mesh.ropeRows.count, centre: place.point, axis: place.tangent * -1, side: side)
    geometry.materials = [cord]
    return SCNNode(geometry: geometry)
  }

  let body = SCNNode()
  let solids = [SCNNode(geometry: cone), SCNNode(geometry: brim)] + ropes
  solids.forEach {
    $0.categoryBitMask = HatCraft.seenByAll | HatCraft.hatLight
    body.addChildNode($0)
  }
  let liningNode = SCNNode(geometry: inside)
  body.addChildNode(liningNode)

  let hazeImage = hatHazeImage(pixels: t.mouth.hazePixels, softness: t.mouth.hazeSoftness)
  let hazes = t.mouth.haze.map { haze -> (node: SCNNode, material: SCNMaterial, strength: Double) in
    let s = haze.depth / shape.length
    let size = hatGirth(shape, s) * (1 - half) * haze.radius * 2
    let plane = SCNPlane(width: size, height: size)
    let material = hatHaze(hazeImage, near: t.mouth.fadeNear, far: t.mouth.fadeFar, saturation: t.mouth.saturation)
    plane.materials = [material]
    let node = SCNNode(geometry: plane)
    node.simdPosition = SIMD3<Float>(line.at(s).point)
    node.castsShadow = false
    node.renderingOrder = HatCraft.afterSolids
    body.addChildNode(node)
    return (node, material, haze.level)
  }

  let lamp = SCNLight()
  lamp.type = .spot
  lamp.spotOuterAngle = CGFloat(t.mouth.lightAngle)
  lamp.spotInnerAngle = CGFloat(t.mouth.lightAngle / 2)
  lamp.attenuationFalloffExponent = 0
  lamp.categoryBitMask = HatCraft.hatLight
  lamp.intensity = 0
  let lampNode = SCNNode()
  lampNode.light = lamp
  lampNode.position = SCNVector3(0, -shape.drop / 2, 0)
  lampNode.eulerAngles.x = .pi / 2
  body.addChildNode(lampNode)

  let stars = brimStars(look, t, profile)
  stars.forEach { body.addChildNode($0.node) }

  let node = SCNNode()
  node.addChildNode(body)
  let feltMaterials = [felt, brimFelt]
  let brand = look.colour(t.mouth.glow)
  return HatModel(node: node, brim: shape.brim + shape.hem) { state in
    let squash = state.puff.map { level(t.puff, at: $0, power: t.puffPower) } ?? 1
    let wide = Float(1 / squash.squareRoot())
    body.simdScale = SIMD3<Float>(wide, Float(squash), wide)
    let tint = brand
    let glow = max(0, state.glow)
    lining.setValue(shaderColour(tint), forKey: "glowTint")
    lining.setValue(glow * t.mouth.warmth, forKey: "glowLevel")
    let unit = Double(simd_length(SIMD3<Float>(node.simdWorldTransform.columns.0.x, node.simdWorldTransform.columns.0.y, node.simdWorldTransform.columns.0.z)))
    let eye = world.cameraNode.simdWorldPosition
    for (haze, material, strength) in hazes {
      haze.simdLook(at: eye, up: world.cameraNode.simdWorldUp, localFront: SIMD3<Float>(0, 0, 1))
      material.setValue(unit, forKey: "unit")
      material.setValue(shaderColour(tint), forKey: "glowTint")
      material.setValue(glow * strength, forKey: "glowLevel")
    }
    lamp.intensity = CGFloat(glow * t.mouth.light * unit * unit)
    lamp.color = tint
    let night = clamp01(state.night)
    for material in feltMaterials {
      material.emission.intensity = CGFloat(night * t.night.emissive)
      material.setValue(night * t.night.rimLevel, forKey: "rimLevel")
    }
    cord.emission.intensity = CGFloat(night * t.ropes.glow)
    cord.setValue(night * t.night.rimLevel, forKey: "rimLevel")
    for (index, star) in stars.enumerated() { star.twinkle(state.twinkle, index) }
  }
}

private struct BrimStar {
  let node: SCNNode
  let twinkle: (Double, Int) -> Void
}

private func brimStars(_ look: Look, _ t: HatTokens, _ profile: [SIMD2<Double>]) -> [BrimStar] {
  let spec = t.twinkle
  let v = hatProfileFind(profile, reach: 1 + (t.shape.brim - 1) * spec.across, last: false)
  let shape = SCNShape(path: NSBezierPath(cgPath: hatStarPath(points: t.motif.points, size: 1, pinch: t.motif.pinch, alternate: t.motif.even)), extrusionDepth: spec.depth / spec.size)
  shape.chamferRadius = spec.depth / spec.size * spec.chamfer
  return spec.stars.map { sparkle in
    let angle = radians(sparkle.angle)
    let here = brimWarp(t.shape, hatProfileAt(profile, v), angle)
    let around = brimWarp(t.shape, hatProfileAt(profile, v), angle + HatCraft.nudge) - here
    let outward = brimWarp(t.shape, hatProfileAt(profile, v + HatCraft.nudge), angle) - here
    let normal = simd_normalize(simd_cross(around, outward))
    let up = simd_dot(normal, HatCraft.up) < 0 ? -normal : normal
    let material = matte(look.colour(sparkle.colour), roughness: t.felt.threadRoughness)
    material.emission.contents = look.colour(sparkle.colour)
    let geometry = shape.copy() as! SCNShape
    geometry.materials = [material]
    let holder = SCNNode()
    holder.simdPosition = SIMD3<Float>(here + up * spec.lift)
    holder.simdOrientation = simd_quatf(from: SIMD3<Float>(0, 0, 1), to: SIMD3<Float>(up))
    let star = SCNNode(geometry: geometry)
    holder.addChildNode(star)
    let count = Double(spec.stars.count)
    return BrimStar(node: holder) { time, slot in
      let phase = (time / spec.period - Double(slot) / count).truncatingRemainder(dividingBy: 1)
      let wrapped = phase < 0 ? phase + 1 : phase
      let flash = wrapped < spec.flash ? sin(.pi * wrapped / spec.flash) : 0
      star.simdScale = SIMD3<Float>(repeating: Float(spec.size * mix(spec.rest, spec.peak, flash)))
      star.eulerAngles.z = CGFloat(spec.spin * flash)
      material.emission.intensity = CGFloat(mix(spec.dim, spec.bright, flash))
    }
  }
}
