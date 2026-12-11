import AppKit
import CoreText
import SceneKit

struct Spelling: Decodable {
  struct Line: Decodable {
    let x: Double
    let y: Double
    let out: Double
  }

  struct Lift: Decodable {
    let hold: Double
    let over: Double
    let apex: Double
    let small: Double
    let power: Double
    let overshoot: Double
  }

  enum Route: Decodable {
    case arc(apex: Double)
    case hook(corner: Line)
  }

  struct Fall: Decodable {
    let over: Double
    let power: Double
    let route: Route
  }

  enum Rest: Decodable {
    case waits(line: Line, from: Instant, stagger: Double, fall: Fall)
    case straight(fall: Fall)
  }

  struct Word: Decodable {
    let station: String
    let text: String
    let rest: Rest
  }

  let key: String
  let weight: Double
  let style: String
  let height: Double
  let tracking: Double
  let shrink: Double
  let solid: WordTokens.Solid
  let lift: Lift
  let words: [Word]
}

private struct Typed {
  let letter: Character
  let touch: Take.Touch
}

private struct Piece {
  let shape: SCNGeometry
  let centre: Double
}

private func isKey(_ touch: Take.Touch, _ key: String) -> Bool { touch.name.hasPrefix(key) && touch.name.count == key.count + 1 }

private func typedRuns(_ station: Station, key: String) -> [[Typed]] {
  station.played.sorted { $0.down < $1.down }.reduce(into: (runs: [[Typed]](), open: false)) { state, touch in
    guard isKey(touch, key), let letter = touch.name.last else {
      state.open = false
      return
    }
    let typed = Typed(letter: letter, touch: touch)
    if state.open { state.runs[state.runs.count - 1].append(typed) } else { state.runs.append([typed]) }
    state.open = true
  }.runs
}

private func typeset(_ text: String, _ spelling: Spelling) -> [Piece] {
  let font = NSFont.systemFont(ofSize: Typeset.pointSize, weight: NSFont.Weight(rawValue: CGFloat(spelling.weight))) as CTFont
  let cap = CTFontGetCapHeight(font)
  let middle = CTFontGetXHeight(font) / 2
  let gap = CGFloat(spelling.tracking) * cap
  let letters = text.map { glyphPaths(String($0), font: font) }
  let width = letters.reduce(0) { $0 + $1.advance } + CGFloat(max(0, letters.count - 1)) * gap
  let lefts = letters.reduce(into: [-width / 2]) { $0.append(($0.last ?? 0) + $1.advance + gap) }
  return zip(zip(text, letters), lefts).map { pair, left in
    let (letter, glyph) = pair
    let path = CGMutablePath()
    glyph.paths.forEach { path.addPath($0) }
    guard !path.isEmpty else { fatalError("the system font draws nothing for the typed letter \(letter)") }
    let fit = CGAffineTransform(scaleX: 1 / cap, y: 1 / cap).translatedBy(x: -glyph.advance / 2, y: -middle)
    return Piece(shape: shape(moved(path.normalized(using: .winding), fit), spelling.solid), centre: Double((left + glyph.advance / 2) / cap))
  }
}

private func arrives(_ route: Spelling.Route, at mouth: Vec, up: Vec, on station: Station) -> Vec {
  switch route {
  case .arc(let apex): return mouth + up * apex
  case .hook(let corner): return station.world(x: corner.x, y: corner.y, out: corner.out)
  }
}

