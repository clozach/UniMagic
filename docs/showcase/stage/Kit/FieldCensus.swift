import Foundation

enum Ink: String, Decodable {
  case outline, colour, blank, missing
}

enum Reading {
  case outline(font: String)
  case colour
  case blank
  case missing

  var ink: Ink {
    switch self {
    case .outline: return .outline
    case .colour: return .colour
    case .blank: return .blank
    case .missing: return .missing
    }
  }
}

struct CensusRow: Decodable {
  let hexseq: String
  let symbol: String
  let reading: Reading

  private enum Key: String, CodingKey { case hexseq, symbol, kind, font }

  init(from decoder: Decoder) throws {
    let box = try decoder.container(keyedBy: Key.self)
    hexseq = try box.decode(String.self, forKey: .hexseq)
    symbol = try box.decode(String.self, forKey: .symbol)
    switch try box.decode(Ink.self, forKey: .kind) {
    case .outline: reading = .outline(font: try box.decode(String.self, forKey: .font))
    case .colour: reading = .colour
    case .blank: reading = .blank
    case .missing: reading = .missing
    }
  }
}

private struct CensusFile: Decodable {
  let kinds: [String: Int]
  let rows: [CensusRow]
}

private enum Hex {
  static let padded = "%04X"
}

func hexseq(_ text: String) -> String {
  text.unicodeScalars.map { String(format: Hex.padded, $0.value) }.joined(separator: " ")
}

struct Census {
  let path: String
  let kinds: [String: Int]
  let rows: [CensusRow]
  let byCode: [String: CensusRow]

  private static let file = "census.json"

  init(takes: URL) {
    let url = takes.appendingPathComponent(Census.file)
    let read: CensusFile = decodeFile(url)
    path = url.path
    kinds = read.kinds
    rows = read.rows
    byCode = Dictionary(read.rows.map { ($0.hexseq, $0) }, uniquingKeysWith: { first, _ in first })
  }

  func outline(code: String, for user: String) -> (symbol: String, font: String) {
    guard let row = byCode[code] else { fatalError("\(user): \(code) is not in the census of this Mac's fonts") }
    guard case .outline(let font) = row.reading else { fatalError("\(user): \(row.symbol) (\(code)) is \(row.reading.ink.rawValue) in the census, not an installed outline") }
    return (row.symbol, font)
  }

  func outlineFont(of text: String, for user: String) -> String { outline(code: hexseq(text), for: user).font }
}

enum Drawn: Equatable {
  case outline(font: String)
  case colour
}

struct Lettering {
  let symbol: String
  let hexseq: String
  let drawn: Drawn
  let band: Int
}

struct Roster {
  let cards: [Lettering]
  let solids: [Lettering]
  let last: Lettering
  let total: Int
}

private func codePoints(_ hexseq: String) -> [UInt32] {
  hexseq.split(separator: " ").map { part in
    guard let value = UInt32(part, radix: 16) else { fatalError("census.json has a bad code point \(part) in \(hexseq)") }
    return value
  }
}

private func scalar(_ hex: String) -> UInt32 {
  guard let value = UInt32(hex, radix: 16) else { fatalError("field.json names a bad code point \(hex)") }
  return value
}

private func drawn(_ row: CensusRow) -> Drawn? {
  switch row.reading {
  case .outline(let font): return .outline(font: font)
  case .colour: return .colour
  case .blank, .missing: return nil
  }
}

private func picks(_ pool: FieldTokens.Pool, from letters: [Lettering], sound: (Lettering) -> Bool) -> [Lettering] {
  switch pool {
  case .spread(let from, let to, let wanted):
    let low = scalar(from), high = scalar(to), count = wanted.count
    let inside = letters.filter { letter in
      guard case .outline = letter.drawn else { return false }
      let points = codePoints(letter.hexseq)
      return points.count == 1 && points[0] >= low && points[0] <= high
    }
    guard inside.count >= count else { fatalError("field.json asks for \(count) solids from \(from)–\(to), but this Mac draws only \(inside.count) of them in outline; lower the count") }
    let starts = (0...count).map { Int((Double($0) + 0.5) * Double(inside.count) / Double(count)) }
    return (0..<count).map { step in
      guard let pick = inside[starts[step]..<min(starts[step + 1], inside.count)].first(where: sound) else {
        fatalError("field.json asks for \(count) solids from \(from)–\(to), but SceneKit cannot extrude any of the \(min(starts[step + 1], inside.count) - starts[step]) characters from \(inside[starts[step]].hexseq) on without faults; lower the count or name the solids")
      }
      return pick
    }
  case .named(let codes):
    return codes.map { code in
      guard let letter = letters.first(where: { $0.hexseq == code }) else { fatalError("field.json names the solid \(code), which is not a character this Mac draws") }
      guard case .outline = letter.drawn else { fatalError("field.json names the solid \(code), which this Mac draws in colour; a solid needs an outline") }
      guard sound(letter) else { fatalError("field.json names the solid \(code), which SceneKit cannot extrude without dropping or adding faces, at any bevel; name another") }
      return letter
    }
  }
}

func readRoster(_ census: Census, _ tokens: FieldTokens, sound: (Lettering) -> Bool) -> Roster {
  let counted = census.rows.compactMap { row in drawn(row).map { (row, $0) } }
  let bandKey = { (ink: Drawn) -> String in
    switch ink {
    case .outline(let font): return font
    case .colour: return tokens.atlas.emoji
    }
  }
  let sizes = Dictionary(grouping: counted.map(\.1), by: bandKey).mapValues(\.count)
  let lead = tokens.shine.lead.filter { sizes[$0] != nil }
  let rest = sizes.keys.filter { !lead.contains($0) }.sorted { (sizes[$0]!, $1) > (sizes[$1]!, $0) }
  let band = Dictionary(uniqueKeysWithValues: (lead + rest).enumerated().map { ($1, $0) })
  let letters = counted.map { row, ink in Lettering(symbol: row.symbol, hexseq: row.hexseq, drawn: ink, band: band[bandKey(ink)]!) }
  guard Set(letters.map(\.hexseq)).count == letters.count else { fatalError("a character appears twice in \(census.path)") }
  guard letters.count == (census.kinds[Ink.outline.rawValue] ?? 0) + (census.kinds[Ink.colour.rawValue] ?? 0) else { fatalError("census rows disagree with its kinds in \(census.path)") }
  guard let last = letters.first(where: { $0.hexseq == tokens.last }) else { fatalError("the census cannot draw the last character \(tokens.last)") }
  guard case .outline = last.drawn else { fatalError("the last character \(tokens.last) has no outline on this Mac") }
  let others = letters.filter { $0.hexseq != last.hexseq }
  let solids = tokens.solids.pools.flatMap { picks($0, from: others, sound: sound) }
  guard Set(solids.map(\.hexseq)).count == solids.count else { fatalError("field.json's solid pools overlap") }
  let chosen = Set(solids.map(\.hexseq))
  return Roster(cards: others.filter { !chosen.contains($0.hexseq) }, solids: solids, last: last, total: letters.count)
}
