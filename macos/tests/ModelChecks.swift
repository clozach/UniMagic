import AppKit
import Foundation

@main struct ModelChecks {
  @MainActor static var diagnostics: () -> String = { "before model initialization" }
  @MainActor static func check(
    _ condition: @autoclosure () -> Bool, _ message: String = "assertion",
    file: StaticString = #fileID, line: UInt = #line
  ) {
    guard condition() else {
      FileHandle.standardError.write(
        Data("ModelChecks failed at \(file):\(line): \(message); \(diagnostics())\n".utf8))
      Darwin.exit(1)
    }
  }

  @MainActor static func wait(_ description: String, _ ready: () -> Bool) async {
    for _ in 0..<300 {
      if ready() { return }
      try? await Task.sleep(for: .milliseconds(20))
    }
    check(false, "Timed out: " + description)
  }

  @MainActor static func checkKeeperResults() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let future = (now.timeIntervalSince1970 + 3600) * 1000
    let expired = (now.timeIntervalSince1970 - 3600) * 1000
    func read(_ object: [String: Any], finishedSuccessfully: Bool = true) -> KeeperCommandResult {
      interpretKeeperResult(
        try! JSONSerialization.data(withJSONObject: object),
        finishedSuccessfully: finishedSuccessfully, now: now)
    }

    let healthy: [String: Any] = ["kind": "healthy", "expiresAt": future]
    check(read(healthy).message.contains("Signing remains valid"))
    check(!read(healthy, finishedSuccessfully: false).succeeded)
    check(!read(["kind": "healthy", "expiresAt": expired]).succeeded)
    check(!read(["kind": "healthy", "expiresAt": now.timeIntervalSince1970 * 1000]).succeeded)
    check(!read(["kind": "healthy", "expiresAt": true]).succeeded)

    let url = "file:///UniMagic.app"
    let release: [String: Any] = ["expiresAt": future, "installedURL": url]
    let verification: [String: Any] = ["verifiedAt": now.timeIntervalSince1970 * 1000, "installedURL": url]
    let renewed: [String: Any] = [
      "kind": "renewed", "release": release, "verification": verification, "receipt": "/tmp/receipt.json",
    ]
    check(read(renewed).succeeded)
    check(!read(renewed, finishedSuccessfully: false).succeeded)
    check(!read(["kind": "renewed", "release": release, "verification": verification]).succeeded)
    check(!read(["kind": "renewed", "release": release, "receipt": "/tmp/receipt.json"]).succeeded)
    var inconsistent = renewed
    inconsistent["release"] = ["expiresAt": future, "installedURL": "file:///Other.app"]
    check(!read(inconsistent).succeeded)
    inconsistent["release"] = ["expiresAt": expired, "installedURL": url]
    check(!read(inconsistent).succeeded)

