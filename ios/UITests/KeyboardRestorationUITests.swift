import XCTest
import Vision

final class KeyboardRestorationUITests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.clozach.unimagic")
    override func setUp() { continueAfterFailure = false }

    func testCaptureKeyboardBaseline() {
        enableKeyboard()
        openKeyboard()
        capture("keyboard-browse-before")
        app.buttons["keyboard-search"].tap()
        for letter in ["h", "e", "a"] { app.buttons[letter].tap() }
        XCTAssertTrue(app.buttons["glyph-2764"].waitForExistence(timeout: 10), app.debugDescription)
        capture("keyboard-search-before")
    }
    func testFixedRailAndExactSearchInsertion() {
        enableKeyboard(); openKeyboard()
        let browse = app.buttons["keyboard-browse"], search = app.buttons["keyboard-search"]
        XCTAssertTrue(browse.waitForExistence(timeout: 5), app.debugDescription)
        let browseFrame = browse.frame, searchFrame = search.frame
        let field = app.descendants(matching: .any)["new-collection-name"].firstMatch
        let original = field.value as? String
        let snapshotStart = Date(), snapshot = app.debugDescription
        let receipt = XCTAttachment(string: "snapshotSeconds=\(Date().timeIntervalSince(snapshotStart))\n" + snapshot)
        receipt.name = "keyboard-accessibility-viewport"; receipt.lifetime = .keepAlways; add(receipt)
        capture("keyboard-browse-after")
        let emojis = app.buttons["category-set:Emojis"], spaces = app.buttons["category-set:Spaces"]
        if emojis.isHittable && spaces.isHittable {
            let before = emojis.frame; spaces.tap()
            XCTAssertEqual(emojis.frame, before, "Category target keeps its full size when selection changes")
            emojis.tap()
        }
        search.tap()
        for letter in ["h", "e", "a"] { app.buttons[letter].tap() }
        let results = app.scrollViews["glyph-results"].firstMatch
        let heart = results.buttons["glyph-2764"].firstMatch
        XCTAssertTrue(heart.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertEqual(field.value as? String, original, "Query keys leave the source document unchanged")
        XCTAssertEqual(browse.frame, browseFrame); XCTAssertEqual(search.frame, searchFrame)
        app.buttons["Delete search letter"].tap()
        XCTAssertEqual(field.value as? String, original)
        app.buttons["keyboard-clear-search"].tap()
        for letter in Array("polar bear").map(String.init) { app.buttons[letter == " " ? "Space" : letter].tap() }
        let bear = results.buttons["glyph-1F43B 200D 2744"].firstMatch
        XCTAssertTrue(bear.waitForExistence(timeout: 10), app.debugDescription); bear.tap()
        XCTAssertEqual((field.value as? String ?? "").unicodeScalars.map(\.value), [0x1F43B, 0x200D, 0x2744, 0xFE0F], "Exact ZWJ insertion")
        capture("keyboard-search-after")
        browse.tap()
        XCTAssertFalse(app.buttons["Space"].exists)
        XCTAssertEqual(browse.frame, browseFrame); XCTAssertEqual(search.frame, searchFrame)
        XCTAssertTrue(app.buttons.matching(identifier: "Details mode").allElementsBoundByIndex.filter(\.isHittable).isEmpty)
    }
    /// The extension's remote view can be absent from the host sheet's AX tree on iOS 27.
    /// Use real query-key touches and read back the receiving document.
    func testMixedKeyboardSearchInCollectionNameField() {
        enableKeyboard()
        openKeyboard(verifyDisplay: true)
        let field = app.textFields["new-collection-name"]
        let original = field.value as? String
        let search = screenPoint(x: inputBounds.minX + 24, y: inputBounds.minY + 100)
        search.tap()
        XCTAssertTrue(keyboardShows("Search characters"))
        typeQueryKeys("emoji")
        capture("keyboard-mixed-emoji")
        screenPoint(x: inputBounds.midX, y: inputBounds.minY + 85).tap()
        XCTAssertTrue(keyboardShows("Hold for details"))
        XCTAssertTrue(keyboardShows("Emoji"))
        XCTAssertEqual(field.value as? String, original, "Opening a category leaves the document alone")
        search.tap()
        typeQueryKeys("polar bear")
        XCTAssertTrue(keyboardShows("polar bear"))
        screenPoint(x: inputBounds.minX + 82, y: inputBounds.minY + 87).tap()
        XCTAssertEqual((field.value as? String ?? "").unicodeScalars.map(\.value), [0x1F43B, 0x200D, 0x2744, 0xFE0F])
        screenPoint(x: inputBounds.maxX - 22, y: inputBounds.minY + 39).tap()
        XCTAssertTrue(keyboardShows("Search characters"))
    }

    func testKeyboardDrawsGlyphsAppleFontsLack() {
        enableKeyboard()
        openKeyboard(verifyDisplay: true)
        let search = screenPoint(x: inputBounds.minX + 24, y: inputBounds.minY + 100)
        search.tap()
        XCTAssertTrue(keyboardShows("Search characters"))
        for query in ["egyptian", "signwriting", "znamenny", "tangut"] {
            typeQueryKeys(query)
            XCTAssertTrue(keyboardShows(query))
            for appearance in [XCUIDevice.Appearance.light, .dark] {
                XCUIDevice.shared.appearance = appearance
                Thread.sleep(forTimeInterval: 1.2)
                capture("fonts-keyboard-" + query + (appearance == .light ? "-light" : "-dark"))
            }
            let low = screenPoint(x: inputBounds.midX, y: inputBounds.minY + 110)
            let high = screenPoint(x: inputBounds.midX, y: inputBounds.minY - 260)
            for _ in 0..<8 { low.press(forDuration: 0.02, thenDragTo: high, withVelocity: .fast, thenHoldForDuration: 0) }
            screenPoint(x: inputBounds.maxX - 22, y: inputBounds.minY + 39).tap()
        }
    }

    func testKeyboardUsesAppSelectionBoxSetting() throws {
        enableKeyboard()
        let appHeaders = app.buttons["category-settings"]
        let setting = app.switches["show-selection-boxes"].firstMatch
        var previous: Data?
        var originallyOff = false
        defer {
            if originallyOff {
                app.launch()
                appHeaders.tap()
                setBoxSwitch(setting, enabled: false)
            }
        }
        for enabled in [false, true] {
            app.launch()
            XCTAssertTrue(appHeaders.waitForExistence(timeout: 6))
            appHeaders.tap()
            XCTAssertTrue(setting.waitForExistence(timeout: 4))
            if previous == nil { originallyOff = setting.value as? String == "0" }
            setBoxSwitch(setting, enabled: enabled)

            openKeyboard(verifyDisplay: true)
            categoryPoint(2).tap()
            XCTAssertTrue(keyboardShows("Emoji"))
            let tile = screenPoint(x: inputBounds.minX + 74, y: inputBounds.minY + 88)
            let screen = XCUIScreen.main.screenshot().image
            let image = try XCTUnwrap(screen.cgImage)
            let scale = CGFloat(image.width) / app.frame.width
            let row = CGRect(x: inputBounds.minX + 55, y: inputBounds.minY + 65,
                             width: inputBounds.width - 70, height: 44)
            let crop = try XCTUnwrap(image.cropping(to: row.applying(.init(scaleX: scale, y: scale)).integral))
            let pixels = try XCTUnwrap(UIImage(cgImage: crop).pngData())
            if let previous { XCTAssertNotEqual(previous, pixels, "The keyboard must redraw the glyphs with their boxes") }
            previous = pixels
            capture(enabled ? "keyboard-on" : "keyboard-off")
            tile.tap()
            let field = app.textFields["new-collection-name"]
            XCTAssertEqual(field.value as? String, "😀")
            screenPoint(x: inputBounds.minX + 24, y: inputBounds.minY + 100).tap()
            typeQueryKeys("polar bear")
            XCTAssertTrue(keyboardShows("polar bear"))
            capture(enabled ? "keyboard-search-on" : "keyboard-search-off")
            screenPoint(x: inputBounds.minX + 82, y: inputBounds.minY + 87).tap()
            XCTAssertEqual(field.value as? String, "😀🐻‍❄️")
        }
    }

    private func setBoxSwitch(_ setting: XCUIElement, enabled: Bool) {
        let value = enabled ? "1" : "0"
        guard setting.value as? String != value else { return }
        setting.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: setting)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed)
    }

    private func typeQueryKeys(_ text: String) {
        let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        for letter in text {
            if letter == " " {
                screenPoint(x: inputBounds.minX + 145, y: inputBounds.maxY - 98).tap()
                continue
            }
            let row = rows.firstIndex(where: { $0.contains(letter) })!
            let letters = Array(rows[row])
            let column = letters.firstIndex(of: letter)!
            let x = inputBounds.minX + 49 + (CGFloat(column) + 0.5) * (inputBounds.width - 53) / CGFloat(letters.count)
            screenPoint(x: x, y: inputBounds.maxY - 218 + CGFloat(row) * 40).tap()
        }
    }

    func testKeyboardTransformers() {
        enableKeyboard()
        openKeyboard(verifyDisplay: true)
        func capturePair(_ name: String) {
            for appearance in [XCUIDevice.Appearance.light, .dark] {
                XCUIDevice.shared.appearance = appearance
                Thread.sleep(forTimeInterval: 1.2)
                capture(name + (appearance == .light ? "-light" : "-dark"))
            }
        }
        capturePair("rail-after")
        let field = app.textFields["new-collection-name"]
        field.typeText("Dawn")
        XCTAssertEqual(field.value as? String, "Dawn")
        let rail = app.buttons["keyboard-transformers"]
        if rail.exists { rail.tap() } else { screenPoint(x: inputBounds.minX + 22, y: inputBounds.minY + 130).tap() }
        XCTAssertTrue(keyboardShows("Search transformers"))
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = appearance
            Thread.sleep(forTimeInterval: 1.2)
            let palette = appearance == .light ? "light" : "dark"
            XCTAssertTrue(keyboardShows("Downcase"))
            capture("transformers-keyboard-" + palette)
            typeQueryKeys("up")
            XCTAssertTrue(keyboardShows("Upcase"))
            XCTAssertEqual(field.value as? String, "Dawn")
            capture("transformers-keyboard-search-" + palette)
            screenPoint(x: inputBounds.maxX - 22, y: inputBounds.minY + 39).tap()
        }
        func firstResult() { screenPoint(x: inputBounds.minX + 85, y: inputBounds.minY + 85).tap() }
        firstResult()
        XCTAssertTrue(keyboardShows("Select text"))
        XCTAssertEqual(field.value as? String, "Dawn")
        let word = field.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 20, dy: field.frame.height / 2))
        word.doubleTap()
        firstResult()
        XCTAssertEqual(field.value as? String, "DAWN")
        capturePair("transformers-keyboard-upcase")
        word.doubleTap()
        typeQueryKeys("down")
        XCTAssertTrue(keyboardShows("Downcase"))
        firstResult()
        XCTAssertEqual(field.value as? String, "dawn")
        capturePair("transformers-keyboard-downcase")
    }

    func testContinuousBrowseAndHold() {
        enableKeyboard(); openKeyboard(verifyDisplay: true)
        let field = app.descendants(matching: .any)["new-collection-name"].firstMatch
        for (index, name) in ["Recents", "by Frequency of Use", "Emoji"].enumerated() {
            categoryPoint(index).tap()
            XCTAssertTrue(keyboardShows(name), "Expected " + name)
        }
        capture("keyboard-emoji")
        let before = field.value as? String ?? ""
        let tile = screenPoint(x: inputBounds.minX + 74, y: inputBounds.minY + 88)
        tile.tap()
        let once = field.value as? String ?? ""
        XCTAssertEqual(once, before + "😀")
        categoryPoint(0).tap()
        XCTAssertTrue(keyboardShows("Recents"))
        tile.tap()
        XCTAssertEqual(field.value as? String, once + "😀")
        let globe = app.buttons.matching(NSPredicate(format: "label == %@", "Next keyboard")).firstMatch
        let dial = screenPoint(x: inputBounds.maxX - 22, y: globe.frame.minY - 72)
        dial.tap()
        let knob = screenPoint(x: inputBounds.minX + 78, y: inputBounds.minY + 54)
        let higherValue = screenPoint(x: inputBounds.midX + 35, y: inputBounds.minY + 54)
        let lowerValue = screenPoint(x: inputBounds.minX + 58, y: inputBounds.minY + 54)
        knob.press(forDuration: 0.05, thenDragTo: higherValue, withVelocity: .slow, thenHoldForDuration: 0.12)
        XCTAssertTrue(keyboardShows("All"))
        capture("keyboard-history-lines")
        knob.press(forDuration: 0.05, thenDragTo: lowerValue, withVelocity: .slow, thenHoldForDuration: 0.12)
        capture("keyboard-history-one-line")
        knob.press(forDuration: 0.05, thenDragTo: higherValue, withVelocity: .slow, thenHoldForDuration: 0.12)
        dial.tap()
        XCTAssertTrue(keyboardShows("Recents"))
        tile.press(forDuration: 0.7)
        XCTAssertTrue(keyboardShows("Character"))
    }

    private var inputBounds: CGRect {
        app.otherElements["inputView"].firstMatch.frame
    }

    private func categoryPoint(_ index: Int) -> XCUICoordinate {
        let next = app.buttons.matching(NSPredicate(format: "label == %@", "Next keyboard")).firstMatch
        return screenPoint(x: inputBounds.minX + 70 + CGFloat(index) * 46, y: next.frame.minY - 72)
    }

    private func screenPoint(x: CGFloat, y: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
    }

    private func keyboardShows(_ text: String) -> Bool {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        let screen = XCUIScreen.main
        let bounds = inputBounds, height = app.frame.height
        guard bounds.height > 0, height > 0 else { return false }
        request.regionOfInterest = CGRect(x: 0, y: 0, width: 1, height: min(1, (height - bounds.minY) / height))
        for _ in 0..<4 {
            guard let image = screen.screenshot().image.cgImage else { return false }
            try? VNImageRequestHandler(cgImage: image).perform([request])
            if request.results?.contains(where: { $0.topCandidates(1).first?.string.localizedCaseInsensitiveContains(text) == true }) == true { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return false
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
    private func openKeyboard(verifyDisplay: Bool = false) {
        app.launch()
        XCTAssertTrue(app.buttons["add-to-collection"].waitForExistence(timeout: 10), app.debugDescription)
        app.buttons["add-to-collection"].tap()
        app.buttons["Add to New Collection"].tap()
        let field = app.descendants(matching: .any)["new-collection-name"].firstMatch
        for _ in 0..<6 where !field.isHittable { app.swipeUp() }
        field.tap()
        let search = app.buttons["keyboard-search"]
        let globe = app.buttons.matching(NSPredicate(format: "label == %@", "Next keyboard")).firstMatch
        if search.waitForExistence(timeout: 3) || (verifyDisplay && keyboardShows("Hold for details")) { return }
        for _ in 0..<4 {
            XCTAssertTrue(globe.waitForExistence(timeout: 5), app.debugDescription)
            globe.tap()
            if search.waitForExistence(timeout: verifyDisplay ? 5 : 12) || (verifyDisplay && keyboardShows("Hold for details")) { return }
        }
        XCTFail("The enabled UniMagic keyboard did not appear in the host text field. " + app.debugDescription)
    }
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot()); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}
