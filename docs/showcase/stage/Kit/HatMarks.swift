import AppKit
import SceneKit

enum HatRaster {
  static let wraps: [Double] = [-1, 0, 1]
  static let gradientStops = 24
  static let swirlSteps = 40
  static let half = 0.5
  static let ropeAspect = 8
}

func hatMottle(_ context: CGContext, _ mottle: HatTokens.Mottle, seed: UInt64, ink: (HatInk) -> CGColor) {
  var dice = Dice(seed)
  for _ in 0..<mottle.count {
    let size = mottle.size * dice.between(mottle.spread.low, mottle.spread.high)
    context.setFillColor(ink(.fibre(light: dice.unit() < mottle.lightShare, alpha: mottle.alpha * dice.unit())))
    context.fillEllipse(in: CGRect(x: dice.between(0, Double(context.width)), y: dice.between(0, Double(context.height)), width: size * dice.between(mottle.stretch.low, mottle.stretch.high), height: size))
  }
}

func hatHatching(_ context: CGContext, _ hatching: HatTokens.Hatching, share: Double, seed: UInt64, ink: (HatInk) -> CGColor) {
  var dice = Dice(seed)
  let width = Double(context.width)
  let height = Double(context.height)
  let lean = radians(hatching.angle)
  let spread = radians(hatching.spread)
  context.setLineCap(.round)
  for _ in 0..<Int(Double(hatching.count) * share) {
    let start = CGPoint(x: dice.between(0, width), y: dice.between(0, height))
    let angle = lean + dice.between(-spread, spread)
    let reach = dice.between(hatching.length.low, hatching.length.high)
    context.setStrokeColor(ink(.fibre(light: dice.unit() < hatching.lightShare, alpha: hatching.alpha * dice.unit())))
    context.setLineWidth(CGFloat(dice.between(hatching.width.low, hatching.width.high)))
    context.move(to: start)
    context.addLine(to: CGPoint(x: start.x + cos(angle) * reach, y: start.y + sin(angle) * reach))
    context.strokePath()
  }
}

func hatStarPath(points: Int, size: Double, pinch: Double, alternate: Double) -> CGPath {
  let path = CGMutablePath()
  for index in 0..<(points * 2) {
    let tip = index.isMultiple(of: 2)
    let reach = tip ? (index.isMultiple(of: 4) ? 1 : alternate) : pinch
    let angle = Double(index) * .pi / Double(points)
    let spot = CGPoint(x: sin(angle) * size * reach, y: cos(angle) * size * reach)
    if index == 0 { path.move(to: spot) } else { path.addLine(to: spot) }
  }
  path.closeSubpath()
  return path
}

func hatMoonPath(size: Double, bite cut: HatTokens.Bite) -> CGPath {
  moonPath(disc: CGRect(x: -size, y: -size, width: size * 2, height: size * 2), bite: CGRect(x: -size * cut.shift, y: -size * cut.drop, width: size * cut.size, height: size * cut.size))
}

func hatSwirlPath(size: Double, swirl: HatTokens.Swirl) -> CGPath {
  let path = CGMutablePath()
  let steps = HatRaster.swirlSteps
  let points = (0...steps).map { index -> CGPoint in
    let s = Double(index) / Double(steps) * 2 - 1
    return CGPoint(x: s * size, y: sin(s * .pi) * size * swirl.rise)
  }
  path.addLines(between: points)
  for (end, turn) in [(points[0], -1.0), (points[steps], 1.0)] {
    let curl = (0...steps).map { index -> CGPoint in
      let s = Double(index) / Double(steps)
      let angle = s * swirl.turns * 2 * .pi
      let reach = size * swirl.curl * (1 - s * swirl.tighten)
      return CGPoint(x: end.x + turn * (sin(angle) * reach), y: end.y - (1 - cos(angle)) * reach * turn)
    }
    path.addLines(between: curl)
  }
  return path
}

