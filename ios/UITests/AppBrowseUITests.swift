import XCTest
import UIKit

final class AppBrowseUITests: XCTestCase {
    static let bundleID = ProcessInfo.processInfo.environment["UNIMAGIC_TEST_APP_BUNDLE"] ?? "com.clozach.unimagic"
    let app = XCUIApplication(bundleIdentifier: AppBrowseUITests.bundleID)
    override func setUp() { super.setUp(); continueAfterFailure = false }
    func testHeaderModeFollowsGridOrderAndUsesTheMainSearchField() {
        launch()
        choose("utility:recents", matching: "Recents")
        let toggle = app.buttons["browse-category"], closed = toggle.frame
        toggle.tap()
        let list = app.tables["category-header-list"]
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        let recents = app.buttons["category-reveal-utility:recents"], emoji = app.buttons["category-reveal-set:Emojis"]
        XCTAssertLessThan(recents.frame.minY, emoji.frame.minY)
        XCTAssertFalse(app.popovers.firstMatch.exists)
        app.buttons["category-settings"].tap()
        choose("block:Cuneiform", matching: "Cuneiform")
        toggle.tap()
        let current = app.buttons["category-reveal-block:Cuneiform"]
        XCTAssertTrue(current.waitForExistence(timeout: 5) && current.isHittable)
        let search = app.textFields["glyph-search"]
        search.tap(); search.typeText("Symbols")
        let first = list.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "category-reveal-")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5) && first.isHittable)
        capture("headers-filtered")
        app.buttons["category-settings"].tap()
        XCTAssertTrue(wait { !list.exists })
        XCTAssertEqual(toggle.frame, closed)
    }
    func testHorizontalSwipesKeepTheVisibleBuiltInCategory() throws {
        try XCTSkipUnless(Self.bundleID == "com.clozach.unimagic", "Standalone picker behavior")
        launch()
        choose("set:Emojis", matching: "Emojis")
        let table = app.tables["glyph-results"]
        let heading = table.otherElements["browse-header-set:Emojis"].firstMatch
        let face = table.buttons["glyph-1F600"].firstMatch
        let chooser = app.buttons["browse-category"]
        XCTAssertTrue(wait { face.exists && face.isHittable && chooser.label == "Category: Emojis" })
        let startY = face.frame.midY
        let left = table.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.4))
        let right = table.coordinate(withNormalizedOffset: CGVector(dx: 0.82, dy: 0.4))
        for (start, end, name) in [(right, left, "left"), (left, right, "right")] {
            start.press(forDuration: 0.04, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
            capture("horizontal-" + name)
            XCTAssertEqual(chooser.label, "Category: Emojis")
            XCTAssertTrue(heading.exists && table.frame.intersects(heading.frame))
            XCTAssertTrue(face.isHittable)
            XCTAssertEqual(face.frame.midY, startY, accuracy: 2)
        }
    }

    func testBackRestoresBrowseOriginAndGlyphPosition() throws {
        try XCTSkipUnless(Self.bundleID == "com.clozach.unimagic", "Standalone picker behavior")
        launch()
        choose("set:Emojis", matching: "Emojis")
        let hat = app.buttons["browse-category"]
        let face = app.tables["glyph-results"].buttons["glyph-1F600"].firstMatch
        XCTAssertTrue(wait { face.isHittable && hat.label == "Category: Emojis" })
        let originalY = face.frame.midY
        face.press(forDuration: 0.72)
        let show = app.buttons["glyph-show-in-category"]
        XCTAssertTrue(wait { show.exists && show.isEnabled })
        show.tap()
        let back = app.buttons["app-context-back"]
        XCTAssertTrue(back.waitForExistence(timeout: 6))
        capture("built-in-context-toolbar")
        back.tap()
        XCTAssertTrue(wait { !back.exists && hat.label == "Category: Emojis" && face.isHittable })
        XCTAssertEqual(face.frame.midY, originalY, accuracy: 2)
    }

    func testColdLaunchAndClearedSearchMatchVisibleCategory() {
        app.terminate()
        app.launchArguments = Self.bundleID == "com.clozach.amaanah.alerts" ? ["--show-unimagic"] : []
        app.launch()
        if app.buttons["Continue"].waitForExistence(timeout: 1) { app.buttons["Continue"].tap() }
        let table = app.tables["glyph-results"], toggle = app.buttons["browse-category"]
        let recents = app.otherElements["browse-header-utility:recents"].firstMatch
        XCTAssertTrue(recents.waitForExistence(timeout: 10), app.debugDescription)
        capture("app-cold-launch-category")
        XCTAssertTrue(wait { toggle.label == "Category: Recents" }, app.debugDescription)
        XCTAssertEqual(recents.frame.minY, table.frame.minY, accuracy: 2)
        choose("unichar:Category-Pictographs", matching: "Pictographs")
        XCTAssertTrue(wait { toggle.label == "Category: Pictographs" })
        let pictographs = app.otherElements["browse-header-unichar:Category-Pictographs"].firstMatch
        XCTAssertEqual(pictographs.frame.minY, table.frame.minY, accuracy: 2, "Explicit navigation keeps its landing")
        let search = app.textFields["glyph-search"]
        search.tap(); search.typeText("U+00A9")
        XCTAssertTrue(table.buttons["glyph-00A9"].waitForExistence(timeout: 10), app.debugDescription)
        app.buttons["Clear search"].firstMatch.tap()
        XCTAssertTrue(wait { toggle.label == "Category: Recents" }, app.debugDescription)
        XCTAssertEqual(recents.frame.minY, table.frame.minY, accuracy: 2)
        toggle.tap()
        let list = app.tables["category-header-list"]
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        app.buttons["category-settings"].tap()
        XCTAssertTrue(wait { !list.exists && self.app.keyboards.count == 0 })
        XCTAssertEqual(toggle.label, "Category: Recents", "Keyboard dismissal preserves the visible category")
        capture("app-cleared-search-category")
    }
    func testPinnedHeaderAndFloatingChooserGeometry() {
        launch()
        let table = app.tables["glyph-results"], toggle = app.buttons["browse-category"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), app.debugDescription)
        let closed = toggle.frame
        XCTAssertEqual(closed.width, 104, accuracy: 1); XCTAssertEqual(closed.height, 94, accuracy: 1)
        XCTAssertEqual(closed.midX, app.frame.midX, accuracy: 1)
        XCTAssertLessThan(closed.maxY, table.frame.maxY)
        XCTAssertFalse(app.otherElements["category-index"].exists)
        choose("unichar:Category-Pictographs", matching: "Pictographs")
        XCTAssertEqual(toggle.frame, closed, "A selected exemplar must not reshape the control")
        for _ in 0..<2 { drag(table, from: 0.7, to: 0.43) }
        let header = app.otherElements["browse-header-unichar:Category-Pictographs"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(header.frame.minY, table.frame.minY, accuracy: 2, "Heading remains pinned")
        XCTAssertGreaterThan(inkRange(header.frame), 70, "Pinned header must paint readable text against its background")
        capture("app-pinned-heading-and-floater")
        toggle.tap()
        let list = app.tables["category-header-list"]
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        let selected = app.buttons["category-reveal-unichar:Category-Pictographs"]
        XCTAssertTrue(wait { selected.exists && selected.isHittable })
        let search = app.textFields["glyph-search"]
        search.tap(); let searchWidth = search.frame.width; search.typeText("Symbols")
        XCTAssertEqual(search.frame.width, searchWidth, accuracy: 1)
        XCTAssertTrue(list.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "category-reveal-")).firstMatch.isHittable)
        capture("app-inline-filter")
        app.buttons["category-settings"].tap()
        XCTAssertTrue(wait { !list.exists })
        XCTAssertEqual(toggle.frame, closed)
    }
    func testContinuousPagingAcrossWindowTrim() {
        launch(); choose("unichar:Category-LetterlikeSymbolsAll", matching: "Letterlike")
        let table = app.tables["glyph-results"]
        let beyondFirstPage = table.buttons["glyph-339D"]
        for _ in 0..<20 where !beyondFirstPage.isHittable { drag(table, from: 0.74, to: 0.39) }
        XCTAssertTrue(beyondFirstPage.isHittable, app.debugDescription)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "more-")).firstMatch.exists)
        capture("app-continuous-page-two")
        for _ in 0..<14 { drag(table, from: 0.74, to: 0.39) }
        XCTAssertGreaterThan(inkRange(table.frame.insetBy(dx: 20, dy: 70)), 70, "Later bounded windows paint glyphs")
        capture("app-continuous-late-window")
        for _ in 0..<10 { drag(table, from: 0.35, to: 0.74) }
        XCTAssertGreaterThan(inkRange(table.frame.insetBy(dx: 20, dy: 70)), 70)
        capture("app-continuous-earlier-window")
    }
    func testLateContextExactOccurrenceAndSearchReturn() {
        launch()
        let search = app.textFields["glyph-search"]
        search.tap(); search.typeText("U+1D11E")
        let result = app.tables["glyph-results"].buttons["glyph-1D11E"]
        XCTAssertTrue(result.waitForExistence(timeout: 10), app.debugDescription)
        result.press(forDuration: 0.6)
        let show = app.buttons["glyph-show-in-category"]
        for _ in 0..<4 where !show.isHittable { app.swipeUp() }
        XCTAssertTrue(show.waitForExistence(timeout: 5) && show.isHittable, app.debugDescription)
        show.tap()
        let target = app.buttons["category-destination-block:Musical Symbols"]
        XCTAssertTrue(target.waitForExistence(timeout: 5), app.debugDescription); target.tap()
        let table = app.tables["glyph-results"]
        XCTAssertTrue(wait { table.buttons["glyph-1D11E"].isHittable }, app.debugDescription)
        XCTAssertTrue(app.buttons["app-context-back"].exists)
        capture("app-late-exact-context")
        app.buttons["app-context-back"].tap()
        XCTAssertTrue(wait { search.value as? String == "U+1D11E" })
        XCTAssertTrue(result.isHittable, "Back restores the exact search result")
        capture("app-context-back-to-search")
    }
    func testUnsupportedCategoryExemplarStaysLegible() {
        launch()
        app.buttons["category-settings"].tap()
        let filter = app.textFields["glyph-search"]
        XCTAssertTrue(filter.waitForExistence(timeout: 5), app.debugDescription)
        filter.tap(); filter.typeText("Byzantine\n")
        let visibility = app.buttons["category-enabled-block:Byzantine Musical Symbols"]
        XCTAssertTrue(visibility.waitForExistence(timeout: 5), app.debugDescription)
        if visibility.value as? String == "Hidden" { visibility.tap() }
        app.buttons["category-reveal-block:Byzantine Musical Symbols"].tap()
        XCTAssertEqual(app.buttons["browse-category"].value as? String, "U+1D000")
        capture("app-unsupported-category-exemplar")
    }
    func testReducedMotionChooserKeepsFixedFrame() {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        let motion = settings.switches["Reduce Motion"]
        if !motion.exists {
            let accessibility = settings.buttons["Accessibility"]
            for _ in 0..<6 where !accessibility.isHittable { settings.swipeUp() }
            XCTAssertTrue(accessibility.waitForExistence(timeout: 5), settings.debugDescription); accessibility.tap()
            let row = settings.buttons["Motion"]
            XCTAssertTrue(row.waitForExistence(timeout: 5), settings.debugDescription); row.tap()
        }
        XCTAssertTrue(motion.waitForExistence(timeout: 5), settings.debugDescription)
        let original = motion.value as? String
        defer {
            app.terminate()
            settings.activate()
            XCTAssertTrue(wait { settings.state == .runningForeground })
            if motion.value as? String != original {
                motion.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            }
            XCTAssertTrue(wait { motion.value as? String == original })
            settings.terminate()
        }
        if original != "1" { motion.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap() }
        XCTAssertTrue(wait { motion.value as? String == "1" }, settings.debugDescription)
        let receipt = XCTAttachment(string: "Actual Settings Reduce Motion=\(motion.value ?? "nil"); original=\(original ?? "nil")"); receipt.name = "reduce-motion-settings"; receipt.lifetime = .keepAlways; add(receipt)
        launch()
        let toggle = app.buttons["browse-category"], before = toggle.frame
        choose("set:Emojis", matching: "Emoji")
        XCTAssertEqual(toggle.frame, before)
        toggle.tap()
        XCTAssertTrue(app.buttons["category-reveal-set:Emojis"].isHittable)
        capture("app-reduce-motion-chooser")
    }
    func testEnlargedTextChooserAndPinnedHeading() {
        launch(); choose("unichar:Category-Pictographs", matching: "Pictographs")
        let table = app.tables["glyph-results"]
        drag(table, from: 0.7, to: 0.43)
        let header = app.otherElements["browse-header-unichar:Category-Pictographs"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(inkRange(header.frame), 70)
        XCTAssertEqual(app.buttons["browse-category"].frame.width, 104, accuracy: 1)
        capture("app-enlarged-text-heading")
        app.buttons["browse-category"].tap()
        let list = app.tables["category-header-list"]
        let selected = app.buttons["category-reveal-unichar:Category-Pictographs"]
        XCTAssertTrue(selected.waitForExistence(timeout: 5) && selected.isHittable)
        XCTAssertTrue(list.frame.contains(selected.frame), "The current category fits the scrollable chooser")
        capture("app-enlarged-text-chooser")
        selected.tap()
        let search = app.textFields["glyph-search"]
        search.tap(); search.typeText("hea")
        let searchHeader = app.otherElements["browse-search-header"].firstMatch
        XCTAssertTrue(searchHeader.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(searchHeader.frame.height, UIFont.preferredFont(forTextStyle: .subheadline).lineHeight + 8)
        capture("app-enlarged-text-search")
    }
    private func launch() {
        app.launchArguments = Self.bundleID == "com.clozach.amaanah.alerts" ? ["--show-unimagic"] : []
        app.launch()
        if app.buttons["Continue"].waitForExistence(timeout: 1) { app.buttons["Continue"].tap() }
        let table = app.tables["glyph-results"]
        XCTAssertTrue(table.waitForExistence(timeout: 10))
        if app.keyboards.count > 0 { drag(table, from: 0.7, to: 0.5) }
    }
    private func choose(_ id: String, matching title: String) {
        app.buttons["browse-category"].tap()
        let filter = app.textFields["glyph-search"]
        XCTAssertTrue(app.tables["category-header-list"].waitForExistence(timeout: 5))
        if app.buttons["Clear search"].exists { app.buttons["Clear search"].tap() }
        filter.tap(); filter.typeText(title + "\n")
        let row = app.buttons["category-reveal-" + id]
        XCTAssertTrue(row.waitForExistence(timeout: 5) && row.isHittable, app.debugDescription)
        if row.value as? String == "Hidden" { app.buttons["category-enabled-" + id].tap() }
        row.tap()
        XCTAssertTrue(wait { !self.app.tables["category-header-list"].exists })
    }
    private func drag(_ table: XCUIElement, from: CGFloat, to: CGFloat) {
        table.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: from)).press(forDuration: 0.05, thenDragTo: table.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: to)))
    }
    private func wait(_ predicate: @escaping () -> Bool) -> Bool {
        XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in predicate() }, object: nil)], timeout: 10) == .completed
    }
    private func inkRange(_ frame: CGRect) -> Int {
        let shot = app.screenshot().image
        let scale = CGFloat(shot.cgImage?.width ?? 0) / app.frame.width
        guard let image = shot.cgImage?.cropping(to: CGRect(x: frame.minX * scale, y: frame.minY * scale, width: frame.width * scale, height: frame.height * scale)) else { return 0 }
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        pixels.withUnsafeMutableBytes { bytes in
            let context = CGContext(data: bytes.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        let values = stride(from: 0, to: pixels.count, by: 4).map { (Int(pixels[$0]) + Int(pixels[$0 + 1]) + Int(pixels[$0 + 2])) / 3 }
        return (values.max() ?? 0) - (values.min() ?? 0)
    }
    private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: app.screenshot()); image.name = name; image.lifetime = .keepAlways; add(image)
        let ax = XCTAttachment(string: "app=\(app.frame), table=\(app.tables["glyph-results"].frame), floater=\(app.buttons["browse-category"].frame)\n" + app.debugDescription)
        ax.name = name + "-geometry"; ax.lifetime = .keepAlways; add(ax)
    }
}
