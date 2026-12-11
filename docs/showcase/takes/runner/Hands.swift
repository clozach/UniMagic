import XCTest

enum Gesture {
    case tap(seconds: Double)
    case hold(seconds: Double)
    case drag(to: CGPoint, hold: Double, velocity: Double, thenHold: Double)

    var kind: String {
        switch self {
        case .tap: return "tap"
        case .hold: return "hold"
        case .drag: return "drag"
        }
    }
}

struct Press {
    let name: String
    let point: CGPoint
    let gesture: Gesture
    let answersAt: Answer
}

enum Motion {
    static let movesPerSecond = 60.0
}

enum Springboard {
    static let bundle = "com.apple.springboard"
    static var app: XCUIApplication { XCUIApplication(bundleIdentifier: bundle) }
}

func screenFrame() -> CGRect { Springboard.app.frame }

private func travel(from start: CGPoint, to end: CGPoint, velocity: Double) -> Double {
    hypot(end.x - start.x, end.y - start.y) / velocity
}

func lasting(_ press: Press) -> Double {
    switch press.gesture {
    case .tap(let seconds), .hold(let seconds): return seconds
    case let .drag(end, hold, velocity, thenHold): return hold + travel(from: press.point, to: end, velocity: velocity) + thenHold
    }
}

private func path(_ press: Press) -> XCPointerEventPath {
    let path = XCPointerEventPath(forTouchAt: press.point, offset: 0)
    switch press.gesture {
    case .tap(let seconds), .hold(let seconds):
        path.liftUp(atOffset: seconds)
    case let .drag(end, hold, velocity, thenHold):
        let moving = travel(from: press.point, to: end, velocity: velocity)
        let steps = max(1, Int((moving * Motion.movesPerSecond).rounded(.up)))
        for step in 1...steps {
            let share = Double(step) / Double(steps)
            let point = CGPoint(x: press.point.x + (end.x - press.point.x) * share, y: press.point.y + (end.y - press.point.y) * share)
            path.move(to: point, atOffset: hold + moving * share)
        }
        path.liftUp(atOffset: hold + moving + thenHold)
    }
    return path
}

func touch(_ press: Press, film: Bool) throws -> TouchRecord {
    let record = XCSynthesizedEventRecord(name: press.name, interfaceOrientation: .portrait)
    record.add(path(press))
    let called = now()
    try record.synthesize()
    let returned = now()
    return TouchRecord(press: press, film: film, called: called, returned: returned)
}

func unimagicKey(_ letter: Character, on stage: Stage) throws -> CGPoint {
    let lower = stage.screen.midY
    let gridFirst = stage.script.unimagicKeys?.gridFirst ?? false
    let found = gridFirst ? nil : stage.current.buttons.matching(NSPredicate(format: "label == %@", String(letter))).allElementsBoundByIndex
        .first { $0.exists && !$0.frame.isEmpty && $0.frame.midY > lower }
    if let found { return CGPoint(x: found.frame.midX, y: found.frame.midY) }
    guard let grid = stage.script.unimagicKeys else { throw FindError.missing("UniMagic key \(letter) and no unimagicKeys grid in the script") }
    guard let row = grid.rows.firstIndex(where: { $0.contains(letter) }) else { throw FindError.missing("UniMagic key \(letter) is not in the grid") }
    let keys = Array(grid.rows[row])
    let column = try XCTUnwrap(keys.firstIndex(of: letter))
    let width = (stage.screen.width - grid.keysSideSpace) / Double(keys.count)
    return CGPoint(x: stage.screen.minX + grid.keysFromLeft + (Double(column) + 0.5) * width,
                   y: stage.screen.maxY - grid.firstRowFromBottom + Double(row) * grid.rowPitch)
}

func typeLetters(_ typing: Typing, film: Bool, on stage: Stage, key: (Character) throws -> CGPoint) throws -> [TouchRecord] {
    let presses = try typing.text.map { letter in
        Press(name: "key \(letter)", point: try key(letter), gesture: .tap(seconds: stage.script.pace.tap), answersAt: typing.answersAt ?? .down)
    }
    return try presses.reduce(into: [TouchRecord]()) { sent, press in
        if let last = sent.last { Thread.sleep(forTimeInterval: max(0, last.called + typing.gap - now())) }
        sent.append(try touch(press, film: film))
    }
}
