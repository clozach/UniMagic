import Foundation
import simd

struct AtLeastOne: Decodable {
  let count: Int

  init(from decoder: Decoder) throws {
    let box = try decoder.singleValueContainer()
    count = try box.decode(Int.self)
    guard count >= 1 else { throw DecodingError.dataCorruptedError(in: box, debugDescription: "needs a whole number of at least 1, not \(count)") }
  }
}

struct ZeroOrMore: Decodable {
  let count: Int

  init(from decoder: Decoder) throws {
    let box = try decoder.singleValueContainer()
    count = try box.decode(Int.self)
    guard count >= 0 else { throw DecodingError.dataCorruptedError(in: box, debugDescription: "needs a whole number of at least 0, not \(count)") }
  }
}

struct Drift: Decodable {
  struct Wave: Decodable { let rate: Double; let offset: Double; let share: Double }
  let axes: [[Wave]]

  private enum Key: String, CodingKey { case axes }

  init(from decoder: Decoder) throws {
    let box = try decoder.container(keyedBy: Key.self)
    axes = try box.decode([[Wave]].self, forKey: .axes)
    guard axes.count == Vec.scalarCount else { throw DecodingError.dataCorruptedError(forKey: .axes, in: box, debugDescription: "drift needs one wave list for each of x, y and z") }
  }
}

func drift(_ time: Double, seed: Double, _ waves: Drift) -> Vec {
  let sway = waves.axes.map { waves in waves.reduce(0) { $0 + sin(time * $1.rate + seed * $1.offset) * $1.share } }
  return Vec(sway[0], sway[1], sway[2])
}

func threeVec(_ values: [Double]) -> Vec? {
  values.count == Vec.scalarCount ? Vec(values[0], values[1], values[2]) : nil
}

struct Position: Decodable {
  let vec: Vec

  init(from decoder: Decoder) throws {
    let box = try decoder.singleValueContainer()
    guard let point = threeVec(try box.decode([Double].self)) else { throw DecodingError.dataCorruptedError(in: box, debugDescription: "a position needs x, y and z") }
    vec = point
  }
}
