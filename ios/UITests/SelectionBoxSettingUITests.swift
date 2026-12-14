import XCTest

final class SelectionBoxSettingUITests: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "com.clozach.unimagic")

    func testSwitchHidesBoxesWithoutChangingGlyphTargetsAndPersists() throws {
        continueAfterFailure = false
        app.launch()
        if app.buttons["Continue"].waitForExistence(timeout: 1) { app.buttons["Continue"].tap() }

        let setting = showSetting()
        let original = try XCTUnwrap(setting.value as? String)
        if original == "0" { setSwitch(setting, to: true) }
        defer {
            if original == "0" {
                app.launch()
                let current = showSetting()
                if current.value as? String == "1" { setSwitch(current, to: false) }
            }
        }
        capture("settings-on")
        app.buttons["category-settings"].tap()
        searchForDashes()
        let on = try captureDashAndDetails("on")

        let off = showSetting()
        setSwitch(off, to: false)
        app.buttons["category-settings"].tap()
        let hidden = try captureDashAndDetails("off")
        XCTAssertEqual(on.frame, hidden.frame, "The em dash keeps its hit target")
        XCTAssertNotEqual(on.pixels, hidden.pixels, "Turning off the box must change the rendered tile")

        app.terminate()
        app.launch()
        let persisted = showSetting()
        XCTAssertEqual(persisted.value as? String, "0")
        capture("settings-off")
        setSwitch(persisted, to: true)
        app.buttons["category-settings"].tap()
        searchForDashes()
        let restored = app.tables["glyph-results"].buttons["glyph-2014"].firstMatch
        XCTAssertEqual(try XCTUnwrap(restored.screenshot().image.pngData()), on.pixels, "Turning the box back on restores the original rendering")
        restored.tap()
        let status = app.staticTexts["glyph-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 4))
        XCTAssertEqual(status.label, "Copied —")
    }

    private func setSwitch(_ setting: XCUIElement, to enabled: Bool) {
        let hit = CGVector(dx: enabled ? 0.95 : 0.5, dy: 0.5)
        setting.coordinate(withNormalizedOffset: hit).tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", enabled ? "1" : "0"), object: setting)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed)
    }

    private func showSetting() -> XCUIElement {
        let headers = app.buttons["category-settings"]
        XCTAssertTrue(headers.waitForExistence(timeout: 8))
        headers.tap()
        let setting = app.switches["show-selection-boxes"].firstMatch
        XCTAssertTrue(setting.waitForExistence(timeout: 5), app.debugDescription)
        return setting
    }

    private func searchForDashes() {
        let search = app.textFields["glyph-search"]
        search.tap()
        search.typeText("dash\n")
        XCTAssertTrue(app.tables["glyph-results"].buttons["glyph-2014"].firstMatch.waitForExistence(timeout: 6))
    }

    private func captureDashAndDetails(_ state: String) throws -> (frame: CGRect, pixels: Data) {
        let glyph = app.tables["glyph-results"].buttons["glyph-2014"].firstMatch
        XCTAssertTrue(glyph.waitForExistence(timeout: 6))
        let frame = glyph.frame
        let pixels = try XCTUnwrap(glyph.screenshot().image.pngData())
        capture("grid-" + state)
        glyph.press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["detail-pick-character"].waitForExistence(timeout: 5))
        capture("details-" + state)
        app.buttons["Done"].tap()
        return (frame, pixels)
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
