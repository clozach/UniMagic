import XCTest

final class StandaloneSettingsUITests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.clozach.unimagic")
    override func setUp() { super.setUp(); continueAfterFailure = false }
    func testSettingsShowVersionAndNoUpdateSwitch() {
        app.launch()
        XCTAssertTrue(app.buttons["category-settings"].waitForExistence(timeout: 10))
        app.buttons["category-settings"].tap()
        let version = app.staticTexts["settings-version"]
        XCTAssertTrue(version.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertNotNil(version.label.range(of: #"^\d+\.\d+\.\d+ \(\d+\)$"#, options: .regularExpression), version.label)
        XCTAssertFalse(app.switches["paired-mac-updates"].exists, "The phone offers no paired-Mac update switch")
        XCTAssertFalse(app.buttons["paired-mac-check"].exists)
        XCTAssertTrue(app.tables["category-header-list"].buttons.firstMatch.isHittable, "The current section’s header appears in the picker")
        capture("settings")
    }
    func testCategoryArtworkAndVisibilityRemainAvailable() {
        app.launch()
        XCTAssertTrue(app.buttons["category-settings"].waitForExistence(timeout: 10))
        app.buttons["category-settings"].tap()
        let filter = app.textFields["glyph-search"]
        filter.tap(); filter.typeText("Musical Symbols\n")
        let toggle = app.buttons["category-enabled-unichar:Category-MusicalSymbols"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), app.debugDescription)
        let old = toggle.value as? String
        toggle.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in toggle.value as? String != old }, object: nil)], timeout: 5), .completed)
        toggle.tap()
        capture("category-artwork")
    }
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}
