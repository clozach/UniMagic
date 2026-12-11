import SceneKit

struct Sign: Decodable {
  let at: Position
  let height: Double
  let delay: Double
  let appear: Double
}

struct Line: Decodable {
  let text: String
  let at: Position
  let height: Double
  let delay: Double
  let appear: Double
}

struct Last: Decodable {
  let delay: Double
  let flight: Double
  let apex: Double
  let settle: Double
  let rest: Position
  let size: Double
  let peak: Double
  let style: String
  let power: Double
  let burst: Double
  let seed: UInt64
}

struct FinaleSweep: Decodable {
  let delay: Double
  let over: Double
}

struct Rising: Decodable {
  let delay: Double
  let over: Double
  let height: Double
  let above: Double
  let toward: Double
  let small: Double
  let growPower: Double
  let overshoot: Double
}

struct FinaleHold: Decodable {
  let least: Double
  let most: Double
}

struct FinaleExit: Decodable {
  let hop: String
  let before: Double
  let over: Double
  let power: Double
  let holds: FinaleHold
}

struct Finale: Decodable {
  let stream: LandingRamp
  let counter: Sign
  let caption: Line
  let last: Last
  let sweep: FinaleSweep
  let wordmark: Rising
  let exit: FinaleExit
}

struct FinaleClock {
  let start: Double
  let poured: Double
  let leaves: Double
  let landed: Double
  let rises: Double
  let sweeps: Double

  init(_ beat: Finale, landing: (String) -> Double) {
    start = landing(beat.stream.lands) + beat.stream.delay
    poured = start + beat.stream.over
    leaves = poured + beat.last.delay
    landed = leaves + beat.last.flight
    rises = landed + beat.wordmark.delay
    sweeps = landed + beat.sweep.delay
  }

  var puffs: [Double] { [leaves, rises] }
}

private func facingCamera(_ from: Vec, camera: Vec) -> simd_quatf {
  let (yaw, pitch) = aim(camera - from)
  return simd_quatf(angle: Float(yaw), axis: SIMD3<Float>(0, 1, 0)) * simd_quatf(angle: Float(pitch), axis: SIMD3<Float>(1, 0, 0))
}

private func lastSolid(_ world: World, _ last: Lettering, style: String) -> SCNNode {
  guard case .outline(let font) = last.drawn else { fatalError("the last character \(last.hexseq) has no outline") }
  return faceSolid(world, last.symbol, face: font, style: style)
}

