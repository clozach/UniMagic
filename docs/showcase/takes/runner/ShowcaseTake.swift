import XCTest

final class ShowcaseTake: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testTake() throws {
        let env = ProcessInfo.processInfo.environment
        let scriptPath = try XCTUnwrap(env["SHOWCASE_SCRIPT"], "SHOWCASE_SCRIPT is not set")
        let out = try XCTUnwrap(env["SHOWCASE_OUT"], "SHOWCASE_OUT is not set")
        let script = try JSONDecoder().decode(TakeScript.self, from: Data(contentsOf: URL(fileURLWithPath: scriptPath)))
        let file = RecordFile(path: out + "/runner.json")
        let screen = screenFrame()
        try file.update { $0.id = script.id; $0.screen = [screen.width, screen.height] }
        var stage = Stage(script: script, screen: screen, current: Springboard.app)
        for step in script.setup { stage = try act(step, film: false, on: stage, file: file) }
        try file.update { $0.marks.append(MarkRecord(name: "film starts", at: now())) }
        for step in script.film { stage = try act(step, film: true, on: stage, file: file) }
        try file.update { $0.marks.append(MarkRecord(name: "film ends", at: now())); $0.finished = true }
    }
}
