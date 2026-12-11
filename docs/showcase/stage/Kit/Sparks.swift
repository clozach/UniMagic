import AppKit
import SceneKit

extension Look {
  struct Spark: Decodable {
    struct Swell: Decodable {
      let from: Double
      let peak: Double
      let to: Double
      let peakAt: Double
      let fadeFrom: Double
    }

    let star: String
    let face: String
    let colours: [String]
    let countLow: Int
    let countHigh: Int
    let sizeLow: Double
    let sizeHigh: Double
    let reachLow: Double
    let reachHigh: Double
    let secondsLow: Double
    let secondsHigh: Double
    let spin: Double
    let depth: Double
    let glow: Double
    let lean: Double
    let leanLeast: Double
    let travelPower: Double
    let swell: Swell
  }
}

struct Burst {
  let node: SCNNode
  let update: (Double) -> Void
}

private struct Star {
  let node: SCNNode
  let reach: Vec
  let size: Double
  let seconds: Double
  let spin: Double
}

private func scale(_ swell: Look.Spark.Swell, at age: Double) -> Double {
  age < swell.peakAt ? mix(swell.from, swell.peak, age / swell.peakAt) : mix(swell.peak, swell.to, (age - swell.peakAt) / (1 - swell.peakAt))
}

private func opacity(_ swell: Look.Spark.Swell, at age: Double) -> Double {
  age < swell.peakAt ? age / swell.peakAt : age < swell.fadeFrom ? 1 : 1 - (age - swell.fadeFrom) / (1 - swell.fadeFrom)
}

func makeBurst(_ world: World, spark: Look.Spark, at start: Double, seed: UInt64, scale size: Double) -> Burst {
  let look = world.look
  var dice = Dice(seed)
  let node = SCNNode()
  guard let outline = glyphOutline(world.glyphs, spark.star, face: spark.face), outline.font == spark.face else {
    fatalError("look.json spark.star \(spark.star) is not drawn by \(spark.face); name the face that has it")
  }
  let count = spark.countLow + dice.index(spark.countHigh - spark.countLow + 1)
  let stars = (0..<count).map { _ -> Star in
    let colour = look.colour(spark.colours[dice.index(spark.colours.count)])
    let material = lit(colour)
    material.emission.contents = colour
    material.emission.intensity = spark.glow
    guard let star = glyphSolid(world.glyphs, spark.star, face: spark.face, height: 1, depth: spark.depth, chamfer: 0, flatness: look.solid.flatness, style: SolidStyle(face: material, side: material)) else {
      fatalError("look.json spark.star \(spark.star) has no outline in \(spark.face) that SceneKit can extrude without dropping or adding faces")
    }
    star.castsShadow = false
    star.isHidden = true
    node.addChildNode(star)
    let angle = dice.between(0, 2 * .pi)
    let reach = dice.between(spark.reachLow, spark.reachHigh) * size
    let lean = dice.between(spark.leanLeast, 1) * spark.lean * size
    return Star(node: star, reach: Vec(cos(angle) * reach, sin(angle) * reach, lean), size: dice.between(spark.sizeLow, spark.sizeHigh) * size,
                seconds: dice.between(spark.secondsLow, spark.secondsHigh), spin: dice.between(-spark.spin, spark.spin))
  }
  return Burst(node: node) { time in
    for star in stars {
      let age = (time - start) / star.seconds
      star.node.isHidden = age < 0 || age > 1
      if star.node.isHidden { continue }
      let travel = Ease.out(age, power: spark.travelPower)
      star.node.simdPosition = SIMD3<Float>(star.reach * travel)
      star.node.simdScale = SIMD3<Float>(repeating: Float(star.size * scale(spark.swell, at: age)))
      star.node.opacity = CGFloat(opacity(spark.swell, at: age))
      star.node.eulerAngles.z = star.spin * travel
    }
  }
}
