import SceneKit

struct Opening: Decodable {
  let mouth: Position
  let radius: Double
  let clear: Instant
}

private func burstGlyphs(_ t: BurstTokens, census: Census, glyphs: GlyphCache) -> [BurstGlyph] {
  let names = t.characters.map(\.hexseq)
  guard t.count.holds(Double(names.count)) else { fatalError("tokens/opening.json names \(names.count) characters; the burst needs \(t.count.low) to \(t.count.high)") }
  guard Set(names).count == names.count else { fatalError("tokens/opening.json names a character twice") }
  if let hero = names.first(where: t.reserved.contains) { fatalError("tokens/opening.json: \(hero) is a later hero; leave it out of the burst") }
  return t.characters.map { character in
    let (symbol, font) = census.outline(code: character.hexseq, for: "tokens/opening.json")
    guard let outline = glyphOutline(glyphs, symbol, face: font) else { fatalError("tokens/opening.json: \(character.hexseq) has no installed outline in \(font)") }
    guard outline.font == font else { fatalError("tokens/opening.json: \(character.hexseq) draws from \(outline.font), but the census measured \(font)") }
    return BurstGlyph(symbol: symbol, font: font, colour: character.colour)
  }
}

private func checkFlights(_ flights: [BurstFlight], _ mouth: BurstMouth, _ stage: Stage, clear: Double, clearance: Double) {
  let ends = FrameView(stage.board.rail, stage.look, at: clear)
  for flight in flights {
    let name = flight.glyph.symbol
    let extent = flight.height * BurstShape.reach
    guard ends.outside(burstCentre(flight, mouth, at: clear), extent: extent) else { fatalError("the opening burst's \(name) is still in frame at \(clear) s; push it out sooner in tokens/opening.json") }
    for time in stage.look.film.instants(from: max(0, flight.launch), through: clear) {
      let centre = burstCentre(flight, mouth, at: time)
      let lens = eye(stage.board.rail, at: time)
      guard simd_distance(centre, lens) - extent >= clearance else { fatalError("the opening burst's \(name) hits the lens at \(time) s") }
      guard centre.y - extent >= 0 else { fatalError("the opening burst's \(name) goes through the floor at \(time) s") }
      let radial = simd_length(SIMD2<Double>(centre.x - mouth.centre.x, centre.y - mouth.centre.y))
      guard centre.z <= mouth.centre.z || radial + extent <= mouth.radius else { fatalError("the opening burst's \(name) pierces the hat's lining at \(time) s") }
    }
  }
}

private func burstNode(_ flight: BurstFlight, _ world: World) -> SCNNode {
  let solid = world.look.solid
  guard let glyph = glyphSolid(world.glyphs, flight.glyph.symbol, face: flight.glyph.font, height: flight.height, depth: solid.depth, chamfer: solid.chamfer, flatness: solid.flatness, style: world.style(flight.glyph.colour)) else {
    fatalError("the opening burst cannot extrude \(flight.glyph.symbol) from \(flight.glyph.font)")
  }
  glyph.castsShadow = false
  let holder = SCNNode()
  holder.addChildNode(glyph)
  holder.isHidden = true
  return holder
}

func opening(_ stage: Stage, _ beat: Opening, _ timeline: Timeline) -> [Update] {
  let tunnel = makeTunnel(stage.world)
  tunnel.simdPosition = SIMD3<Float>(beat.mouth.vec)
  tunnel.simdScale = SIMD3<Float>(repeating: Float(beat.radius))
  stage.world.root.addChildNode(tunnel)
  let tokens: BurstTokens = stage.world.tokens.load("opening")
  let mouth = BurstMouth(centre: beat.mouth.vec, radius: beat.radius)
  let clear = timeline.time(beat.clear)
  let flights = planFlights(burstGlyphs(tokens, census: stage.census, glyphs: stage.world.glyphs), tokens, mouth: mouth, rail: stage.board.rail)
  checkFlights(flights, mouth, stage, clear: clear, clearance: tokens.clearance)
  let nodes = flights.map { burstNode($0, stage.world) }
  nodes.forEach(stage.world.root.addChildNode)
  return [{ time in
    for (flight, node) in zip(flights, nodes) {
      node.isHidden = time < flight.launch || time >= clear
      guard !node.isHidden else { continue }
      node.simdPosition = SIMD3<Float>(burstCentre(flight, mouth, at: time))
      node.simdOrientation = burstTurn(flight, at: time)
    }
  }]
}
