import XCTest

enum MessagesHost {
    static let alias = "messages"
    static let field = "messageBodyField"
    static let globe = "Next keyboard"
    static let keyboardWait = 3.0
}

func openMessages(_ conversation: String, film: Bool, on stage: Stage, file: RecordFile) throws -> Stage {
    let host = stage.app(MessagesHost.alias)
    XCUIDevice.shared.press(.home)
    host.launch()
    let inMessages = Stage(script: stage.script, screen: stage.screen, current: host)
    let tapAt: (String, CGPoint) throws -> Void = { name, point in
        let press = Press(name: name, point: point, gesture: .tap(seconds: stage.script.pace.tap), answersAt: .down)
        let record = try touch(press, film: film)
        try file.update { $0.touches.append(record) }
    }
    try tapAt("conversation", try point(.element(app: nil, id: nil, label: conversation, type: .staticText, or: nil), on: inMessages))
    let field = host.textFields[MessagesHost.field]
    XCTAssertTrue(field.waitForExistence(timeout: inMessages.timeout(nil)), "the message field never came")
    let globe = host.buttons.matching(NSPredicate(format: "label == %@", MessagesHost.globe)).firstMatch
    if !globe.waitForExistence(timeout: MessagesHost.keyboardWait) {
        try tapAt("message field", CGPoint(x: field.frame.midX, y: field.frame.midY))
    }
    return inMessages
}
