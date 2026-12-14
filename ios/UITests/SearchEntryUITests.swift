import XCTest

final class SearchEntryUITests: XCTestCase {
    func testRapidTypingAndPastingKeepTheExactQueryAndFocus() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.clozach.unimagic")
        app.launch()
        if app.buttons["Continue"].waitForExistence(timeout: 1) { app.buttons["Continue"].tap() }
        let table = app.tables["glyph-results"]
        XCTAssertTrue(table.waitForExistence(timeout: 8))
        if app.keyboards.firstMatch.exists {
            let start = table.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            let end = table.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            start.press(forDuration: 0.04, thenDragTo: end)
        }
        let field = app.textFields["glyph-search"]
        field.tap()
        for (term, result) in [("U+1D11E", "glyph-1D11E"), ("grinning face", "glyph-1F600")] {
            field.typeText(term)
            XCTAssertEqual(field.value as? String, term)
            XCTAssertTrue(table.buttons[result].firstMatch.waitForExistence(timeout: 8))
            XCTAssertTrue(app.keyboards.firstMatch.exists)
            app.buttons["Clear search"].tap()
        }
        field.typeText("grinning face")
        field.press(forDuration: 0.7)
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Select All")).firstMatch.tap()
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Copy")).firstMatch.tap()
        app.buttons["Clear search"].tap()
        field.press(forDuration: 0.7)
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Paste")).firstMatch.tap()
        XCTAssertEqual(field.value as? String, "grinning face")
        XCTAssertTrue(table.buttons["glyph-1F600"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.keyboards.firstMatch.exists)
    }
}
