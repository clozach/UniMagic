import AppKit
import SceneKit

struct Panel {
  let node: SCNNode
  let show: (CGImage) -> Void
  let point: (Double, Double, Double) -> Vec
}

func screenPoint(_ x: Double, _ y: Double, pixels: (width: Double, height: Double), size: (width: Double, height: Double), z: Double) -> Vec {
  Vec((x / pixels.width - 0.5) * size.width, (0.5 - y / pixels.height) * size.height, z)
}

private final class Showing {
  var image: CGImage?
}

func makePanel(_ world: World, pixels: CGSize) -> Panel {
  let tokens: DeskTokens = world.tokens.load("desk")
  let look = tokens.panel
  let height = KeycapMesh.panelHeight
  let width = Double(pixels.width / pixels.height)
  let corner = look.cornerPixels / Double(pixels.height)
  let node = SCNNode()

  let slab = keycapRoundedSlab(width: width + look.rim * 2, height: height + look.rim * 2, corner: corner + look.rim, depth: look.depth, chamfer: look.chamfer, flatness: tokens.mesh.flatness)
  slab.chamferMode = .both
  slab.materials = [matte(world.look.colour(look.edge), roughness: look.roughness)]
  node.addChildNode(SCNNode(geometry: slab))

  let plane = SCNPlane(width: width, height: height)
  plane.cornerRadius = corner
  plane.cornerSegmentCount = tokens.mesh.cornerSegments.count
  let glass = screenGlass(anisotropy: world.look.film.anisotropy)
  plane.materials = [glass]
  let front = look.depth / 2 + look.lift
  let glassNode = SCNNode(geometry: plane)
  glassNode.position.z = CGFloat(front)
  glassNode.castsShadow = false
  node.addChildNode(glassNode)

  let showing = Showing()
  return Panel(node: node, show: { image in
    if showing.image === image { return }
    showing.image = image
    glass.diffuse.contents = image
  }, point: { x, y, above in
    screenPoint(x, y, pixels: (Double(pixels.width), Double(pixels.height)), size: (width, height), z: front + above)
  })
}
