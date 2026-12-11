import Foundation

struct MacTake: Decodable {
  struct Grid: Decodable {
    let columns: AtLeastOne
    let rows: AtLeastOne
    let x: Double
    let y: Double
    let pitch: Double
    let tile: Double
    let pixelsPerPoint: Double
  }

  struct Still: Decodable {
    let name: String
    let file: String
  }

  struct Tile: Decodable {
    let index: Int
    let code: String
    let name: String
    let text: String

    private enum Key: String, CodingKey { case index, code, name }

    init(from decoder: Decoder) throws {
      let box = try decoder.container(keyedBy: Key.self)
      let place = try box.decode(Int.self, forKey: .index)
      let written = try box.decode(String.self, forKey: .code)
      let scalars = try written.split(separator: " ").map { part -> Unicode.Scalar in
        guard part.hasPrefix(MacTake.codePrefix), let value = UInt32(part.dropFirst(MacTake.codePrefix.count), radix: 16), let scalar = Unicode.Scalar(value) else {
          throw DecodingError.dataCorruptedError(forKey: .code, in: box, debugDescription: "tile \(place) has the code \(written); each part must be \(MacTake.codePrefix) and a character's number in hex")
        }
        return scalar
      }
      guard !scalars.isEmpty else { throw DecodingError.dataCorruptedError(forKey: .code, in: box, debugDescription: "tile \(place) has no code") }
      index = place
      code = written
      name = try box.decode(String.self, forKey: .name)
      text = String(String.UnicodeScalarView(scalars))
    }
  }

  enum Order: String, Decodable {
    case right
  }

  struct Tiles: Decodable {
    let still: String
    let by: Order
    let tiles: [Tile]
  }

  static let codePrefix = "U+"

  let grid: Grid
  let stills: [Still]
  let tiles: Tiles

  func centre(_ index: Int) -> (x: Double, y: Double) {
    let column = Double(index % grid.columns.count), row = Double(index / grid.columns.count)
    return ((grid.x + column * grid.pitch + grid.tile / 2) * grid.pixelsPerPoint, (grid.y + row * grid.pitch + grid.tile / 2) * grid.pixelsPerPoint)
  }

  func tile(_ index: Int) -> Tile {
    guard let found = tiles.tiles.first(where: { $0.index == index }) else { fatalError("the Mac take has no tile \(index); it has \(tiles.tiles.map(\.index))") }
    return found
  }
}


func loadMacTake(_ folder: URL) -> MacTake {
  let take: MacTake = decodeFile(folder.appendingPathComponent("take.json"))
  let names = Set(take.stills.map(\.name))
  guard names.count == take.stills.count else { fatalError("\(folder.path)/take.json names a still twice") }
  guard names.contains(take.tiles.still) else { fatalError("\(folder.path)/take.json reads its tiles from \(take.tiles.still), which is not one of its stills \(names.sorted())") }
  let indices = take.tiles.tiles.map(\.index)
  guard Set(indices).count == indices.count else { fatalError("\(folder.path)/take.json lists a tile twice") }
  let cells = take.grid.columns.count * take.grid.rows.count
  if let outside = indices.first(where: { !(0..<cells).contains($0) }) { fatalError("\(folder.path)/take.json has tile \(outside) outside its \(take.grid.columns.count)×\(take.grid.rows.count) grid") }
  return take
}
