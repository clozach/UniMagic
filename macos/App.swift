import AppKit
import SwiftUI

@main struct UniMagicMain {
  static func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
  }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
  private var status: NSStatusItem!
  private var settingsWindow: NSWindow?
  private let publishItem = NSMenuItem(title: "", action: #selector(publish), keyEquivalent: "p")
  private let model = SettingsModel()
  private let picker = PickerProcess()
  private lazy var shortcut = InvocationShortcut { [weak self] in self?.picker.send("invoke") }

  func applicationDidFinishLaunching(_ notification: Notification) {
    picker.reportCopy = { message in
      let alert = NSAlert()
      alert.messageText = "Glyph copied"
      alert.informativeText = message
      alert.runModal()
    }
    picker.openSettings = { [weak self] in self?.settings() }
    picker.onError = { message in
      let alert = NSAlert()
      alert.messageText = "UniMagic Picker could not open"
      alert.informativeText = message
      alert.runModal()
    }
    status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    status.button?.title = "✦"
    let menu = NSMenu()
    menu.addItem(withTitle: "Open UniMagic", action: #selector(show), keyEquivalent: "")
    menu.addItem(withTitle: "Settings…", action: #selector(settings), keyEquivalent: ",")
    publishItem.keyEquivalentModifierMask = [.command, .shift]
    publishItem.isHidden = true
    menu.addItem(publishItem)
    menu.addItem(.separator())
    menu.addItem(withTitle: "Quit UniMagic", action: #selector(quit), keyEquivalent: "q")
    for item in menu.items { item.target = self }
    status.menu = menu
    model.release.publisher.observe(owner: self) { [weak self] _ in self?.syncPublishItem() }
    let main = NSMenu()
    let edit = NSMenu(title: "Edit")
    for (title, action, key) in [("Undo", "undo:", "z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
                                 ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] {
      edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
    }
    main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
    NSApp.mainMenu = main
    if ProcessInfo.processInfo.environment["UNIMAGIC_FIXTURE"] != "1" { shortcut.start() }
    if ProcessInfo.processInfo.environment["UNIMAGIC_CAPTURE_SETTINGS"] == "1" { settings() }
    else if LoginItem.openedThisLaunch { picker.prepare() }
    else if settingsWindow?.isVisible != true { show() }
  }

  func application(_ application: NSApplication, open urls: [URL]) {
    for url in urls where url.scheme == "unimagic" {
      if url.host == "settings" { settings() } else { show() }
    }
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    show()
    return false
  }
  func applicationWillTerminate(_ notification: Notification) {
    shortcut.stop()
    picker.stop()
  }
  @objc private func show() {
    settingsWindow?.orderOut(nil)
    picker.send("show")
  }
  @objc private func settings() {
    picker.send("hide")
    if settingsWindow == nil { settingsWindow = makeSettingsWindow() }
    Task { await model.refreshCategories() }
    model.release.publisher.refresh()
    model.loginItem.refresh()
    NSApp.activate(ignoringOtherApps: true)
    settingsWindow?.makeKeyAndOrderFront(nil)
    if let settingsWindow, !(settingsWindow.firstResponder is NSText) { settingsWindow.makeFirstResponder(nil) }
    if let settingsWindow { captureSettingsFixture(settingsWindow) }
  }
  /// The content fills the whole window, so the header row shares the title bar's height
  /// and Publish sits alone in the window's top-right corner.
  private func makeSettingsWindow() -> NSWindow {
    let window = NSWindow(
      contentRect: NSRect(origin: .zero, size: SettingsView.size),
      styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
    window.title = "UniMagic Settings"
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    let toolbar = NSToolbar(identifier: "UniMagicSettings")
    toolbar.showsBaselineSeparator = false
    window.toolbar = toolbar
    window.toolbarStyle = .unified
    window.backgroundColor = SettingsPalette.paperColor
    window.isReleasedWhenClosed = false
    for kind in [NSWindow.ButtonType.miniaturizeButton, .zoomButton] {
      window.standardWindowButton(kind)?.isHidden = true
    }
    window.layoutIfNeeded()
    // The close button is centred in the title bar, so the header row is twice its distance from the top.
    let close = window.standardWindowButton(.closeButton).map { $0.convert($0.bounds, to: nil) }
    let root = SettingsView(
      model: model, barHeight: close.map { 2 * (window.frame.height - $0.midY) } ?? 52,
      barLeading: close.map { $0.maxX + SettingsMetric.inset } ?? SettingsMetric.separate
    ) { [weak self] in self?.settingsWindow?.orderOut(nil) }
    let host = NSHostingController(rootView: root)
    host.sizingOptions = []
    window.contentViewController = host
    window.setFrame(NSRect(origin: window.frame.origin, size: SettingsView.size), display: false)
    window.center()
    return window
  }
  private func syncPublishItem() {
    let shown = model.release.publishPresentation
    publishItem.isHidden = !shown.isVisible
    publishItem.title = PublishNSButton.name(of: shown.title)
    publishItem.toolTip = shown.help
  }
  func validateMenuItem(_ item: NSMenuItem) -> Bool {
    item !== publishItem || model.release.publishPresentation.isEnabled
  }
  @objc private func publish() {
    settings()
    model.release.publisher.performAction(presenting: settingsWindow)
  }
  @objc private func quit() { NSApp.terminate(nil) }
}
