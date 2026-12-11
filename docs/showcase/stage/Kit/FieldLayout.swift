import Foundation
import simd

enum FieldSeat {
  case sea
  case garden
  case crown
}

enum FieldBody {
  case card
  case solid(colour: String)
}

struct FieldPlot {
  let lettering: Lettering
  let place: Vec
  let size: Double
  let seat: FieldSeat
  let phase: Double
  let aside: Double
}

@dynamicMemberLookup
struct FieldHome {
  let plot: FieldPlot
  let body: FieldBody

  subscript<T>(dynamicMember path: KeyPath<FieldPlot, T>) -> T { plot[keyPath: path] }
}

private enum Sampling {
  static let triesPerHome = 40
}

private enum Side {
  static let both = [-1.0, 1.0]
}

func edge(_ edges: [FieldTokens.Edge], at z: Double) -> Double {
  let sorted = edges.sorted { $0.z < $1.z }
  guard let first = sorted.first, let last = sorted.last else { fatalError("field.json has an empty edge list") }
  if z <= first.z { return first.half }
  if z >= last.z { return last.half }
  for (a, b) in zip(sorted, sorted.dropFirst()) where z <= b.z {
    return mix(a.half, b.half, (z - a.z) / (b.z - a.z))
  }
  return last.half
}

private func rest(_ x: Double, _ z: Double, _ ground: FieldTokens.Ground) -> (height: Double, aside: Double) {
  let aside = max(0, abs(x) - edge(ground.lane, at: z))
  return (ground.lift + ground.side * aside + ground.tier * max(0, ground.behind - z), aside)
}

private func shuffled<T>(_ items: [T], _ dice: inout Dice) -> [T] {
  var list = items
  for index in stride(from: list.count - 1, to: 0, by: -1) { list.swapAt(index, dice.index(index + 1)) }
  return list
}

private func crownPlots(_ letters: [Lettering], _ tokens: FieldTokens, mouthHeight: Double, _ dice: inout Dice) -> [FieldPlot] {
  let crown = tokens.solids.crown
  let seats = crown.seats.flatMap { seat in
    Side.both.map { side -> (place: Vec, size: Double) in
      let nudge = Vec(dice.between(-crown.jitter, crown.jitter), dice.between(-crown.jitter, crown.jitter), 0)
      return (Vec(side * seat.x, mouthHeight + seat.up, crown.forward) + nudge, seat.size * dice.between(1 - crown.sizeJitter, 1 + crown.sizeJitter))
    }
  }
  guard seats.count == letters.count else { fatalError("field.json's crown has \(seats.count) seats for \(letters.count) solids") }
  return zip(letters, shuffled(seats, &dice)).map { letter, seat in
    FieldPlot(lettering: letter, place: seat.place, size: seat.size, seat: .crown, phase: dice.between(0, 2 * .pi), aside: abs(seat.place.x))
  }
}

private struct GardenSpot {
  let x: Double
  let z: Double
}

private func gardenPlots(_ letters: [Lettering], _ tokens: FieldTokens, _ dice: inout Dice) -> [FieldPlot] {
  let garden = tokens.solids.garden
  let grid = stride(from: garden.front, through: garden.back, by: -garden.depth).flatMap { z -> [GardenSpot] in
    let first = edge(tokens.ground.lane, at: z) + garden.spacing / 2
    return stride(from: first, through: edge(garden.outer, at: z), by: garden.spacing).flatMap { across in
      Side.both.map { side in GardenSpot(x: side * across, z: z) }
    }
  }
  guard grid.count >= letters.count else { fatalError("field.json's garden holds \(grid.count) places for \(letters.count) solids; widen solids.garden.outer or lower the pools") }
  return zip(letters, shuffled(grid, &dice)).map { letter, spot in
    let wobble = garden.jitter * garden.spacing / 2
    let x = spot.x + dice.between(-wobble, wobble)
    let z = spot.z + dice.between(-wobble, wobble)
    let size = dice.between(garden.sizeLow, garden.sizeHigh)
    let aside = max(0, abs(x) - edge(tokens.ground.lane, at: z))
    let floor = garden.lift + garden.rise * aside + garden.tier * (garden.front - spot.z)
    return FieldPlot(lettering: letter, place: Vec(x, floor + size / 2, z), size: size, seat: .garden, phase: dice.between(0, 2 * .pi), aside: aside)
  }
}

