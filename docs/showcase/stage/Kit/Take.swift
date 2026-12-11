import Foundation

struct Take: Decodable {
  struct Screen: Decodable {
    let width: Double
    let height: Double
  }

  struct Video: Decodable {
    let file: String
    let fps: Double
    let frames: Int

    var last: Double { Double(frames - 1) / fps }
  }

  struct Point {
    let x: Double
    let y: Double
  }

  enum Gesture {
    case tap(Point)
    case hold(Point)
    case drag(from: Point, to: Point)

    var start: Point {
      switch self {
      case .tap(let point), .hold(let point), .drag(let point, _): return point
      }
    }

    func place(_ travel: Double) -> Point {
      switch self {
      case .tap(let point), .hold(let point): return point
      case .drag(let from, let to): return Point(x: mix(from.x, to.x, travel), y: mix(from.y, to.y, travel))
      }
    }
  }

  struct Touch: Decodable {
    let name: String
    let gesture: Gesture
    let down: Double
    let up: Double
    let answered: Double?

    var x: Double { gesture.start.x }
    var y: Double { gesture.start.y }

    private enum Kind: String, Decodable { case tap, hold, drag }
    private enum Key: String, CodingKey { case name, kind, x, y, x2, y2, down, up, answered }

    init(from decoder: Decoder) throws {
      let box = try decoder.container(keyedBy: Key.self)
      let named = try box.decode(String.self, forKey: .name)
      let landed = try box.decode(Double.self, forKey: .down)
      let lifted = try box.decode(Double.self, forKey: .up)
      guard lifted >= landed else { throw DecodingError.dataCorruptedError(forKey: .up, in: box, debugDescription: "touch \(named) lifts at \(lifted), before it lands at \(landed)") }
      name = named
      down = landed
      up = lifted
      answered = try box.decodeIfPresent(Double.self, forKey: .answered).map { max(landed, $0) }
      let start = Point(x: try box.decode(Double.self, forKey: .x), y: try box.decode(Double.self, forKey: .y))
      switch try box.decode(Kind.self, forKey: .kind) {
      case .tap: gesture = .tap(start)
      case .hold: gesture = .hold(start)
      case .drag:
        guard let x2 = try box.decodeIfPresent(Double.self, forKey: .x2), let y2 = try box.decodeIfPresent(Double.self, forKey: .y2) else {
          throw DecodingError.dataCorruptedError(forKey: .x2, in: box, debugDescription: "drag \(named) has no end point (x2, y2)")
        }
        gesture = .drag(from: start, to: Point(x: x2, y: y2))
      }
    }
  }

  struct Mark: Decodable {
    let name: String
    let at: Double
  }

  struct Tile: Decodable {
    let id: String
    let text: String
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    private enum Key: String, CodingKey { case id, x, y, width, height }
    private static let prefix = "glyph-"

    init(from decoder: Decoder) throws {
      let box = try decoder.container(keyedBy: Key.self)
      let named = try box.decode(String.self, forKey: .id)
      guard named.hasPrefix(Tile.prefix) else { throw DecodingError.dataCorruptedError(forKey: .id, in: box, debugDescription: "a tile id starts with \(Tile.prefix), not \(named)") }
      let scalars = try named.dropFirst(Tile.prefix.count).split(separator: " ").map { part -> Unicode.Scalar in
        guard let value = UInt32(part, radix: 16), let scalar = Unicode.Scalar(value) else {
          throw DecodingError.dataCorruptedError(forKey: .id, in: box, debugDescription: "the tile id \(named) has a part that is not a character: \(part)")
        }
        return scalar
      }
      guard !scalars.isEmpty else { throw DecodingError.dataCorruptedError(forKey: .id, in: box, debugDescription: "the tile id \(named) names no character") }
      id = named
      text = String(String.UnicodeScalarView(scalars))
      x = try box.decode(Double.self, forKey: .x)
      y = try box.decode(Double.self, forKey: .y)
      width = try box.decode(Double.self, forKey: .width)
      height = try box.decode(Double.self, forKey: .height)
    }
  }

  struct TileSet: Decodable {
    let mark: String
    let glyphs: [Tile]
  }

  struct Frame: Decodable {
    let name: String
    let x: Double
    let y: Double
    let width: Double
    let height: Double
  }

  struct Check: Decodable {
    let what: String
    let passed: Bool
  }

  let id: String
  let screen: Screen
  let video: Video
  let touches: [Touch]
  let marks: [Mark]
  let tiles: [TileSet]
  let frames: [Frame]
  let checks: [Check]

  func confirmed(_ words: String) -> Bool { checks.contains { $0.passed && $0.what.contains(words) } }

  func frame(_ name: String) -> Frame {
    guard let found = frames.first(where: { $0.name == name }) else { fatalError("take \(id) measured no frame named \(name)") }
    return found
  }

  func tiles(at mark: String) -> [Tile] {
    guard let found = tiles.first(where: { $0.mark == mark }) else { fatalError("take \(id) read no tiles at \(mark)") }
    return found.glyphs
  }
}
