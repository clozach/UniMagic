import AppKit
import SceneKit

extension Look {
  struct Device: Decodable {
    let height: Double
    let depth: Double
    let bezel: Double
    let corner: Double
    let screenCorner: Double
    let edge: Double
    let body: String
    let roughness: Double
    let metalness: Double
    let lift: Double
    let flatness: Double
    let cornerSegments: AtLeastOne
  }

  struct Cue: Decodable {
    let disc: Double
    let ringFrom: Double
    let ringTo: Double
    let ringWidth: Double
    let ringSeconds: Double
    let ringLeast: Double
    let ringLift: Double
    let lead: Double
    let fade: Double
    let pressed: Double
    let fill: String
    let rim: String
    let edge: String
    let edgeWidth: Double
    let edgeAlpha: Double
    let fillAlpha: Double
    let lift: Double
    let pool: AtLeastOne
    let arrive: Double
    let arrivePower: Double
    let ringPower: Double
    let ringFadePower: Double
  }
}

struct Phone {
  let node: SCNNode
  let glass: SCNMaterial
  let width: Double
  let height: Double
  let lift: Double
  let cues: [(disc: SCNNode, ring: SCNNode)]
  let shown: Shown
}

final class Shown {
  var index: Int?
}

func makePhone(_ look: Look, device: Look.Device, cue: Look.Cue, screen: Take.Screen) -> Phone {
  let glassHeight = device.height - device.bezel * 2
  let glassWidth = glassHeight * screen.width / screen.height
  let bodyWidth = glassWidth + device.bezel * 2
  let outline = NSBezierPath(roundedRect: NSRect(x: -bodyWidth / 2, y: -device.height / 2, width: bodyWidth, height: device.height), xRadius: device.corner, yRadius: device.corner)
  outline.flatness = device.flatness
  let slab = SCNShape(path: outline, extrusionDepth: device.depth)
  slab.chamferRadius = device.edge
  slab.chamferMode = .both
  slab.materials = [physical(look.colour(device.body), roughness: device.roughness, metalness: device.metalness)]
  let node = SCNNode()
  node.addChildNode(SCNNode(geometry: slab))

  let plane = SCNPlane(width: glassWidth, height: glassHeight)
  plane.cornerRadius = device.screenCorner
  plane.cornerSegmentCount = device.cornerSegments.count
  let glass = screenGlass(anisotropy: look.film.anisotropy)
  plane.materials = [glass]
  let glassNode = SCNNode(geometry: plane)
  glassNode.position.z = device.depth / 2 + device.lift
  node.addChildNode(glassNode)

  let unit = glassHeight / screen.height
  let cues = (0..<cue.pool.count).map { _ -> (disc: SCNNode, ring: SCNNode) in
    let disc = SCNNode(geometry: SCNCylinder(radius: cue.disc * unit, height: cue.lift))
    let fill = lit(look.colour(cue.fill))
    fill.transparency = cue.fillAlpha
    fill.blendMode = .alpha
    disc.geometry?.materials = [fill]
    disc.eulerAngles.x = .pi / 2
    let ring = SCNNode(geometry: SCNTube(innerRadius: (cue.ringFrom - cue.ringWidth) * unit, outerRadius: cue.ringFrom * unit, height: cue.lift))
    let rim = lit(look.colour(cue.rim))
    rim.blendMode = .alpha
    ring.geometry?.materials = [rim]
    ring.eulerAngles.x = .pi / 2
    let outline = SCNNode(geometry: SCNTube(innerRadius: (cue.ringFrom - cue.ringWidth - cue.edgeWidth) * unit, outerRadius: (cue.ringFrom + cue.edgeWidth) * unit, height: cue.lift))
    let edge = lit(look.colour(cue.edge))
    edge.transparency = cue.edgeAlpha
    edge.blendMode = .alpha
    outline.geometry?.materials = [edge]
    outline.simdPosition.y = -Float(cue.lift)
    outline.castsShadow = false
    ring.addChildNode(outline)
    [disc, ring].forEach { $0.isHidden = true; $0.castsShadow = false; node.addChildNode($0) }
    return (disc, ring)
  }
  return Phone(node: node, glass: glass, width: glassWidth, height: glassHeight, lift: device.depth / 2 + device.lift, cues: cues, shown: Shown())
}

