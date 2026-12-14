import AppKit

@MainActor func captureSettingsFixture(_ window: NSWindow) {
  let environment = ProcessInfo.processInfo.environment
  guard environment["UNIMAGIC_FIXTURE"] == "1", let path = environment["UNIMAGIC_CAPTURE"] else { return }
  if let appearance = environment["UNIMAGIC_APPEARANCE"] {
    NSApp.appearance = NSAppearance(named: appearance == "dark" ? .darkAqua : .aqua)
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
    guard environment["UNIMAGIC_CHECK_TABS"] == "1" else { return captureFixture(window: window, path: path) }
    checkTabsAndKeys(window) { captureFixture(window: window, path: path) }
  }
}

/// Real presses, one after another, each given time to land. The window opens on General.
@MainActor private func checkTabsAndKeys(_ window: NSWindow, then finish: @escaping @MainActor () -> Void) {
  func searchField() -> NSTextField? {
    window.contentView.flatMap { descendants(of: $0).compactMap { $0 as? NSTextField }.first }
  }
  func key(_ characters: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags = .command) -> Bool {
    NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
      windowNumber: window.windowNumber, context: nil, characters: characters,
      charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code
    ).map { window.performKeyEquivalent(with: $0) } ?? false
  }
  let steps: [(String, @MainActor () -> Void, @MainActor () -> Bool)] = [
    ("a press on the Categories tab, in the title-bar strip, opens it", {
      let spot = NSPoint(x: SettingsView.size.width / 2 - 52, y: window.frame.height - 26)
      for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        NSEvent.mouseEvent(
          with: kind, location: spot, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
          windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ).map(window.sendEvent)
      }
    }, { searchField() != nil }),
    ("⌘2 opens General", { _ = key("2", 19) }, { searchField() == nil }),
    ("⌘F opens Categories with the caret in its search field", { _ = key("f", 3) },
     { searchField() != nil && window.firstResponder is NSText }),
    ("⌘1 keeps Categories", { _ = key("1", 18) }, { searchField() != nil }),
    ("Esc closes the window", { _ = key("\u{1b}", 53, []) }, { !window.isVisible }),
  ]
  func run(_ index: Int) {
    guard index < steps.count else {
      window.makeKeyAndOrderFront(nil)
      return finish()
    }
    steps[index].1()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
      guard steps[index].2() else {
        FileHandle.standardError.write(Data("Settings key check failed: \(steps[index].0).\n".utf8))
        Darwin.exit(1)
      }
      run(index + 1)
    }
  }
  run(0)
}
@MainActor private func captureFixture(window: NSWindow, path: String) {
  let target = NSApp.keyWindow ?? window
  // The picture is of the window's whole frame, so its close button and title bar are in it.
  guard let content = target.contentView, let view = Optional(content.superview ?? content),
    let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)
  else { Darwin.exit(1) }
  view.cacheDisplay(in: view.bounds, to: bitmap)
  if let expectation = ProcessInfo.processInfo.environment["UNIMAGIC_CHECK_PUBLISH"],
    let failure = publishCornerFailure(expectation, in: target, frame: view, bitmap: bitmap)
  {
    FileHandle.standardError.write(Data("Publish corner check failed: \(failure)\n".utf8))
    Darwin.exit(1)
  }
  do {
    guard let data = bitmap.representation(using: .png, properties: [:]) else { Darwin.exit(1) }
    try data.write(to: URL(fileURLWithPath: path))
    Darwin.exit(0)
  } catch {
    FileHandle.standardError.write(Data("Fixture capture could not be saved.\n".utf8))
    Darwin.exit(1)
  }
}

private func descendants(of view: NSView) -> [NSView] { view.subviews.flatMap { [$0] + descendants(of: $0) } }

/// "hidden": no Publish button shows. "bright": it shows pink, alone in the window's top-right
/// corner, a click there reaches it, and no control sits above it or to its right.
@MainActor private func publishCornerFailure(
  _ expectation: String, in window: NSWindow, frame: NSView, bitmap: NSBitmapImageRep
) -> String? {
  let all = descendants(of: frame)
  let button = all.compactMap { $0 as? PublishNSButton }.first
  // ⇧⌘P must press the button exactly when it shows and can be pressed. In a fixture the press reaches a
  // controller that does not publish, so nothing starts.
  let chord = NSEvent.keyEvent(
    with: .keyDown, location: .zero, modifierFlags: [.command, .shift],
    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
    characters: "P", charactersIgnoringModifiers: "p", isARepeat: false, keyCode: 35)
  let pressed = chord.map { window.performKeyEquivalent(with: $0) } ?? false
  if expectation == "hidden" {
    if pressed { return "⇧⌘P pressed something in a copy that does not publish" }
    return button.map { $0.isHidden ? nil : "the button shows in a copy that does not publish" } ?? nil
  }
  guard let button, !button.isHidden else { return "the button is missing or hidden" }
  guard pressed == button.isEnabled else { return "⇧⌘P \(pressed ? "pressed" : "did not press") the button" }
  let box = button.convert(button.bounds, to: nil), size = window.frame.size
  let right = size.width - box.maxX, top = size.height - box.maxY
  guard abs(right - SettingsMetric.separate) <= 0.5 else { return "it ends \(right) pt from the right edge" }
  guard top >= 10, top <= SettingsMetric.separate else { return "it starts \(top) pt below the top edge" }
  guard abs(box.height - PublishNSButton.height) <= 0.5, box.width <= PublishNSButton.widestWidth + 0.5 else {
    return "its size is \(box.size)"
  }
  guard frame.hitTest(NSPoint(x: box.midX, y: box.midY)) === button else {
    return "a click on it reaches \(String(describing: frame.hitTest(NSPoint(x: box.midX, y: box.midY))))"
  }
  for other in all where other !== button && other is NSControl && !other.isHiddenOrHasHiddenAncestor {
    let place = other.convert(other.bounds, to: nil)
    if place.minX >= box.maxX || (place.minY >= box.maxY && place.maxX > box.minX) {
      return "\(type(of: other)) sits above it or to its right"
    }
  }
  // The picture holds the display's own colour values, so the pink is compared in that colour space.
  let scale = CGFloat(bitmap.pixelsWide) / frame.bounds.width
  var pixel = [Int](repeating: 0, count: 4)
  bitmap.getPixel(&pixel, atX: Int((box.minX + 3) * scale), y: Int((size.height - box.midY) * scale))
  guard let pink = NSColor(srgbRed: 0.84, green: 0.05, blue: 0.40, alpha: 1).usingColorSpace(bitmap.colorSpace)
  else { return "its pixels could not be read" }
  let wanted = [pink.redComponent, pink.greenComponent, pink.blueComponent]
  guard zip(pixel, wanted).allSatisfy({ abs(CGFloat($0) / 255 - $1) < 0.04 }) else {
    return "it is not pink: \(pixel) in \(bitmap.colorSpace.localizedName ?? "an unnamed colour space")"
  }
  return nil
}