private func cardSpots(_ count: Int, _ tokens: FieldTokens, _ dice: inout Dice) -> [SIMD2<Double>] {
  let ground = tokens.ground
  guard let apronBack = ground.apron.map(\.z).min() else { fatalError("field.json's ground.apron is empty") }
  let widest = ground.outer.map(\.half).max() ?? 0
  var spots: [SIMD2<Double>] = []
  spots.reserveCapacity(count)
  for _ in 0..<(count * Sampling.triesPerHome) where spots.count < count {
    let z = dice.between(ground.back, ground.front)
    let x = dice.between(-widest, widest)
    let inner = z >= apronBack ? edge(ground.apron, at: z) : edge(ground.lane, at: z)
    if abs(x) >= inner && abs(x) <= edge(ground.outer, at: z) { spots.append(SIMD2(x, z)) }
  }
  guard spots.count == count else { fatalError("field.json's ground is too small for \(count) homes; widen ground.outer") }
  return spots
}

private func cardPlots(_ letters: [Lettering], _ tokens: FieldTokens, _ dice: inout Dice) -> [FieldPlot] {
  let cards = tokens.cards
  let spots = cardSpots(letters.count, tokens, &dice).map { spot -> (SIMD2<Double>, Double) in (spot, rest(spot.x, spot.y, tokens.ground).aside) }
  let back = { (spot: (SIMD2<Double>, Double)) in spot.1 >= cards.emojiReach || spot.0.y <= cards.emojiBehind }
  let away = Set(cards.away)
  if let stray = away.subtracting(letters.map(\.hexseq)).min() { fatalError("tokens/field.json: cards.away names \(stray), which is not one of the counted characters drawn as a card") }
  let held = letters.filter { $0.drawn == .colour || away.contains($0.hexseq) }
  let free = letters.filter { $0.drawn != .colour && !away.contains($0.hexseq) }
  let far = shuffled(spots.filter(back), &dice)
  guard far.count >= held.count else { fatalError("field.json leaves \(far.count) back homes for \(held.count) colour emoji and characters in cards.away; lower cards.emojiReach") }
  let near = spots.filter { !back($0) } + far.dropFirst(held.count)
  let pairs = zip(held, far.prefix(held.count)).map { ($0, $1) } + zip(shuffled(free, &dice), shuffled(near, &dice)).map { ($0, $1) }
  return pairs.map { letter, spot in
    let (place, aside) = spot
    let ground = tokens.ground
    let size = mix(cards.sizeLow, cards.sizeHigh, clamp01(aside / cards.sizeReach)) * dice.between(1 - cards.jitter, 1) * (letter.drawn == .colour ? cards.emojiScale : 1)
    let floor = rest(place.x, place.y, ground).height
    let y = floor + size / 2 + dice.unit() * (ground.layer + ground.layerGrowth * aside)
    return FieldPlot(lettering: letter, place: Vec(place.x, y, place.y), size: size, seat: .sea, phase: dice.between(0, 2 * .pi), aside: aside)
  }
}

func layPlots(_ roster: Roster, _ tokens: FieldTokens, mouth: Vec) -> [FieldPlot] {
  var dice = Dice(tokens.seed)
  let seats = tokens.solids.crown.seats.count * Side.both.count
  guard roster.solids.count >= seats else { fatalError("field.json's crown has \(seats) seats, but its pools name only \(roster.solids.count) solids") }
  let solids = shuffled(roster.solids, &dice)
  let crown = crownPlots(Array(solids.prefix(seats)), tokens, mouthHeight: mouth.y, &dice)
  let garden = gardenPlots(Array(solids.dropFirst(seats)), tokens, &dice)
  let cards = cardPlots(roster.cards, tokens, &dice)
  guard crown.count + garden.count + cards.count + 1 == roster.total else { fatalError("the field lost characters: \(crown.count + garden.count + cards.count + 1) of \(roster.total)") }
  let around = Vec(mouth.x, 0, mouth.z)
  return (cards + garden + crown).map { plot in
    FieldPlot(lettering: plot.lettering, place: plot.place + around, size: plot.size, seat: plot.seat, phase: plot.phase, aside: plot.aside)
  }
}
