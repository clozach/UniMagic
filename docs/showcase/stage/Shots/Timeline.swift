import Foundation

enum Place: Decodable {
  case point(Vec)
  case anchor(String, out: Double)

  private struct Anchored: Decodable {
    let anchor: String
    let out: Double
  }

  init(from decoder: Decoder) throws {
    let box = try decoder.singleValueContainer()
    if let values = try? box.decode([Double].self) {
      guard let point = threeVec(values) else { throw DecodingError.dataCorruptedError(in: box, debugDescription: "a place needs x, y and z") }
      self = .point(point)
    } else {
      let anchored = try box.decode(Anchored.self)
      self = .anchor(anchored.anchor, out: anchored.out)
    }
  }
}

struct Instant: Decodable {
  let when: String
  let delay: Double?
}

struct Anchor {
  let point: Vec
  let normal: Vec
}

struct Timeline {
  let moments: [String: Double]
  let anchors: [String: Anchor]

  func time(_ moment: String, delay: Double? = nil) -> Double {
    guard let seconds = moments[moment] else { fatalError("the storyboard names a moment no take has: \(moment). Known: \(moments.keys.sorted())") }
    return seconds + (delay ?? 0)
  }

  func time(_ instant: Instant) -> Double { time(instant.when, delay: instant.delay) }

  func point(_ place: Place) -> Vec {
    switch place {
    case .point(let point): return point
    case .anchor(let name, let out):
      guard let anchor = anchors[name] else { fatalError("the storyboard names a place no take has: \(name). Known: \(anchors.keys.sorted())") }
      return anchor.point + anchor.normal * out
    }
  }
}