func finale(_ stage: Stage, _ beat: Finale, _ ride: Ride, rail: Rail) -> [Update] {
  let world = stage.world
  let camera = { (time: Double) in eye(rail, at: time) }
  let clock = FinaleClock(beat, landing: ride.landing)
  let start = clock.start
  let sight = FieldSight(view: { FrameView(rail, stage.look, at: $0) }, instants: stage.look.film.instants(from: start, through: stage.board.seconds))
  let field = makeField(world, census: stage.census,
                        pour: FieldSpout(start: start, over: beat.stream.over, power: beat.stream.power, mouth: ride.mouth, up: ride.up, camera: camera, sight: sight))
  world.root.addChildNode(field.node)

  let spout = ride.mouth(start)
  let ground = Vec(spout.x, 0, spout.z)

  let counter = makeCounter(world, upTo: field.total)
  counter.node.simdScale = SIMD3<Float>(repeating: Float(beat.counter.height))
  world.root.addChildNode(counter.node)

  let caption = makeCaption(world, beat.caption.text)
  caption.node.simdScale = SIMD3<Float>(repeating: Float(beat.caption.height))
  world.root.addChildNode(caption.node)

  let last = lastSolid(world, field.last, style: beat.last.style)
  world.root.addChildNode(last)
  guard field.stream.end == clock.poured else { fatalError("the field pours until \(field.stream.end) s, but the finale's clock says \(clock.poured) s") }
  let leaves = clock.leaves
  let landed = clock.landed
  let rest = ground + beat.last.rest.vec
  let burst = makeBurst(stage.world, spark: stage.look.spark, at: landed, seed: beat.last.seed, scale: beat.last.burst)
  burst.node.simdPosition = SIMD3<Float>(rest)
  world.root.addChildNode(burst.node)

  let wordmark = makeWordmark(world)
  world.root.addChildNode(wordmark.node)
  let risesAt = clock.rises
  let sweepAt = clock.sweeps
  let tips = ride.leaving(beat.exit.hop)
  let exitAt = tips - beat.exit.before
  let held = exitAt - risesAt - beat.wordmark.over
  guard held >= beat.exit.holds.least, held <= beat.exit.holds.most else {
    fatalError("the end card holds for \(held) s, from the name's rise at \(risesAt + beat.wordmark.over) s to the count's fade at \(exitAt) s; beats.finale.exit holds asks for \(beat.exit.holds.least) to \(beat.exit.holds.most) s. Change hop \(beat.exit.hop)'s delay")
  }
  let seat = ride.mouth(risesAt) + Vec(0, beat.wordmark.above, beat.wordmark.toward)
  let box = wordmark.node.boundingBox
  let view = FrameView(rail, stage.look, at: tips)
  let corners = [box.min.x, box.max.x].flatMap { x in [box.min.y, box.max.y].map { y in seat + Vec(Double(x), Double(y), 0) * beat.wordmark.height } }
  guard corners.allSatisfy({ view.holds($0, extent: 0) }) else {
    fatalError("the name is not whole inside the frame at \(tips) s, when hop \(beat.exit.hop) leaves; lower beats.finale.wordmark above or height, or hold the camera farther back")
  }
  let countAt = start + beat.counter.delay
  let captionAt = start + beat.caption.delay

  return [{ time in
    let eye = camera(time)
    let sweeping = time >= sweepAt && time <= sweepAt + beat.sweep.over
    field.update(FieldMoment(time: time, camera: eye, sweep: sweeping ? span(time, from: sweepAt, for: beat.sweep.over) : nil))

    let gone = Ease.inOut(span(time, from: exitAt, for: beat.exit.over), power: beat.exit.power)
    let shown = 1 - gone
    let casts = stage.look.film.exposure(at: time) < shown

    let night = ride.night(time)
    counter.night(night)
    caption.night(night)
    wordmark.night(night)

    let frame = stage.frameStart(time)
    counter.node.isHidden = time < countAt || gone >= 1
    counter.show(field.stream.launched(by: frame) + (frame >= landed ? 1 : 0))
    counter.node.opacity = CGFloat(span(time, from: countAt, for: beat.counter.appear) * shown)
    counter.node.enumerateHierarchy { node, _ in node.castsShadow = casts }
    counter.node.simdPosition = SIMD3<Float>(ground + beat.counter.at.vec)

    caption.node.isHidden = time < captionAt || gone >= 1
    caption.node.opacity = CGFloat(span(time, from: captionAt, for: beat.caption.appear) * shown)
    caption.node.simdPosition = SIMD3<Float>(ground + beat.caption.at.vec)

    let age = (time - leaves) / beat.last.flight
    last.isHidden = age < 0 || gone >= 1
    if !last.isHidden {
      let eased = Ease.inOut(age, power: beat.last.power)
      let mouth = ride.mouth(leaves)
      let place = curve(mouth, mouth + ride.up(leaves) * beat.last.apex, rest + Vec(0, beat.last.settle, 0), rest, eased)
      last.simdPosition = SIMD3<Float>(place)
      last.opacity = CGFloat(shown)
      last.castsShadow = casts
      last.simdOrientation = facingCamera(place, camera: eye)
      last.simdScale = SIMD3<Float>(repeating: Float(beat.last.size * mix(1, beat.last.peak, sin(.pi * clamp01(age)))))
    }
    burst.update(time)

    let risen = span(time, from: risesAt, for: beat.wordmark.over)
    wordmark.node.isHidden = time < risesAt
    let mouth = ride.mouth(risesAt)
    wordmark.node.simdPosition = SIMD3<Float>(mouth + Vec(0, beat.wordmark.above * Ease.back(risen, overshoot: beat.wordmark.overshoot), beat.wordmark.toward))
    wordmark.node.simdScale = SIMD3<Float>(repeating: Float(beat.wordmark.height * mix(beat.wordmark.small, 1, Ease.out(risen, power: beat.wordmark.growPower))))
  }]
}
