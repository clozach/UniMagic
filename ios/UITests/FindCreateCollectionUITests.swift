import XCTest

final class FindCreateCollectionUITests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.clozach.unimagic")
    var search: XCUIElement { app.textFields["glyph-search"] }
    func testFindCreateEditAndUndo() {
        continueAfterFailure = false
        app.launch()
        if app.buttons["Continue"].waitForExistence(timeout: 1) { app.buttons["Continue"].tap() }
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Help"].exists)
        XCTAssertFalse(app.buttons["Clear search"].exists)
        capture("picker")
        app.buttons["category-settings"].tap()
        XCTAssertTrue(app.tables["category-header-list"].waitForExistence(timeout: 5))
        capture("headers")
        search.tap(); search.typeText("Other Glyphs\n")
        XCTAssertFalse(app.buttons["category-reveal-set:Other Glyphs"].exists)
        capture("other")
        app.buttons["category-settings"].tap()
        XCTAssertFalse(app.buttons["Clear search"].exists)
        search.tap(); search.typeText("emoji\n")
        let collection = app.buttons["search-collection-set:Emojis"]
        XCTAssertTrue(collection.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(app.tables["glyph-results"].buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "glyph-")).firstMatch.waitForExistence(timeout: 8))
        capture("search")
        collection.tap()
        XCTAssertTrue(app.buttons["app-context-back"].waitForExistence(timeout: 5))
        app.buttons["app-context-back"].tap()
        XCTAssertTrue(collection.waitForExistence(timeout: 8))
        XCTAssertEqual(search.value as? String, "emoji")
        app.buttons["create-search-collection"].tap()
        XCTAssertTrue(app.textFields["collection-glyph-search"].waitForExistence(timeout: 5))
        capture("first-glyph")
        XCTAssertFalse(app.buttons["suggest-collection-glyphs"].exists, "Choosing a first glyph is by hand")
        app.navigationBars["Choose first glyph"].buttons["Cancel"].tap()
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "search-collection-collection:")).firstMatch.exists)
        app.buttons["create-search-collection"].tap()
        app.buttons["Clear glyph search"].tap()
        app.textFields["collection-glyph-search"].tap()
        app.textFields["collection-glyph-search"].typeText("U+1F600\n")
        XCTAssertTrue(app.buttons["choose-glyph-1F600"].waitForExistence(timeout: 5))
        app.buttons["choose-glyph-1F600"].tap()
        let title = app.otherElements.matching(NSPredicate(format: "identifier BEGINSWITH %@", "browse-header-collection:")).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 8), app.debugDescription)
        capture("created")

        // Add a second glyph through its details, and verify membership survives relaunch.
        search.tap(); search.typeText("U+1F352\n")
        app.tables["glyph-results"].buttons["glyph-1F352"].firstMatch.press(forDuration: 0.65)
        app.buttons["detail-add-to-collection"].tap()
        capture("add")
        app.buttons["Add to Existing Collection"].tap()
        app.buttons["emoji"].tap()
        app.navigationBars["Character"].buttons["Done"].tap()
        app.terminate(); app.launch()
        if app.buttons["Continue"].waitForExistence(timeout: 1) { app.buttons["Continue"].tap() }
        app.buttons["category-settings"].tap()
        search.tap(); search.typeText("emoji\n")
        let custom = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "category-reveal-collection:")).firstMatch
        XCTAssertTrue(custom.waitForExistence(timeout: 6))
        let id = String(custom.identifier.dropFirst("category-reveal-".count))
        let eye = app.buttons["category-enabled-" + id]
        eye.tap()
        XCTAssertEqual(eye.value as? String, "Hidden")
        capture("hidden")
        XCTAssertTrue(custom.isHittable)
        eye.tap()
        XCTAssertEqual(eye.value as? String, "Shown")
        app.buttons["category-symbol-settings-" + id].tap()
        app.buttons["Edit glyphs"].tap()
        capture("edit-members")
        app.buttons["collection-remove-1F352"].tap()
        app.buttons["collection-remove-1F600"].tap()
        XCTAssertTrue(app.tables["category-header-list"].waitForExistence(timeout: 5))
        XCTAssertFalse(custom.exists)
        let undo = app.buttons["Undo collection edit"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        capture("last-glyph-undo")
        undo.tap()
        XCTAssertTrue(custom.waitForExistence(timeout: 5))
        capture("restored")
        app.buttons["category-symbol-settings-" + id].tap(); app.buttons["Edit glyphs"].tap()
        XCTAssertTrue(app.buttons["collection-remove-1F600"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["collection-remove-1F352"].exists)
        app.buttons["collection-remove-1F600"].tap()
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name; shot.lifetime = .keepAlways; add(shot)
    }
}
