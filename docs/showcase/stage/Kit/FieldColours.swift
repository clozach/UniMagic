import Foundation
import simd

struct FieldSight {
  let view: (Double) -> FrameView
  let instants: [Double]
}

private struct Standing {
  let index: Int
  let plot: FieldPlot
  let lands: Double
}

private func overlaps(_ standing: [Standing], _ sight: FieldSight) -> [Int: Set<Int>] {
  sight.instants.reduce(into: [Int: Set<Int>]()) { met, time in
    let frame = sight.view(time)
    let seen = standing.filter { $0.lands <= time }.compactMap { solid in frame.patch(solid.plot.place, extent: solid.plot.size / 2).map { (index: solid.index, patch: $0) } }
    for (order, first) in seen.enumerated() {
      for second in seen[(order + 1)...] where first.patch.shares(second.patch) {
        met[first.index, default: []].insert(second.index)
        met[second.index, default: []].insert(first.index)
      }
    }
  }
}

private func toldApart(_ free: [Int], _ met: [Int: Set<Int>], given: [Int: String], palette: [String]) -> [Int: String]? {
  let order = free.sorted { (met[$0]?.count ?? 0, $1) > (met[$1]?.count ?? 0, $0) }
  func fill(_ place: Int, _ taken: [Int: String], _ used: [String: Int]) -> [Int: String]? {
    guard place < order.count else { return taken }
    let solid = order[place]
    let barred = Set((met[solid] ?? []).compactMap { taken[$0] })
    let open = palette.enumerated().filter { !barred.contains($0.element) }.sorted { (used[$0.element] ?? 0, $0.offset) < (used[$1.element] ?? 0, $1.offset) }.map(\.element)
    for colour in open {
      if let told = fill(place + 1, taken.merging([solid: colour]) { $1 }, used.merging([colour: 1], uniquingKeysWith: +)) { return told }
    }
    return nil
  }
  return fill(0, given, [:])
}

func settleHomes(_ plots: [FieldPlot], _ trips: [FieldTrip], sight: FieldSight, _ solids: FieldTokens.Solids) -> [FieldHome] {
  let standing = zip(plots.indices, trips).filter { plots[$0.0].seat != .sea }.map { Standing(index: $0, plot: plots[$0], lands: $1.lands) }
  let crown = Dictionary(uniqueKeysWithValues: standing.filter { $0.plot.seat == .crown }.map { ($0.index, solids.colours[$0.plot.lettering.band % solids.colours.count]) })
  let garden = standing.filter { $0.plot.seat == .garden }.map(\.index)
  guard let colours = toldApart(garden, overlaps(standing, sight), given: crown, palette: solids.garden.palette) else {
    fatalError("tokens/field.json: the \(garden.count) solids on the floor overlap in the frame too often to give every overlapping pair two colours out of \(solids.garden.palette.count); add a colour to solids.garden.palette or spread solids.garden")
  }
  return plots.enumerated().map { index, plot in
    guard plot.seat != .sea else { return FieldHome(plot: plot, body: .card) }
    guard let colour = colours[index] else { fatalError("the field's solid \(plot.lettering.hexseq) was left without a colour") }
    return FieldHome(plot: plot, body: .solid(colour: colour))
  }
}