func local(_ phone: Phone, x: Double, y: Double, screen: Take.Screen, above: Double = 0) -> Vec {
  screenPoint(x, y, pixels: (screen.width, screen.height), size: (phone.width, phone.height), z: phone.lift + above)
}

func show(_ phone: Phone, _ footage: Footage, at seconds: Double) {
  let frame = footage.frame(at: seconds)
  guard phone.shown.index != frame.index else { return }
  phone.glass.diffuse.contents = frame.image
  phone.shown.index = frame.index
}

private func ringLife(_ touch: Take.Touch, speed: Double, cue: Look.Cue) -> Double {
  let longest = cue.ringSeconds * speed
  let answer = touch.answered.map { $0 - touch.down } ?? longest
  return min(longest, max(cue.ringLeast * speed, answer))
}

private func cueLife(_ touch: Take.Touch, speed: Double, cue: Look.Cue) -> ClosedRange<Double> {
  (touch.down - cue.lead * speed)...max(touch.up + cue.fade * speed, touch.down + ringLife(touch, speed: speed, cue: cue))
}

func checkCues(_ touches: [Take.Touch], clip: Clip, cue: Look.Cue, station: String) {
  let speed = clip.speed
  for touch in touches {
    let life = cueLife(touch, speed: speed, cue: cue)
    if !clip.plays(life) {
      fatalError("station \(station) cuts the cue of the touch \(touch.name) (\(life.lowerBound) to \(life.upperBound) s of take \(clip.take)) at the edge of its clip, \(clip.from) to \(clip.until) s; move the clip's from or until off that cue")
    }
    let starts = life.lowerBound
    let live = touches.filter { cueLife($0, speed: speed, cue: cue).contains(starts) }
    if live.count > cue.pool.count {
      fatalError("station \(station) shows \(live.count) touch cues at once when the cue for \(touch.name) starts (\(live.map(\.name))), but look.json cue.pool is \(cue.pool.count); raise it")
    }
  }
}

func showCues(_ phone: Phone, _ touches: [Take.Touch], screen: Take.Screen, at seconds: Double, speed: Double, cue: Look.Cue) {
  let lead = cue.lead * speed
  let fade = cue.fade * speed
  let live = touches.filter { cueLife($0, speed: speed, cue: cue).contains(seconds) }
  for (slot, pair) in phone.cues.enumerated() {
    guard slot < live.count else { pair.disc.isHidden = true; pair.ring.isHidden = true; continue }
    let touch = live[live.startIndex + slot]
    let place = touch.gesture.place(span(seconds, from: touch.down, for: touch.up - touch.down))
    let arriving = span(seconds, from: touch.down - lead, for: lead)
    let leaving = span(seconds, from: touch.up, for: fade)
    let pressed = seconds >= touch.down && seconds <= touch.up
    pair.disc.isHidden = false
    pair.disc.simdPosition = SIMD3<Float>(local(phone, x: place.x, y: place.y, screen: screen, above: cue.lift))
    pair.disc.opacity = CGFloat(Ease.out(arriving, power: cue.arrivePower) * (1 - leaving))
    let squeeze = Float(pressed ? cue.pressed : mix(cue.arrive, 1, Ease.out(arriving, power: cue.arrivePower)))
    pair.disc.simdScale = SIMD3<Float>(squeeze, 1, squeeze)
    let ripple = span(seconds, from: touch.down, for: ringLife(touch, speed: speed, cue: cue))
    pair.ring.isHidden = seconds < touch.down || ripple >= 1
    pair.ring.simdPosition = SIMD3<Float>(local(phone, x: touch.x, y: touch.y, screen: screen, above: cue.ringLift))
    let room = min(touch.x, screen.width - touch.x, touch.y, screen.height - touch.y)
    let widest = min(cue.ringTo, max(cue.ringFrom, room))
    let grown = Float(mix(1, widest / cue.ringFrom, Ease.out(ripple, power: cue.ringPower)))
    pair.ring.simdScale = SIMD3<Float>(grown, 1, grown)
    pair.ring.opacity = CGFloat(1 - Ease.into(ripple, power: cue.ringFadePower))
  }
}
