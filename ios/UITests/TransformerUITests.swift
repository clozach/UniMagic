import XCTest

final class TransformerUITests: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "com.clozach.unimagic")

    func testTransformerLibraryAndMetadata() {
        continueAfterFailure = false
        let original = XCUIDevice.shared.appearance
        defer { XCUIDevice.shared.appearance = original }
        app.launch()
        let open = app.buttons["transformers-open"]
        XCTAssertTrue(open.waitForExistence(timeout: 15), app.debugDescription)
        capturePair("home")
        open.tap()
        let upcase = app.buttons["transformer-upcase"].firstMatch
        XCTAssertTrue(upcase.waitForExistence(timeout: 6), app.debugDescription)
        let downcase = app.buttons["transformer-downcase"].firstMatch
        let creation = app.descendants(matching: .any)["transformer-create"].firstMatch
        XCTAssertTrue(downcase.exists)
        XCTAssertTrue(creation.exists)
        XCTAssertLessThan(max(upcase.frame.maxY, downcase.frame.maxY), creation.frame.midY)
        capturePair("library")
        upcase.tap()
        let update = app.descendants(matching: .any)["transformer-update"].firstMatch
        XCTAssertTrue(update.waitForExistence(timeout: 6), app.debugDescription)
        XCTAssertTrue(app.textFields["transformer-word"].exists)
        XCTAssertTrue(app.buttons["transformer-teach"].exists)
        capturePair("metadata")
        let word = app.textFields["transformer-word"]
        let alias = "thunder" + UUID().uuidString.prefix(5).lowercased()
        word.tap()
        word.typeText(alias)
        app.buttons["transformer-teach"].tap()
        XCTAssertTrue(app.staticTexts[alias].waitForExistence(timeout: 5), app.debugDescription)
        app.launch()
        XCTAssertTrue(open.waitForExistence(timeout: 15))
        open.tap()
        let search = app.textFields["transformer-search"]
        search.tap()
        search.typeText(alias)
        XCTAssertTrue(upcase.waitForExistence(timeout: 5))
        XCTAssertFalse(downcase.exists)
        XCTAssertTrue(creation.exists, "The create control stays accessible when filtering")
        upcase.tap()
        let learned = app.staticTexts[alias]
        XCTAssertTrue(learned.waitForExistence(timeout: 5))
        app.cells.containing(.staticText, identifier: alias).firstMatch.buttons["Forget"].tap()
        XCTAssertFalse(learned.exists)
    }

    private func capturePair(_ name: String) {
        for theme in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = theme
            // Wait for the remote keyboard and the host scene to finish the appearance transition.
            Thread.sleep(forTimeInterval: 1.2)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = name + (theme == .dark ? "-dark" : "-light")
            shot.lifetime = .keepAlways
            add(shot)
        }
    }
}
