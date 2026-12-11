import XCTest

private let keyNames: [Character: String] = [" ": "space"]

private func pressOf(_ touch: Touch, gesture: Gesture, on stage: Stage) throws -> Press {
    Press(name: touch.name, point: try point(touch.target, on: stage), gesture: gesture, answersAt: touch.answersAt ?? .down)
}

private func dragPress(_ drag: Drag, on stage: Stage) throws -> Press {
    let start = try point(drag.target, on: stage)
    let end: CGPoint
    switch drag.to {
    case .by(let dx, let dy): end = CGPoint(x: start.x + dx, y: start.y + dy)
    case .target(let target): end = try point(target, on: stage)
    }
    return Press(name: drag.name, point: start,
                 gesture: .drag(to: end, hold: drag.hold, velocity: drag.velocity, thenHold: drag.thenHold ?? 0),
                 answersAt: drag.answersAt ?? .down)
}

private func optionalTap(_ tap: Touch, wait: Double, film: Bool, on stage: Stage, file: RecordFile) throws {
    guard let found = element(tap.target, on: stage), found.waitForExistence(timeout: wait), !found.frame.isEmpty else { return }
    let press = Press(name: tap.name, point: CGPoint(x: found.frame.midX, y: found.frame.midY),
                      gesture: .tap(seconds: tap.seconds ?? stage.script.pace.tap), answersAt: tap.answersAt ?? .down)
    let record = try touch(press, film: film)
    try file.update { $0.touches.append(record) }
}

private func seen(_ found: XCUIElement) -> String {
    guard found.exists else { return "missing" }
    return "label \(found.label) value \(String(describing: found.value ?? ""))"
}

private func check(_ check: Check, on stage: Stage, file: RecordFile) throws {
    let found = element(check.target, on: stage)
    let holds: () -> Bool = {
        guard let found else { return false }
        if let exists = check.exists, found.exists != exists { return false }
        if let label = check.label, !(found.exists && found.label == label) { return false }
        if let value = check.value, !(found.exists && (found.value as? String) == value) { return false }
        return true
    }
    let limit = Date().addingTimeInterval(stage.timeout(check.timeout))
    while !holds() && Date() < limit { Thread.sleep(forTimeInterval: stage.script.pace.poll) }
    let passed = holds()
    let saw = found.map(seen) ?? "no element"
    try file.update { $0.checks.append(CheckRecord(what: check.what, passed: passed, seen: saw)) }
    XCTAssertTrue(passed, "\(check.what): saw \(saw)")
}

func act(_ step: Step, film: Bool, on stage: Stage, file: RecordFile) throws -> Stage {
    let record: (TouchRecord) throws -> Void = { touch in try file.update { $0.touches.append(touch) } }
    switch step {
    case let .launch(alias, terminate):
        let app = stage.app(alias)
        if terminate { app.terminate() }
        app.launch()
        return Stage(script: stage.script, screen: stage.screen, current: app)
    case .terminate(let alias):
        stage.app(alias).terminate()
    case .messages(let conversation):
        return try openMessages(conversation, film: film, on: stage, file: file)
    case .tap(let tap):
        if let wait = tap.optional { try optionalTap(tap, wait: wait, film: film, on: stage, file: file); break }
        try record(try touch(try pressOf(tap, gesture: .tap(seconds: tap.seconds ?? stage.script.pace.tap), on: stage), film: film))
    case .hold(let hold):
        try record(try touch(try pressOf(hold, gesture: .hold(seconds: try XCTUnwrap(hold.seconds, "a hold needs seconds")), on: stage), film: film))
    case .drag(let drag), .flick(let drag):
        try record(try touch(try dragPress(drag, on: stage), film: film))
    case .type(let typing):
        try typeLetters(typing, film: film, on: stage) { try point(.key(keyNames[$0] ?? String($0)), on: stage) }.forEach(record)
    case .typeUnimagic(let typing):
        try typeLetters(typing, film: film, on: stage) { try unimagicKey($0, on: stage) }.forEach(record)
    case let .searchKey(name, answersAt):
        let press = Press(name: name, point: try point(.key("search"), on: stage),
                          gesture: .tap(seconds: stage.script.pace.tap), answersAt: answersAt ?? .down)
        try record(try touch(press, film: film))
    case .wait(let seconds):
        Thread.sleep(forTimeInterval: seconds)
    case let .waitFor(target, timeout, gone):
        let found = try XCTUnwrap(element(target, on: stage), "\(target) is not an element")
        if gone {
            XCTAssertTrue(found.waitForNonExistence(timeout: stage.timeout(timeout)), "\(target) stayed")
        } else {
            XCTAssertTrue(found.waitForExistence(timeout: stage.timeout(timeout)), "\(target) never came")
        }
    case let .settle(target, still, timeout):
        try settle(target, still: still, on: stage, timeout: timeout)
    case let .appearance(to, wait):
        switch to {
        case .light: XCUIDevice.shared.appearance = .light
        case .dark: XCUIDevice.shared.appearance = .dark
        }
        let at = now()
        try file.update { $0.appearance.append(AppearanceRecord(to: to, at: at)) }
        Thread.sleep(forTimeInterval: wait)
    case .mark(let name):
        let at = now()
        try file.update { $0.marks.append(MarkRecord(name: name, at: at)) }
    case let .tiles(mark, within, above):
        let glyphs = try glyphTiles(within: within, above: above, on: stage)
        XCTAssertFalse(glyphs.isEmpty, "no glyph tiles in \(within)")
        try file.update { $0.tiles.append(TilesRecord(mark: mark, glyphs: glyphs)) }
    case let .frame(name, target):
        let found = try XCTUnwrap(element(target, on: stage), "\(target) is not an element")
        XCTAssertTrue(found.waitForExistence(timeout: stage.timeout(nil)) && !found.frame.isEmpty, "\(target) never came")
        let frame = found.frame, at = now()
        try file.update { $0.frames.append(FrameRecord(name: name, x: frame.minX, y: frame.minY, width: frame.width, height: frame.height, at: at)) }
    case .check(let given):
        try check(given, on: stage, file: file)
    }
    return stage
}