func hatStamp(_ context: CGContext, _ sheet: HatSheet, _ path: CGPath, u: Double, v: Double, colour: CGColor, stroke: Double? = nil, turn: Double = 0) {
  let scale = sheet.scale(v)
  for wrap in HatRaster.wraps {
    context.saveGState()
    let spot = sheet.pixel(u + wrap, v)
    context.translateBy(x: spot.x, y: spot.y)
    context.scaleBy(x: scale.width, y: scale.height)
    context.rotate(by: CGFloat(turn))
    context.addPath(path)
    if let width = stroke {
      context.setStrokeColor(colour)
      context.setLineWidth(CGFloat(width))
      context.setLineCap(.round)
      context.strokePath()
    } else {
      context.setFillColor(colour)
      context.fillPath()
    }
    context.restoreGState()
  }
}

func hatStitch(_ context: CGContext, _ sheet: HatSheet, colour: CGColor, dash: Double, width: Double, from: (u: Double, v: Double), to: (u: Double, v: Double)) {
  let samples = max(2, Int(Double(sheet.width + sheet.height) / 2))
  var walked = 0.0
  var previous = from
  context.setStrokeColor(colour)
  context.setLineCap(.round)
  for index in 1...samples {
    let s = Double(index) / Double(samples)
    let here = (u: mix(from.u, to.u, s), v: mix(from.v, to.v, s))
    let step = simd_length(SIMD2((here.u - previous.u) * sheet.span(here.v), (here.v - previous.v) * sheet.length))
    let on = (walked / dash).truncatingRemainder(dividingBy: 2) < 1
    walked += step
    if on {
      let scale = sheet.scale(here.v)
      context.setLineWidth(CGFloat(width * scale.height))
      for wrap in HatRaster.wraps {
        context.move(to: sheet.pixel(previous.u + wrap, previous.v))
        context.addLine(to: sheet.pixel(here.u + wrap, here.v))
      }
      context.strokePath()
    }
    previous = here
  }
}

func hatBands(_ context: CGContext, _ sheet: HatSheet, from: Double, to: Double, colour: (Double) -> CGColor) {
  let steps = max(1, Int(abs(to - from) * Double(sheet.height)))
  for index in 0..<steps {
    let a = mix(from, to, Double(index) / Double(steps))
    let b = mix(from, to, Double(index + 1) / Double(steps))
    context.setFillColor(colour((a + b) / 2))
    let top = sheet.pixel(0, a)
    let bottom = sheet.pixel(1, b)
    context.fill(CGRect(x: 0, y: min(top.y, bottom.y), width: CGFloat(sheet.width), height: abs(top.y - bottom.y) + 1))
  }
}

func hatHazeImage(pixels: Int, softness: Double) -> CGImage {
  let context = hatCanvas(pixels, pixels)
  let stops = (0...HatRaster.gradientStops).map { Double($0) / Double(HatRaster.gradientStops) }
  let colours = stops.map { CGColor(gray: CGFloat(pow(1 - $0, softness)), alpha: 1) }
  guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(), colors: colours as CFArray, locations: stops.map { CGFloat($0) }) else { fatalError("no haze gradient") }
  let centre = CGPoint(x: Double(pixels) / 2, y: Double(pixels) / 2)
  context.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: CGFloat(pixels) / 2, options: [])
  return hatImage(context)
}

func hatRopeImage(_ look: Look, _ tunnel: HatTokens.Tunnel, _ ropes: HatTokens.Ropes, facing: Double) -> CGImage {
  let width = tunnel.rimPixels
  let height = max(1, width / HatRaster.ropeAspect)
  let context = hatCanvas(width, height)
  let light = look.colour(tunnel.rimLight)
  let dark = look.colour(tunnel.rimDark)
  for y in 0..<height {
    for x in 0..<width {
      let a = Double(x) / Double(width) * 2 * .pi
      let b = (1 - Double(y) / Double(height)) * 2 * .pi
      let shade = HatRaster.half + HatRaster.half * cos(b - facing)
      let strand = 1 - tunnel.rimStrandShade + tunnel.rimStrandShade * cos(ropes.strands * b + ropes.twists * a)
      context.setFillColor(dark.mixed(light, shade * strand).cgColor)
      context.fill(CGRect(x: x, y: y, width: 1, height: 1))
    }
  }
  return hatImage(context)
}
