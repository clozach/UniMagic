import Foundation
import simd

struct Geyser {
  let start: Double
  let over: Double
  let power: Double
  let count: Int

  var end: Double { start + over }

  func launch(_ rank: Int) -> Double {
    let share = (Double(rank) + 0.5) / Double(count)
    let lowHalf = share < 0.5
    let reach = lowHalf ? pow(2 * share, 1 / power) / 2 : 1 - pow(2 - 2 * share, 1 / power) / 2
    return start + over * reach
  }

  func launched(by time: Double) -> Int {
    guard time >= start else { return 0 }
    return min(count, max(0, Int((Double(count) * Ease.inOut((time - start) / over, power: power) + 0.5).rounded(.down))))
  }
}

struct FieldTrip {
  let from: Vec
  let rise: Vec
  let fall: Vec
  let home: Vec
  let launch: Double
  let flight: Double

  var lands: Double { launch + flight }
}

enum FieldLeg {
  case waiting
  case flying(Double)
  case settled
}

struct FieldFlown {
  let centre: Vec
  let scale: Double
  let heat: Double
}

private enum Across {
  static let up = Vec(0, 1, 0)
}

private func flat(_ v: Vec) -> Vec {
  let level = Vec(v.x, 0, v.z)
  let length = simd_length(level)
  return length > 0 ? level / length : Vec(0, 0, 1)
}

private enum Spread {
  static let middleOfItsShare = 0.5
}

private func spreadRanks(_ members: [Int], from: Double, to: Double, of count: Int, into rank: inout [Int?], taken: inout Set<Int>) {
  for (place, index) in members.enumerated() {
    var slot = min(count - 1, Int(mix(from, to, (Double(place) + Spread.middleOfItsShare) / Double(members.count)) * Double(count)))
    while taken.contains(slot) { slot = (slot + 1) % count }
    taken.insert(slot)
    rank[index] = slot
  }
}

func launchRanks(_ plots: [FieldPlot], around origin: Vec, _ solids: FieldTokens.Solids) -> [Int] {
  guard solids.garden.launched > 0, solids.crown.launched >= solids.garden.launched, solids.crown.launched <= 1 else {
    fatalError("field.json: the garden has launched by a share of the pour between 0 and the crown's, and the crown's by at most 1")
  }
  var rank = [Int?](repeating: nil, count: plots.count)
  var taken = Set<Int>()
  let nearestFirst = plots.indices.filter { plots[$0].seat == .garden }.sorted { plots[$0].place.z > plots[$1].place.z }
  spreadRanks(nearestFirst, from: 0, to: solids.garden.launched, of: plots.count, into: &rank, taken: &taken)
  spreadRanks(plots.indices.filter { plots[$0].seat == .crown }, from: solids.garden.launched, to: solids.crown.launched, of: plots.count, into: &rank, taken: &taken)
  let sea = plots.indices.filter { plots[$0].seat == .sea }.sorted {
    simd_length(SIMD2(plots[$0].place.x - origin.x, plots[$0].place.z - origin.z)) < simd_length(SIMD2(plots[$1].place.x - origin.x, plots[$1].place.z - origin.z))
  }
  let free = (0..<plots.count).filter { !taken.contains($0) }
  guard free.count == sea.count else { fatalError("the field's launch order lost a place: \(free.count) free for \(sea.count) cards") }
  for (index, slot) in zip(sea, free) { rank[index] = slot }
  return rank.map { slot in
    guard let slot else { fatalError("a field home was left without a place in the launch order") }
    return slot
  }
}

private func lob(_ seat: FieldSeat, _ tokens: FieldTokens) -> FieldTokens.Lob {
  switch seat {
  case .sea: return tokens.flight.cards
  case .garden: return tokens.solids.garden.lob
  case .crown: return tokens.solids.crown.lob
  }
}

func planTrips(_ plots: [FieldPlot], stream: Geyser, mouth: (Double) -> Vec, up: (Double) -> Vec, _ tokens: FieldTokens) -> [FieldTrip] {
  let rank = launchRanks(plots, around: mouth(stream.start), tokens.solids)
  var dice = Dice(tokens.flight.seed)
  return plots.indices.map { index in
    let flight = lob(plots[index].seat, tokens)
    let home = plots[index].place
    let launch = stream.launch(rank[index])
    let from = mouth(launch)
    let distance = simd_length(home - from)
    let lift = flight.lift + flight.liftPerMetre * distance
    let toward = flat(home - from) + Vec(dice.between(-1, 1), 0, dice.between(-1, 1)) * flight.spread
    let column = simd_normalize(mix(up(launch), Across.up, flight.upright))
    let rise = from + column * lift + toward * (flight.spread * distance)
    let fall = home + Across.up * flight.settle
    let time = mix(flight.shortest, flight.longest, clamp01(distance / flight.reach)) * dice.between(1 - flight.jitter, 1 + flight.jitter)
    return FieldTrip(from: from, rise: rise, fall: fall, home: home, launch: launch, flight: time)
  }
}

func leg(_ trip: FieldTrip, at time: Double) -> FieldLeg {
  if time < trip.launch { return .waiting }
  let progress = (time - trip.launch) / trip.flight
  return progress >= 1 ? .settled : .flying(progress)
}

func flown(_ trip: FieldTrip, phase: Double, at time: Double, camera: Vec, _ tokens: FieldTokens, _ waves: Drift) -> FieldFlown? {
  let sway = drift(time / tokens.sway.seconds, seed: phase, waves) * tokens.sway.amplitude
  let centre: Vec, scale: Double, heat: Double
  switch leg(trip, at: time) {
  case .waiting: return nil
  case .settled:
    centre = trip.home + sway
    scale = 1
    heat = 0
  case .flying(let progress):
    let travel = Ease.out(progress, power: tokens.flight.power)
    centre = curve(trip.from, trip.rise, trip.fall, trip.home, travel) + sway * progress
    scale = mix(tokens.flight.small, 1, travel)
    heat = 1 - Ease.into(progress, power: tokens.shine.cooling)
  }
  let lens = clamp01((simd_length(centre - camera) - tokens.lens.near) / (tokens.lens.far - tokens.lens.near))
  return FieldFlown(centre: centre, scale: scale * lens, heat: heat)
}

func checkClearance(_ trips: [FieldTrip], _ plots: [FieldPlot], camera: (Double) -> Vec, _ tokens: FieldTokens) {
  let flight = tokens.flight
  for (trip, plot) in zip(trips, plots) {
    for step in 1...flight.checks.count {
      let progress = Double(step) / Double(flight.checks.count)
      let time = trip.launch + progress * trip.flight
      let point = curve(trip.from, trip.rise, trip.fall, trip.home, Ease.out(progress, power: flight.power))
      let gap = simd_length(point - camera(time)) - plot.size / 2
      if gap < flight.clearance {
        fatalError("\(plot.lettering.symbol) flies \(String(format: "%.2f", gap)) m from the lens at \(String(format: "%.2f", time)) s on its way to \(plot.place); widen field.json ground.lane near z \(String(format: "%.1f", plot.place.z)) or raise flight.lift")
      }
    }
  }
}
