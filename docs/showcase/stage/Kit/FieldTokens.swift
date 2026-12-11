import Foundation

struct FieldTokens: Decodable {
  struct Edge: Decodable {
    let z: Double
    let half: Double
  }

  struct Ground: Decodable {
    let front: Double
    let back: Double
    let lane: [Edge]
    let apron: [Edge]
    let outer: [Edge]
    let lift: Double
    let side: Double
    let behind: Double
    let tier: Double
    let layer: Double
    let layerGrowth: Double
  }

  struct Cards: Decodable {
    let sizeLow: Double
    let sizeHigh: Double
    let sizeReach: Double
    let jitter: Double
    let emojiScale: Double
    let emojiReach: Double
    let emojiBehind: Double
    let away: [String]
  }

  enum Pool: Decodable {
    case spread(from: String, to: String, count: AtLeastOne)
    case named([String])

    private enum Key: String, CodingKey { case from, to, count, each }

    init(from decoder: Decoder) throws {
      let box = try decoder.container(keyedBy: Key.self)
      guard box.contains(.each) else {
        self = .spread(from: try box.decode(String.self, forKey: .from), to: try box.decode(String.self, forKey: .to), count: try box.decode(AtLeastOne.self, forKey: .count))
        return
      }
      guard !box.contains(.from), !box.contains(.to), !box.contains(.count) else {
        throw DecodingError.dataCorruptedError(forKey: .each, in: box, debugDescription: "a pool has either each, or from, to and count")
      }
      let codes = try box.decode([String].self, forKey: .each)
      guard !codes.isEmpty else { throw DecodingError.dataCorruptedError(forKey: .each, in: box, debugDescription: "a pool's each needs at least one character") }
      self = .named(codes)
    }
  }

  struct Lob: Decodable {
    let shortest: Double
    let longest: Double
    let reach: Double
    let jitter: Double
    let lift: Double
    let liftPerMetre: Double
    let upright: Double
    let spread: Double
    let settle: Double
  }

  struct Seat: Decodable {
    let x: Double
    let up: Double
    let size: Double
  }

  struct Crown: Decodable {
    let forward: Double
    let seats: [Seat]
    let jitter: Double
    let sizeJitter: Double
    let launched: Double
    let lob: Lob
  }

  struct Garden: Decodable {
    let front: Double
    let back: Double
    let outer: [Edge]
    let spacing: Double
    let depth: Double
    let jitter: Double
    let palette: [String]
    let sizeLow: Double
    let sizeHigh: Double
    let lift: Double
    let rise: Double
    let tier: Double
    let launched: Double
    let lob: Lob
  }

  struct Solids: Decodable {
    let pools: [Pool]
    let colours: [String]
    let sway: Double
    let crown: Crown
    let garden: Garden
  }

  struct Flight: Decodable {
    let cards: Lob
    let small: Double
    let power: Double
    let clearance: Double
    let checks: AtLeastOne
    let seed: UInt64
  }

  struct Sway: Decodable {
    let amplitude: Double
    let seconds: Double
  }

  struct Shine: Decodable {
    let bands: [String]
    let lead: [String]
    let bright: Double
    let emojiBright: Double
    let hot: String
    let hotShare: Double
    let heat: Double
    let cooling: Double
  }

  struct Lens: Decodable {
    let near: Double
    let far: Double
  }

  struct Sweep: Decodable {
    let colour: String
    let width: Double
    let gain: Double
    let tint: Double
    let reach: Double
  }

  struct Atlas: Decodable {
    let emoji: String
    let cascade: String
    let page: AtLeastOne
    let sharpCell: AtLeastOne
    let softCell: AtLeastOne
    let sharpReach: Double
    let fill: Double
    let fit: Double
    let grow: Double
    let cutoff: Double
  }

  let seed: UInt64
  let renderingOrder: Int
  let last: String
  let ground: Ground
  let cards: Cards
  let solids: Solids
  let flight: Flight
  let sway: Sway
  let shine: Shine
  let lens: Lens
  let sweep: Sweep
  let atlas: Atlas
}

func checkedField(_ t: FieldTokens) -> FieldTokens {
  func fail(_ message: String) -> Never { fatalError("tokens/field.json: \(message)") }
  if t.cards.sizeLow > t.cards.sizeHigh { fail("cards.sizeLow must not be above cards.sizeHigh") }
  for code in t.cards.away where UInt32(code, radix: 16).flatMap(Unicode.Scalar.init).map({ hexseq(String(Character($0))) }) != code {
    fail("cards.away names \(code); write one code point in upper-case hex, at least four digits")
  }
  if t.solids.garden.sizeLow > t.solids.garden.sizeHigh { fail("solids.garden.sizeLow must not be above solids.garden.sizeHigh") }
  if t.solids.colours.isEmpty { fail("solids.colours needs at least one colour for the solids above the hat") }
  if t.solids.garden.palette.isEmpty || Set(t.solids.garden.palette).count != t.solids.garden.palette.count {
    fail("solids.garden.palette needs at least one colour and no colour twice: the solids on the floor that overlap in the frame take different colours from it")
  }
  for (name, lob) in [("solids.crown.lob", t.solids.crown.lob), ("solids.garden.lob", t.solids.garden.lob), ("flight.cards", t.flight.cards)] where lob.shortest > lob.longest {
    fail("\(name).shortest must not be above \(name).longest")
  }
  return t
}
