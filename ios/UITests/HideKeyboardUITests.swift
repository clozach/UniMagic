import XCTest

final class HideKeyboardUITests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.clozach.unimagic")
    private var field: XCUIElement { app.descendants(matching: .any)["new-collection-name"].firstMatch }
    private var hide: XCUIElement { app.buttons["keyboard-hide"] }

    override func setUp() {
        continueAfterFailure = false
        enableKeyboard()
    }

    func testHideFromBrowseAndSearchPreservesText() {
        openKeyboard()
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = appearance
            verifyDismissal()
        }
    }

    private func verifyDismissal() {
        app.buttons["keyboard-browse"].tap()
        let browseFrame = app.buttons["keyboard-browse"].frame
        let hideFrame = hide.frame
        XCTAssertTrue(hide.isHittable)
        XCTAssertEqual(hide.label, "Hide Keyboard")
        XCTAssertGreaterThanOrEqual(hideFrame.width, 44)
        XCTAssertGreaterThanOrEqual(hideFrame.height, 44)
        capture("browse-after")
        assertDismissalPreservesText()
        field.tap()
        XCTAssertTrue(hide.waitForExistence(timeout: 10))
        search()
        XCTAssertEqual(hide.frame, hideFrame)
        XCTAssertEqual(app.buttons["keyboard-browse"].frame, browseFrame)
        capture("search-after")
        let heart = app.scrollViews["glyph-results"].buttons["glyph-2764"].firstMatch
        XCTAssertTrue(heart.waitForExistence(timeout: 10))
        heart.tap()
        let text = field.value as? String ?? ""
        XCTAssertTrue(text.unicodeScalars.contains { $0.value == 0x2764 }, text)
        assertDismissalPreservesText()
        capture("hidden-after")
        field.tap()
        XCTAssertTrue(hide.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["hea"].exists, "Reopening retains the search")
        XCTAssertEqual(field.value as? String, text)
    }

    private func enableKeyboard() {
        app.launch()
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        for _ in 0..<6 where !settings.buttons["General"].exists { settings.navigationBars.buttons.firstMatch.tap() }
        settings.buttons["General"].tap()
        let keyboard = settings.buttons["Keyboard"]
        for _ in 0..<6 where !keyboard.isHittable { settings.swipeUp() }
        keyboard.tap(); settings.buttons["KEYBOARDS"].tap()
        if settings.cells["com.clozach.unimagic.keyboard"].exists { return }
        settings.buttons["AddNewKeyboard"].tap(); settings.cells["com.clozach.unimagic"].tap()
    }
    private func openKeyboard() {
        app.launch()
        XCTAssertTrue(app.buttons["add-to-collection"].firstMatch.waitForExistence(timeout: 15), app.debugDescription)
        app.buttons["add-to-collection"].firstMatch.tap()
        app.buttons["Add to New Collection"].tap()
        for _ in 0..<8 where !field.isHittable { app.swipeUp() }
        XCTAssertTrue(field.isHittable, app.debugDescription)
        field.tap()
        let search = app.buttons["keyboard-search"]
        for _ in 0..<4 where !search.waitForExistence(timeout: 5) {
            app.buttons.matching(NSPredicate(format: "label == %@", "Next keyboard")).firstMatch.tap()
        }
        XCTAssertTrue(search.waitForExistence(timeout: 15), app.debugDescription)
        app.buttons["keyboard-browse"].tap()
    }

    private func search() {
        app.buttons["keyboard-search"].tap()
        if app.buttons["keyboard-clear-search"].exists { app.buttons["keyboard-clear-search"].tap() }
        for letter in ["h", "e", "a"] { app.buttons[letter].tap() }
        XCTAssertTrue(app.scrollViews["glyph-results"].buttons["glyph-2764"].firstMatch.waitForExistence(timeout: 10))
    }

    private func assertDismissalPreservesText() {
        let text = field.value as? String
        hide.tap()
        let hidden = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !self.hide.exists && !self.app.buttons["keyboard-search"].exists }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [hidden], timeout: 5), .completed)
        XCTAssertEqual(field.value as? String, text)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name + (XCUIDevice.shared.appearance == .dark ? "-dark" : "-light"); attachment.lifetime = .keepAlways; add(attachment)
    }
}
