import SceneKit

struct MacKey: Decodable {
  let name: String
  let units: Double
  let face: KeyFace
}

struct MacPress: Decodable {
  let keys: [String]
  let after: Double
  let shows: String
}

struct MacTumble: Decodable {
  let lands: String
  let after: Double
  let stagger: Double
  let flight: Double
  let rise: Double
  let drop: Double
  let spins: Double
  let tilt: Double
  let small: Double
  let power: Double
  let overshoot: Double
}

struct MacStroke: Decodable {
  let down: Double
  let held: Double
  let up: Double
  let downPower: Double
  let upPower: Double
}

struct Keys: Decodable {
  let at: Position
  let yaw: Double
  let lean: Double
  let size: Double
  let tumble: MacTumble
  let stroke: MacStroke
  let row: [MacKey]
  let presses: [MacPress]
}

struct MacShown {
  let at: Double
  let picture: String
  let from: Vec
}

struct MacKeyRow {
  let update: Update
  let shown: [MacShown]
}

private enum Spin {
  static let turn = 2 * Double.pi
  static let golden = 2.399963229728653
}

private struct Flying {
  let cap: Keycap
  let spec: MacKey
  let home: Vec
  let launch: Double
  let lands: Double
  let mouth: Vec
  let lift: Vec
  let axis: SIMD3<Float>
}

private func stroke(_ time: Double, _ stroke: MacStroke, at pressed: [Double]) -> Double {
  pressed.map { start in
    let age = time - start
    if age < 0 { return 0 }
    if age < stroke.down { return Ease.out(age / stroke.down, power: stroke.downPower) }
    if age < stroke.down + stroke.held { return 1 }
    return 1 - Ease.inOut(span(age, from: stroke.down + stroke.held, for: stroke.up), power: stroke.upPower)
  }.max() ?? 0
}

private func pressTimes(_ keys: Keys, landing: [String: Double]) -> [Double] {
  guard !keys.presses.isEmpty else { fatalError("the Mac beat presses no keys") }
  return keys.presses.reduce(into: [Double]()) { times, press in
    guard !press.keys.isEmpty else { fatalError("a press in the Mac beat names no key") }
    let ready = press.keys.map { name -> Double in
      guard let lands = landing[name] else { fatalError("the Mac beat presses \(name), which is not in its key row \(keys.row.map(\.name))") }
      return lands
    }.max() ?? 0
    times.append(max(times.last ?? ready, ready) + press.after)
  }
}

func keyRow(_ stage: Stage, _ keys: Keys, _ ride: Ride) -> MacKeyRow {
  guard Set(keys.row.map(\.name)).count == keys.row.count else { fatalError("the Mac key row names a key twice") }
  let row = SCNNode()
  row.simdPosition = SIMD3<Float>(keys.at.vec)
  row.simdOrientation = turn(yaw: keys.yaw, lean: -keys.lean)
  row.simdScale = SIMD3<Float>(repeating: Float(keys.size))
  stage.world.root.addChildNode(row)
  let tumble = keys.tumble
  let start = ride.landing(tumble.lands) + tumble.after
  let total = keys.row.map(\.units).reduce(0, +)
  let lefts = keys.row.reduce(into: [-total / 2]) { $0.append($0.last! + $1.units) }
  let flying = keys.row.enumerated().map { index, spec -> Flying in
    let cap = makeKeycap(stage.world, face: spec.face, units: spec.units)
    cap.node.isHidden = true
    row.addChildNode(cap.node)
    let launch = start + Double(index) * tumble.stagger
    let mouth = Vec(row.simdConvertPosition(SIMD3<Float>(ride.mouth(launch)), from: nil))
    let lift = Vec(row.simdConvertVector(SIMD3<Float>(ride.up(launch) * tumble.rise), from: nil))
    let angle = Double(index) * Spin.golden
    return Flying(cap: cap, spec: spec, home: Vec(lefts[index] + spec.units / 2, 0, 0), launch: launch, lands: launch + tumble.flight, mouth: mouth, lift: lift,
                  axis: simd_normalize(SIMD3<Float>(Float(cos(angle)), Float(sin(angle)), Float(tumble.tilt))))
  }
  let landing = Dictionary(uniqueKeysWithValues: flying.map { ($0.spec.name, $0.lands) })
  let times = pressTimes(keys, landing: landing)
  let centres = Dictionary(uniqueKeysWithValues: flying.map { ($0.spec.name, Vec(row.simdConvertPosition(SIMD3<Float>($0.home), to: nil))) })
  let pressed = Dictionary(uniqueKeysWithValues: keys.row.map { spec in
    (spec.name, zip(keys.presses, times).filter { $0.0.keys.contains(spec.name) }.map(\.1))
  })
  let shown = zip(keys.presses, times).map { press, time -> MacShown in
    let from = press.keys.compactMap { centres[$0] }.reduce(Vec(repeating: 0), +) / Double(press.keys.count)
    return MacShown(at: time + keys.stroke.down, picture: press.shows, from: from)
  }
  return MacKeyRow(update: { time in
    for key in flying {
      key.cap.node.isHidden = time < key.launch
      if time < key.launch { continue }
      let age = span(time, from: key.launch, for: tumble.flight)
      let eased = Ease.out(age, power: tumble.power)
      key.cap.node.simdPosition = SIMD3<Float>(curve(key.mouth, key.mouth + key.lift, key.home + Vec(0, 0, tumble.drop), key.home, eased))
      key.cap.node.simdOrientation = simd_quatf(angle: Float(tumble.spins * Spin.turn * (1 - eased)), axis: key.axis)
      key.cap.node.simdScale = SIMD3<Float>(repeating: Float(mix(tumble.small, 1, Ease.back(age, overshoot: tumble.overshoot))))
      key.cap.press(stroke(time, keys.stroke, at: pressed[key.spec.name] ?? []))
    }
  }, shown: shown)
}