private func spell(_ stage: Stage, _ beat: Spelling, _ word: Spelling.Word, _ run: [Typed], on station: Station, _ ride: Ride, _ timeline: Timeline) -> [Update] {
  let style = stage.world.style(beat.style)
  let normal = station.normal
  let along = simd_normalize(Vec(station.phone.node.simdConvertVector(SIMD3<Float>(1, 0, 0), to: nil)))
  let facing = station.phone.node.simdWorldOrientation
  let lift = beat.lift
  return zip(typeset(word.text, beat), run).enumerated().map { index, pair -> Update in
    let (piece, typed) = pair
    let node = dressed(piece.shape, face: style.face, back: style.face, side: style.side)
    node.isHidden = true
    node.simdOrientation = facing
    stage.world.root.addChildNode(node)
    let key = station.world(x: typed.touch.x, y: typed.touch.y, out: stage.look.cue.lift)
    let pressed = station.film(typed.touch.down)
    let flies = max(station.film(typed.touch.up), pressed + lift.hold)
    let swell = { (time: Double) in mix(lift.small, 1, Ease.back(span(time, from: pressed, for: lift.hold + lift.over), overshoot: lift.overshoot)) }
    switch word.rest {
    case .waits(let line, let from, let stagger, let fall):
      let place = along * (piece.centre * beat.height)
      let slot = station.world(x: line.x, y: line.y, out: line.out) + place
      let goes = timeline.time(from) + Double(index) * stagger
      guard flies + lift.over <= goes else {
        fatalError("the \(typed.letter) of \(word.text) on station \(station.name) reaches its word at \(flies + lift.over) s, after it leaves for the hat at \(goes) s; send the word later")
      }
      guard ride.radius(goes) > 0 else {
        fatalError("the \(typed.letter) of \(word.text) on station \(station.name) leaves for the hat at \(goes) s, before the hat is out; send the word later")
      }
      let leaves: Vec
      switch fall.route {
      case .arc(let apex): leaves = slot + Vec(0, apex, 0)
      case .hook(let corner): leaves = station.world(x: line.x, y: corner.y, out: corner.out) + place
      }
      return { time in
        node.isHidden = time < pressed || time >= goes + fall.over
        if node.isHidden { return }
        if time < goes {
          let risen = Ease.inOut(span(time, from: flies, for: lift.over), power: lift.power)
          node.simdPosition = SIMD3<Float>(curve(key, key + normal * lift.apex, slot + normal * lift.apex, slot, risen))
          node.simdScale = SIMD3<Float>(repeating: Float(beat.height * swell(time)))
        } else {
          let fallen = Ease.into(span(time, from: goes, for: fall.over), power: fall.power)
          let mouth = ride.mouth(time)
          node.simdPosition = SIMD3<Float>(curve(slot, leaves, arrives(fall.route, at: mouth, up: ride.up(time), on: station), mouth, fallen))
          node.simdScale = SIMD3<Float>(repeating: Float(beat.height * (1 - pow(fallen, beat.shrink))))
        }
      }
    case .straight(let fall):
      guard ride.radius(flies) > 0 else {
        fatalError("the \(typed.letter) of \(word.text) on station \(station.name) leaves for the hat at \(flies) s, before the hat is out")
      }
      return { time in
        node.isHidden = time < pressed || time >= flies + fall.over
        if node.isHidden { return }
        let travel = Ease.inOut(span(time, from: flies, for: fall.over), power: fall.power)
        let mouth = ride.mouth(time)
        node.simdPosition = SIMD3<Float>(curve(key, key + normal * lift.apex, arrives(fall.route, at: mouth, up: ride.up(time), on: station), mouth, travel))
        node.simdScale = SIMD3<Float>(repeating: Float(beat.height * swell(time) * (1 - pow(travel, beat.shrink))))
      }
    }
  }
}

func spelling(_ stage: Stage, _ beat: Spelling, _ stations: [String: Station], _ ride: Ride, _ timeline: Timeline) -> [Update] {
  let names = beat.words.map(\.station).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
  for (name, station) in stations.sorted(by: { $0.key < $1.key }) where !names.contains(name) {
    let typed = typedRuns(station, key: beat.key).map { String($0.map(\.letter)) }
    if !typed.isEmpty { fatalError("station \(name) types \(typed) in its played stretch, but the storyboard spells no word there") }
  }
  return names.flatMap { name -> [Update] in
    guard let station = stations[name] else { fatalError("the storyboard spells a word on station \(name), which this film does not have") }
    let words = beat.words.filter { $0.station == name }
    let runs = typedRuns(station, key: beat.key)
    let typed = runs.map { String($0.map(\.letter)) }
    guard typed == words.map(\.text) else {
      fatalError("station \(name) types \(typed) in its played stretch, but the storyboard spells \(words.map(\.text)) there")
    }
    return zip(words, runs).flatMap { word, run in spell(stage, beat, word, run, on: station, ride, timeline) }
  }
}
