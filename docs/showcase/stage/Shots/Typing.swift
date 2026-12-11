import SceneKit

struct Typing: Decodable {
  let station: StationSpec
  let glyph: String
  let style: String
  let tap: String
  let field: String
  let beside: Double
  let lands: Instant
  let wait: Double
  let rise: Double
  let pop: Double
  let hop: Double
  let power: Double
  let small: Double
  let large: Double
  let stand: Stand

  struct Stand: Decodable {
    let size: Double
    let rock: Double
    let rate: Double
    let calm: Double
  }
}

func typing(_ stage: Stage, _ beat: Typing, _ station: Station, _ timeline: Timeline) -> [Update] {
  let node = stage.solid(beat.glyph, style: beat.style, for: "beats.typing.glyph")
  node.isHidden = true
  station.phone.node.addChildNode(node)
  let touch = station.touch(beat.tap)
  guard station.take.confirmed(beat.glyph) else { fatalError("take \(station.take.id) passed no check of its own that names \(beat.glyph), so nothing shows the tap put it in the message") }
  let field = station.take.frame(beat.field)
  let leaves = station.film(touch.up) + beat.wait
  let lands = timeline.time(beat.lands)
  guard lands > leaves else { fatalError("\(beat.glyph) lands at \(lands) s, before it leaves its tile at \(leaves) s") }
  let turns = mix(leaves, lands, beat.rise)
  let landing = Take.Point(x: field.x + field.width * beat.beside, y: field.y + field.height / 2)
  let from = station.onGlass(x: touch.x, y: touch.y, out: stage.look.cue.lift)
  let turnAt = station.onGlass(x: touch.x, y: landing.y, out: beat.pop)
  let proud = stage.look.cue.lift + stage.look.solid.depth * beat.stand.size / 2
  let foot = station.onGlass(x: landing.x, y: field.y, out: proud)
  let standing: (Double) -> (centre: Vec, lean: simd_quatf) = { since in
    let swing = beat.stand.rock * exp(-max(0, since) / beat.stand.calm) * sin(2 * .pi * beat.stand.rate * max(0, since))
    let lean = turn(roll: swing)
    return (foot + Vec(lean.act(SIMD3<Float>(0, 1, 0))) * (beat.stand.size / 2), lean)
  }
  let to = standing(0).centre
  let up = simd_normalize(turnAt - from)
  return [{ time in
    node.isHidden = time < leaves
    if node.isHidden { return }
    let stood = standing(time - lands)
    let rising = Ease.inOut(span(time, from: leaves, for: turns - leaves), power: beat.power)
    let gliding = Ease.inOut(span(time, from: turns, for: lands - turns), power: beat.power)
    let place = time < turns ? mix(from, turnAt, rising) : time < lands ? mix(turnAt, to, gliding) + up * (sin(.pi * gliding) * beat.hop) : stood.centre
    node.simdPosition = SIMD3<Float>(place)
    node.simdOrientation = stood.lean
    let size = time < turns ? mix(beat.small, beat.large, rising) : mix(beat.large, beat.stand.size, gliding)
    node.simdScale = SIMD3<Float>(repeating: Float(size))
  }]
}
