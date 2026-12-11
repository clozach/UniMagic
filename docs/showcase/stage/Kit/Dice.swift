import Foundation

private enum SplitMix {
  static let step: UInt64 = 0x9E3779B97F4A7C15
  static let seedOffset: UInt64 = 0x2545F4914F6CDD1D
  static let firstMix: UInt64 = 0xBF58476D1CE4E5B9
  static let secondMix: UInt64 = 0x94D049BB133111EB
  static let firstShift: UInt64 = 30
  static let secondShift: UInt64 = 27
  static let lastShift: UInt64 = 31
  static let droppedBits: UInt64 = 11
  static let keptBits: UInt64 = 53
}

struct Dice {
  private var state: UInt64

  init(_ seed: UInt64) { state = seed &* SplitMix.step &+ SplitMix.seedOffset }

  mutating func unit() -> Double {
    state = state &+ SplitMix.step
    var z = state
    z = (z ^ (z >> SplitMix.firstShift)) &* SplitMix.firstMix
    z = (z ^ (z >> SplitMix.secondShift)) &* SplitMix.secondMix
    z ^= z >> SplitMix.lastShift
    return Double(z >> SplitMix.droppedBits) / Double(UInt64(1) << SplitMix.keptBits)
  }

  mutating func between(_ low: Double, _ high: Double) -> Double { low + (high - low) * unit() }

  mutating func index(_ count: Int) -> Int { min(count - 1, Int(unit() * Double(count))) }
}
