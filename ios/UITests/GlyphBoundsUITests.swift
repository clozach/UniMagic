import XCTest

// Captures for projects/unimagic/glyph-bounds.md: the dash search grid and the em dash details header.
final class GlyphBoundsUITests: XCTestCase {
    func testCaptureDashGridAndDetails() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.clozach.unimagic")
        app.launch()
        if app.buttons["Continue"].waitForExistence(timeout: 2) { app.buttons["Continue"].tap() }
        let field = app.textFields["glyph-search"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.tap()
        if app.buttons["Continue"].waitForExistence(timeout: 1) { app.buttons["Continue"].tap(); field.tap() }
        field.typeText("dash")
        let table = app.tables["glyph-results"]
        let emDash = table.buttons["glyph-2014"].firstMatch
        XCTAssertTrue(emDash.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(table.buttons["glyph-2013"].firstMatch.exists, "The en dash sits beside the em dash")
        sleep(1)
        capture("dash-grid")
        emDash.press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["detail-pick-character"].waitForExistence(timeout: 5), app.debugDescription)
        sleep(1)
        capture("em-dash-details")
    }
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}
