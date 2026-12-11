import Foundation

struct Level: Decodable {
  let at: Double
  let value: Double
}

func level(_ keys: [Level], at time: Double, power: Double) -> Double {
  guard let first = keys.first else { fatalError("a level curve needs at least one key") }
  if time <= first.at { return first.value }
  for (a, b) in zip(keys, keys.dropFirst()) where time <= b.at {
    return mix(a.value, b.value, Ease.inOut((time - a.at) / (b.at - a.at), power: power))
  }
  return keys[keys.count - 1].value
}
