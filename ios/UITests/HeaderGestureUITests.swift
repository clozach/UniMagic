import XCTest

final class HeaderGestureUITests: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "com.clozach.unimagic")
    override func setUp() { super.setUp(); continueAfterFailure = false }

    func testPinDragRenameAndUndoInFilteredHeaders() {
        app.launch()
        let family = "Header " + String(UUID().uuidString.prefix(5))
        let firstName = family + " One", secondName = family + " Two"
        create(firstName); create(secondName)
        app.buttons["category-settings"].tap()
        let search = app.textFields["glyph-search"]
        search.tap(); search.typeText(family + "\n")
        let first = header(firstName), second = header(secondName)
        XCTAssertTrue(first.waitForExistence(timeout: 6) && second.isHittable, app.debugDescription)
        let firstID = String(first.identifier.dropFirst("category-reveal-collection:".count))
        let secondID = String(second.identifier.dropFirst("category-reveal-collection:".count))
        XCTAssertLessThan(first.frame.midY, second.frame.midY)
        capture("header-rows")
        second.press(forDuration: 0.7)
        let pin = app.buttons["collection-magnet-" + secondID]
        let gap = app.descendants(matching: .any)["collection-gap-" + firstID].firstMatch
        XCTAssertTrue(pin.waitForExistence(timeout: 5) && gap.isHittable, app.debugDescription)
        capture("header-pinned")
        pin.press(forDuration: 0.15, thenDragTo: gap, withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertTrue(wait { second.isHittable && second.frame.midY < first.frame.midY }, app.debugDescription)
        app.buttons["Undo collection edit"].firstMatch.tap()
        XCTAssertTrue(wait { first.frame.midY < second.frame.midY })
        first.swipeRight()
        let edit = app.buttons["Edit"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5) && edit.isHittable)
        edit.tap()
        let name = app.textFields["collection-rename-field"]
        name.typeText(firstName + " renamed\n")
        XCTAssertTrue(header(firstName + " renamed").waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["Undo collection edit"].firstMatch.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        for row in [first, second] {
            let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
            let stop = start.withOffset(CGVector(dx: -80, dy: 0))
            start.press(forDuration: 0.08, thenDragTo: stop)
            app.buttons["Delete"].firstMatch.tap()
            app.alerts.buttons["Delete"].tap()
            XCTAssertTrue(wait { !row.exists })
        }
    }

    private func create(_ name: String) {
        app.buttons["add-to-collection"].tap()
        app.buttons["Add to New Collection"].tap()
        let field = app.textFields["new-collection-name"]
        field.tap(); field.typeText(name)
        app.buttons["Choose first glyph"].tap()
        let glyphSearch = app.textFields["collection-glyph-search"]
        XCTAssertTrue(glyphSearch.waitForExistence(timeout: 6), app.debugDescription)
        if app.buttons["Clear glyph search"].isHittable { app.buttons["Clear glyph search"].tap() }
        glyphSearch.tap(); glyphSearch.typeText("U+0041\n")
        let glyph = app.buttons["choose-glyph-0041"]
        XCTAssertTrue(glyph.waitForExistence(timeout: 6))
        glyph.tap()
        XCTAssertTrue(wait { !glyphSearch.exists })
    }

    private func header(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label == %@", "category-reveal-collection:", name + ", Custom collection")).firstMatch
    }
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func wait(_ condition: @escaping () -> Bool) -> Bool {
        XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: 6) == .completed
    }
}
