import AppKit
import SceneKit

struct World {
  let scene: SCNScene
  let look: Look
  let tokens: Tokens
  let floor: SCNFloor
  let key: SCNNode
  let fill: SCNNode
  let cameraNode: SCNNode
  let camera: SCNCamera
  let styles: [String: SolidStyle]
  let glyphs: GlyphCache

  var root: SCNNode { scene.rootNode }

  func style(_ name: String) -> SolidStyle {
    guard let found = styles[name] else { fatalError("look.json has no colour named \(name)") }
    return found
  }
}

private enum Category {
  static let shadowCatcher = 1 << 2
}

func makeWorld(_ look: Look, _ tokens: Tokens) -> World {
  let scene = SCNScene()
  scene.lightingEnvironment.contents = skyImage(look)

  let floor = SCNFloor()
  floor.reflectionFalloffEnd = CGFloat(look.floor.reflectionFalloff)
  let ground = SCNMaterial()
  ground.lightingModel = .constant
  floor.materials = [ground]
  let floorNode = SCNNode(geometry: floor)
  scene.rootNode.addChildNode(floorNode)

  let shade = SCNMaterial()
  shade.lightingModel = .shadowOnly
  let catcher = SCNPlane(width: CGFloat(look.floor.shadowSpan), height: CGFloat(look.floor.shadowSpan))
  catcher.materials = [shade]
  let catcherNode = SCNNode(geometry: catcher)
  catcherNode.eulerAngles.x = -.pi / 2
  catcherNode.position.y = CGFloat(look.floor.shadowLift)
  catcherNode.castsShadow = false
  catcherNode.categoryBitMask = Category.shadowCatcher
  floor.reflectionCategoryBitMask = ~Category.shadowCatcher
  scene.rootNode.addChildNode(catcherNode)

  let key = SCNNode()
  let keyLight = SCNLight()
  keyLight.type = .directional
  keyLight.castsShadow = true
  keyLight.shadowMode = .forward
  keyLight.shadowSampleCount = look.light.shadowSamples
  keyLight.shadowRadius = CGFloat(look.light.shadowRadius)
  keyLight.shadowMapSize = CGSize(width: look.light.shadowMap, height: look.light.shadowMap)
  keyLight.automaticallyAdjustsShadowProjection = true
  keyLight.maximumShadowDistance = CGFloat(look.light.shadowReach)
  keyLight.shadowCascadeCount = look.light.cascades
  key.light = keyLight
  key.eulerAngles = SCNVector3(look.light.pitch, look.light.yaw, 0)
  scene.rootNode.addChildNode(key)

  let fill = SCNNode()
  let fillLight = SCNLight()
  fillLight.type = .directional
  fill.light = fillLight
  fill.eulerAngles = SCNVector3(look.light.fillPitch, look.light.fillYaw, 0)
  scene.rootNode.addChildNode(fill)

  let camera = SCNCamera()
  camera.wantsHDR = true
  camera.wantsExposureAdaptation = false
  camera.wantsDepthOfField = true
  camera.fStop = CGFloat(look.lens.fStop)
  camera.focalLength = CGFloat(look.lens.focalLength)
  camera.apertureBladeCount = look.lens.apertureBlades
  camera.bloomBlurRadius = CGFloat(look.lens.bloomBlur)
  camera.screenSpaceAmbientOcclusionIntensity = CGFloat(look.lens.occlusion)
  camera.screenSpaceAmbientOcclusionRadius = CGFloat(look.lens.occlusionRadius)
  camera.zNear = look.lens.near
  camera.zFar = look.lens.far
  let cameraNode = SCNNode()
  cameraNode.camera = camera
  scene.rootNode.addChildNode(cameraNode)

  return World(scene: scene, look: look, tokens: tokens, floor: floor, key: key, fill: fill, cameraNode: cameraNode, camera: camera, styles: makeStyles(look), glyphs: GlyphCache())
}

private func skyImage(_ look: Look) -> NSImage {
  let size = NSSize(width: look.environment.pixels * 2, height: look.environment.pixels)
  let image = NSImage(size: size)
  image.lockFocus()
  let colours = [look.colour(look.environment.bottom), look.colour(look.environment.middle), look.colour(look.environment.top)]
  NSGradient(colors: colours)?.draw(in: NSRect(origin: .zero, size: size), angle: 90)
  image.unlockFocus()
  return image
}

func applyMood(_ world: World, night: Double) {
  let look = world.look
  let day = look.day
  let dark = look.night
  func blend(_ a: Double, _ b: Double) -> Double { mix(a, b, night) }
  let background = look.colour(day.background).mixed(look.colour(dark.background), night)
  world.scene.background.contents = background
  world.scene.fogColor = background
  world.scene.fogStartDistance = CGFloat(blend(day.fogStart, dark.fogStart))
  world.scene.fogEndDistance = CGFloat(blend(day.fogEnd, dark.fogEnd))
  world.scene.lightingEnvironment.intensity = CGFloat(blend(day.environment, dark.environment))
  if let material = world.floor.firstMaterial {
    material.diffuse.contents = look.colour(day.floor).mixed(look.colour(dark.floor), night)
  }
  world.floor.reflectivity = CGFloat(blend(day.floorReflection, dark.floorReflection))
  world.key.light?.intensity = CGFloat(blend(day.key, dark.key))
  world.key.light?.color = look.colour(day.keyTint).mixed(look.colour(dark.keyTint), night)
  world.key.light?.shadowColor = NSColor(white: 0, alpha: CGFloat(blend(day.shadow, dark.shadow)))
  world.fill.light?.intensity = CGFloat(blend(day.fill, dark.fill))
  world.fill.light?.color = look.colour(day.fillTint).mixed(look.colour(dark.fillTint), night)
  world.camera.bloomIntensity = CGFloat(blend(day.bloom, dark.bloom))
  world.camera.bloomThreshold = CGFloat(blend(day.bloomThreshold, dark.bloomThreshold))
  world.camera.exposureOffset = CGFloat(blend(day.exposure, dark.exposure))
  glow(world.styles, ember(look, night: night))
}

func ember(_ look: Look, night: Double) -> Double { mix(look.day.ember, look.night.ember, night) }

func vignette(_ look: Look, night: Double) -> Double { mix(look.day.vignette, look.night.vignette, night) }
