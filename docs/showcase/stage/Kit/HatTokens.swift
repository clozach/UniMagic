import Foundation

struct HatTokens: Decodable {
  struct Wave: Decodable { let lobes: Double; let share: Double; let phase: Double }

  struct Bead: Decodable { let rise, crest, reach, tuck, under: Double }

  struct Shape: Decodable {
    let brim, thickness, hem, brimLift, liftPower, brimWave, brimWobble, drop: Double
    let length, bend, bendFrom, bendTo, curl, curlPower, taperReach, taperPower, bulge, tip: Double
    let crease, creases, creaseTwist, creaseFrom: Double
    let waves: [Wave]
    let wobbleLobes, wobblePhase: Double
    let samples: [Double]
    let bead: Bead
  }

  struct Mesh: Decodable {
    let coneColumns, coneRows, brimColumns, brimRows, liningColumns, liningRows, ropeColumns, ropeRows, spineSteps: AtLeastOne
    let smoothing: Int
  }

  struct Bands: Decodable {
    let upper, lower: Double
    var all: [Double] { [upper, lower] }
  }

  struct Ropes: Decodable {
    let at: Bands
    let pipe, strands, twists, bulge, sink: Double
    let colour: String
    let roughness, glow: Double
  }

  struct Range: Decodable { let low, high: Double }

  struct Hatching: Decodable {
    let count: Int
    let alpha, angle, spread, lightShare, coneShare, brimShare: Double
    let length, width: Range
  }

  struct Mottle: Decodable {
    let count: Int
    let size, alpha, lightShare: Double
    let spread, stretch: Range
  }

  struct Felt: Decodable {
    let cone, deep, brimTop, brimEdge, brimUnder: String
    let roughness, threadRoughness, shineRoughness, threadGlow, bump, flat, raised: Double
    let hatching: Hatching
    let mottle: Mottle
  }

  struct Bite: Decodable { let shift, drop, size: Double }

  struct Swirl: Decodable { let rise, turns, curl, tighten: Double }

  struct Motif: Decodable {
    let points, eightPoints: Int
    let pinch, eightPinch, eightShort, slender, even, moonTurn: Double
    let bite: Bite
    let swirl: Swirl
  }

  enum BandMark: String, Decodable { case star, moon, dot }

  enum BrimMark: String, Decodable { case star, swirl }

  struct Art: Decodable {
    let pixels: Int
    let anisotropy: Double
    let thread, shine, band: String
    let stars, moons: Int
    let starLow, starHigh, moonSize: Double
    let bandMarks: Int
    let bandRhythm: [BandMark]
    let bandStar, stitchDash, stitchWidth, stitchGap: Double
    let brimMarks: Int
    let brimRhythm: [BrimMark]
    let brimStar, swirl, swirlWidth: Double
    let seams: Int
    let seamSlant: Double
    let bandDot, bandMoon, below, seamStart, seamEnd, starsTo, shineShare, eightShare, lean, moonLean: Double
    let stitchInner, stitchOuter, stitchUnder: Double
    let edgeFrom: Double
  }

  struct Night: Decodable { let rim: String; let rimPower, rimLevel, emissive: Double }

  struct Haze: Decodable { let depth, radius, level: Double }

  struct Mouth: Decodable {
    let glow: String
    let haze: [Haze]
    let hazePixels: Int
    let hazeSoftness, saturation, fadeNear, fadeFar, warmth, warmthBoost, warmthReach, light, lightAngle: Double
    let lining, liningDark: String
    let liningStars: [String]
    let liningStarCount: Int
    let liningStar, starFade, liningStarLow, liningStarHigh, liningLean: Double
    let liningPixels: Int
    let liningFade: Double
  }

  struct Sparkle: Decodable { let colour: String; let angle: Double }

  struct Twinkle: Decodable {
    let stars: [Sparkle]
    let across, size, depth, chamfer, period, flash, rest, peak, dim, bright, spin, lift: Double
  }

  struct Tunnel: Decodable {
    let length: Double
    let columns, rows: AtLeastOne
    let pixels, stars: Int
    let warm: String
    let warmReach, warmth, fadeFrom, rimPipe, rimBulge, rimStrandShade: Double
    let rimPixels: Int
    let rimLight, rimDark: String
    let rimFacing: Double
  }

  struct Seeds: Decodable {
    let coneFibres, brimFibres, coneMottle, brimMottle, coneStars, lining, tunnel: UInt64
  }

  let shape: Shape
  let mesh: Mesh
  let ropes: Ropes
  let felt: Felt
  let motif: Motif
  let art: Art
  let night: Night
  let mouth: Mouth
  let twinkle: Twinkle
  let puff: [Level]
  let puffPower: Double
  let tunnel: Tunnel
  let seeds: Seeds
}

func checkedHat(_ t: HatTokens) -> HatTokens {
  func fail(_ message: String) -> Never { fatalError("tokens/hat.json: \(message)") }
  if !(0..<1).contains(t.ropes.at.upper) || !(t.ropes.at.upper..<1).contains(t.ropes.at.lower) { fail("ropes.at needs 0 ≤ upper < lower < 1") }
  if t.shape.samples.isEmpty || t.shape.samples.contains(where: { !(0...1).contains($0) }) || t.shape.samples != t.shape.samples.sorted() { fail("shape.samples must be rising values between 0 and 1") }
  if t.twinkle.stars.isEmpty { fail("twinkle.stars needs at least one star") }
  if t.mouth.liningStars.isEmpty { fail("mouth.liningStars needs at least one colour") }
  if t.shape.brim <= 1 { fail("shape.brim must be more than 1 (the crown's radius)") }
  if t.felt.hatching.length.low > t.felt.hatching.length.high || t.felt.hatching.width.low > t.felt.hatching.width.high { fail("felt.hatching ranges need low ≤ high") }
  if t.felt.mottle.spread.low > t.felt.mottle.spread.high || t.felt.mottle.stretch.low > t.felt.mottle.stretch.high { fail("felt.mottle ranges need low ≤ high") }
  if t.art.starLow > t.art.starHigh { fail("art.starLow must not be above art.starHigh") }
  if t.mouth.liningStarLow > t.mouth.liningStarHigh { fail("mouth.liningStarLow must not be above mouth.liningStarHigh") }
  if !(0...1).contains(t.art.edgeFrom) { fail("art.edgeFrom must be between 0 and 1") }
  if t.art.bandRhythm.isEmpty || t.art.brimRhythm.isEmpty { fail("art.bandRhythm and art.brimRhythm each need at least one mark") }
  if t.art.bandMarks < 1 || t.art.brimMarks < 1 { fail("art.bandMarks and art.brimMarks must be at least 1") }
  if t.mesh.smoothing < 0 { fail("mesh.smoothing must be 0 or more") }
  if t.puff.isEmpty || zip(t.puff, t.puff.dropFirst()).contains(where: { $0.at >= $1.at }) { fail("puff needs at least one key, and each key's at must come after the one before") }
  return t
}
