import AppKit
import SceneKit

private func hatStar(_ motif: HatTokens.Motif, eight: Bool, size: Double) -> CGPath {
  eight
    ? hatStarPath(points: motif.eightPoints, size: size, pinch: motif.eightPinch, alternate: motif.eightShort)
    : hatStarPath(points: motif.points, size: size, pinch: motif.pinch, alternate: motif.even)
}

func paintCone(_ look: Look, _ t: HatTokens, _ sheet: HatSheet) -> HatPlate {
  let art = t.art
  let motif = t.motif
  let bands = t.ropes.at
  return hatPlate(sheet, felt: t.felt) { context, ink in
    context.setFillColor(ink(.felt(look.colour(t.felt.cone))))
    context.fill(CGRect(x: 0, y: 0, width: sheet.width, height: sheet.height))
    hatBands(context, sheet, from: bands.upper, to: bands.lower) { _ in ink(.felt(look.colour(art.band))) }
    hatBands(context, sheet, from: t.shape.bendTo, to: 1) { v in ink(.felt(look.colour(t.felt.cone).mixed(look.colour(t.felt.deep), hatSmooth(t.shape.bendTo, 1, v)))) }
    hatMottle(context, t.felt.mottle, seed: t.seeds.coneMottle, ink: ink)
    hatHatching(context, t.felt.hatching, share: t.felt.hatching.coneShare, seed: t.seeds.coneFibres, ink: ink)
    let middle = (bands.upper + bands.lower) / 2
    let thread = ink(.thread(look.colour(art.thread)))
    let shine = ink(.shine(look.colour(art.shine)))
    for index in 0..<art.bandMarks {
      let u = Double(index) / Double(art.bandMarks)
      switch art.bandRhythm[index % art.bandRhythm.count] {
      case .star: hatStamp(context, sheet, hatStar(motif, eight: true, size: art.bandStar), u: u, v: middle, colour: shine)
      case .moon: hatStamp(context, sheet, hatMoonPath(size: art.bandStar * art.bandMoon, bite: motif.bite), u: u, v: middle, colour: shine, turn: motif.moonTurn)
      case .dot: hatStamp(context, sheet, hatStar(motif, eight: false, size: art.bandStar * art.bandDot), u: u, v: middle, colour: thread)
      }
    }
    let lower = bands.lower + art.below
    for seam in 0..<art.seams {
      let u = Double(seam) / Double(art.seams) + art.seamStart
      for offset in [-HatRaster.half, HatRaster.half] {
        let du = { (v: Double) in offset * art.stitchGap / sheet.span(v) }
        hatStitch(context, sheet, colour: thread, dash: art.stitchDash, width: art.stitchWidth,
                  from: (u + du(lower), lower), to: (u + art.seamSlant + du(art.seamEnd), art.seamEnd))
      }
    }
    var dice = Dice(t.seeds.coneStars)
    for index in 0..<(art.stars + art.moons) {
      let v = dice.between(lower + art.below, art.starsTo)
      let u = dice.unit()
      let fit = hatGirth(t.shape, v).squareRoot()
      if index < art.moons {
        hatStamp(context, sheet, hatMoonPath(size: art.moonSize * fit, bite: motif.bite), u: u, v: v, colour: shine, turn: dice.between(-art.moonLean, art.moonLean))
      } else {
        let eight = dice.unit() < art.eightShare
        hatStamp(context, sheet, hatStar(motif, eight: eight, size: dice.between(art.starLow, art.starHigh) * fit),
                 u: u, v: v, colour: dice.unit() < art.shineShare ? shine : thread, turn: dice.between(-art.lean, art.lean))
      }
    }
  }
}

func paintBrim(_ look: Look, _ t: HatTokens, _ profile: [SIMD2<Double>], _ sheet: HatSheet) -> HatPlate {
  let art = t.art
  let shape = t.shape
  let outer = hatProfileFind(profile, reach: profile.map(\.x).max() ?? shape.brim, last: false)
  let mid = hatProfileFind(profile, reach: 1 + (shape.brim - 1) * t.twinkle.across, last: false)
  let rim = hatProfileFind(profile, reach: 1 + shape.thickness, last: false)
  let edge = mix(rim, outer, art.edgeFrom)
  return hatPlate(sheet, felt: t.felt) { context, ink in
    context.setFillColor(ink(.felt(look.colour(t.felt.brimUnder))))
    context.fill(CGRect(x: 0, y: 0, width: sheet.width, height: sheet.height))
    hatBands(context, sheet, from: 0, to: outer) { v in
      ink(.felt(look.colour(t.mouth.lining).mixed(look.colour(t.felt.brimTop), hatSmooth(0, rim, v)).mixed(look.colour(t.felt.brimEdge), hatSmooth(edge, outer, v))))
    }
    hatMottle(context, t.felt.mottle, seed: t.seeds.brimMottle, ink: ink)
    hatHatching(context, t.felt.hatching, share: t.felt.hatching.brimShare, seed: t.seeds.brimFibres, ink: ink)
    let thread = ink(.thread(look.colour(art.thread)))
    let shine = ink(.shine(look.colour(art.shine)))
    for (reach, last) in [(1 + art.stitchInner, false), (shape.brim - art.stitchOuter, false), (shape.brim - art.stitchUnder, true)] {
      let v = hatProfileFind(profile, reach: reach, last: last)
      hatStitch(context, sheet, colour: thread, dash: art.stitchDash, width: art.stitchWidth, from: (0, v), to: (1, v))
    }
    for index in 0..<art.brimMarks {
      let u = (Double(index) + HatRaster.half) / Double(art.brimMarks)
      switch art.brimRhythm[index % art.brimRhythm.count] {
      case .star: hatStamp(context, sheet, hatStar(t.motif, eight: true, size: art.brimStar), u: u, v: mid, colour: shine)
      case .swirl: hatStamp(context, sheet, hatSwirlPath(size: art.swirl, swirl: t.motif.swirl), u: u, v: mid, colour: thread, stroke: art.swirlWidth)
      }
    }
  }
}

func paintLining(_ look: Look, _ mouth: HatTokens.Mouth, _ motif: HatTokens.Motif, _ sheet: HatSheet, warmth: NSColor, fadeFrom: Double, fadeTo: Double, warm: (Double) -> Double, count: Int, seed: UInt64) -> CGImage {
  let context = hatCanvas(sheet.width, sheet.height)
  let base = look.colour(mouth.lining)
  let dark = look.colour(mouth.liningDark)
  func fade(_ v: Double) -> Double { hatSmooth(fadeFrom, fadeTo, v) }
  hatBands(context, sheet, from: 0, to: 1) { v in base.mixed(warmth, warm(v)).mixed(dark, fade(v)).cgColor }
  var dice = Dice(seed)
  for _ in 0..<count {
    let v = dice.unit()
    let colour = look.colour(mouth.liningStars[dice.index(mouth.liningStars.count)]).withAlphaComponent(CGFloat(1 - mouth.starFade * fade(v)))
    hatStamp(context, sheet, hatStarPath(points: motif.points, size: mouth.liningStar * dice.between(mouth.liningStarLow, mouth.liningStarHigh), pinch: motif.slender, alternate: motif.even), u: dice.unit(), v: v, colour: colour.cgColor, turn: dice.between(-mouth.liningLean, mouth.liningLean))
  }
  return hatImage(context)
}