    check(!read(["kind": "needs_auth", "release": release]).succeeded,
          "Retained release metadata must never turn a failure into renewal success")
    let failure = read(["kind": "needs_auth", "error": "Sign in to Xcode."], finishedSuccessfully: false)
    check(!failure.succeeded && failure.message == "Sign in to Xcode.")
  }

  @MainActor static func checkPublishButton() {
    // The button is drawn over white, in sRGB, so each pixel can be compared with the colour asked for.
    func ink(_ button: PublishNSButton, at fraction: CGFloat) -> [CGFloat] {
      button.frame = NSRect(origin: .zero, size: button.intrinsicContentSize)
      let picture = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(button.bounds.width), pixelsHigh: Int(button.bounds.height),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .calibratedRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!.retagging(with: .sRGB)!
      NSGraphicsContext.saveGraphicsState()
      NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
      NSColor.white.setFill()
      button.bounds.fill()
      button.draw(button.bounds)
      NSGraphicsContext.restoreGraphicsState()
      var pixel = [Int](repeating: 0, count: 4)
      picture.getPixel(&pixel, atX: Int(CGFloat(picture.pixelsWide - 1) * fraction), y: 2)  // above the words
      return pixel.prefix(3).map { CGFloat($0) / 255 }
    }
    func isPink(_ pixel: [CGFloat], alpha: CGFloat = 1) -> Bool {
      zip(pixel, [0.84, 0.05, 0.40]).allSatisfy { abs($0 - ($1 * alpha + 1 - alpha)) < 0.03 }
    }
    let button = PublishNSButton()
    check(button.isHidden && !button.isEnabled, "Publish must start hidden")
    button.apply(PublishState.hidden.presentation)
    check(button.isHidden && !button.isEnabled, "A copy that does not publish shows no Publish button")
    check(SettingsFixture.publish(nil) == nil && ReleaseSettings().publishOverride == nil,
          "No stand-in presentation without the fixture asking for one")

    let difference = PublishDifference(latestVersion: "1.0.21", detail: "Changed.", nextVersion: "1.0.22")
    button.apply(PublishState.different(difference).presentation)
    check(!button.isHidden && button.isEnabled && button.name == "Publish 1.0.22…",
          "The label is the name alone, without its shortcut")
    check(button.title.isEmpty && button.toolTip?.hasSuffix("(⇧⌘P)") == true, "The shortcut belongs in the tip")
    check(button.keyEquivalent == "p" && button.keyEquivalentModifierMask == [.command, .shift])
    check(button.intrinsicContentSize.height == 22
            && button.intrinsicContentSize.width == PublishNSButton.width(of: "Publish 1.0.22…"))
    check(isPink(ink(button, at: 0.3)) && isPink(ink(button, at: 0.9)),
          "A release on offer is bright pink, not \(ink(button, at: 0.3))")

    var preparing = PublishState.preparing(difference).presentation
    preparing.progress = 0.42
    button.apply(preparing)
    check(!button.isEnabled && button.accessibilityValue() as? String == "42 percent",
          "A release being prepared is busy and says how far it is")
    check(isPink(ink(button, at: 0.3)) && isPink(ink(button, at: 0.9), alpha: 0.55),
          "The fill runs left to right: full pink behind, lighter pink ahead")

    button.apply(PublishState.unknown("Offline.").presentation)
    check(button.name == "Check release" && !isPink(ink(button, at: 0.3)), "An unknown state is quiet grey")
    let candidate = PublishCandidate(
      id: "", version: "1.0.22", fingerprint: "", archiveSHA256: "", changes: "", previousVersion: "1.0.21")
    let long = PublishDifference(latestVersion: "0", detail: "", nextVersion: PublishDifference.longestVersion)
    for state: PublishState in [
      .checking, .rebuildRequired(""), .rebuildable(""), .rebuilding, .different(long), .preparing(long),
      .ready(candidate, long), .publishing(candidate, long), .verifying(candidate, long), .failed("", long),
    ] {
      button.apply(state.presentation)
      check(button.intrinsicContentSize.width <= PublishNSButton.widestWidth,
            "\(button.name) is wider than the corner reserved for it")
    }
  }

  @MainActor static func main() async {
    checkKeeperResults()
    _ = NSApplication.shared
    checkPublishButton()
    let initialChanges = NSPasteboard.general.changeCount
    let destination = DesktopPaste()
    destination.begin()
    destination.perform(text: "👋", keepOpen: false, observedPID: nil) { _ in check(false) }
    destination.perform(text: "𒅲", keepOpen: true, observedPID: nil) { _ in check(false) }
    let board = NSPasteboard(name: .init("UniMagic-fixture-\(ProcessInfo.processInfo.processIdentifier)"))
    check(board.string(forType: .string) == "𒅲" && NSPasteboard.general.changeCount == initialChanges,
          "The isolated fixture must keep both paste modes off the system clipboard")
    let model = SettingsModel()
    await model.refreshCategories()
    check(!model.categories.isEmpty, "Desktop categories did not load")
    guard let category = model.categories.first(where: { $0.id == "set:Emojis" }) else { Darwin.exit(1) }
    model.toggle(category)
    await wait("category write") { model.categories.first(where: { $0.id == category.id })?.enabled == !category.enabled }
    let preferencesURL = URL(
      fileURLWithPath: ProcessInfo.processInfo.environment["UNIMAGIC_LIBRARY"]!
    ).appendingPathComponent("personalization-v1.json")
    var preferences =
      try! JSONSerialization.jsonObject(with: Data(contentsOf: preferencesURL)) as! [String: Any]
    var browsePreferences = preferences["browsePreferences"] as! [String: Any]
    var visibility = browsePreferences["categoryVisibility"] as! [String: Any]
    visibility["set:Emojis"] = false
    browsePreferences["categoryVisibility"] = visibility
    preferences["browsePreferences"] = browsePreferences
    try! JSONSerialization.data(withJSONObject: preferences).write(
      to: preferencesURL, options: .atomic)
    await model.refreshCategories()
    check(
      model.categories.first(where: { $0.id == "set:Emojis" })?.enabled == false,
      "Fresh presentation did not read external category visibility")
    let phone = PhoneSigningService()
    phone.renewIfDue()
    phone.renewIfDue()
    await wait("serial signing renewal") { phone.operation == .idle }
    check(phone.message.contains("Signing remains valid"))
    let callsURL = URL(fileURLWithPath: ProcessInfo.processInfo.environment["UNIMAGIC_LIBRARY"]!)
      .appendingPathComponent("calls.jsonl")
    let first = try! String(contentsOf: callsURL, encoding: .utf8).split(separator: "\n").map {
      try! JSONSerialization.jsonObject(with: Data($0.utf8)) as! [String: Any]
    }
    check(
      first.count == 1 && first[0]["command"] as? String == "renew"
        && first[0]["forced"] as? Bool == false,
      "The Mac asks the helper only to renew signing")
    phone.renewIfDue()
    await wait("early signing renewal") { phone.operation == .idle }
    let early = try! String(contentsOf: callsURL, encoding: .utf8).split(separator: "\n")
    check(early.count == 1, "Healthy renewal repeated before its six-hour cadence")
    phone.renewIfDue(now: Date().addingTimeInterval(6 * 3600 + 1))
    await wait("due signing renewal") { phone.operation == .idle }
    let due = try! String(contentsOf: callsURL, encoding: .utf8).split(separator: "\n")
    check(due.count == 2, "Renewal did not run again after six hours")
    print(
      "Native settings checks passed: category visibility, external store refresh, serialized signing renewal, its six-hour cadence and result validation, and the Publish button's states, colours, label and reserved width."
    )
  }
}
