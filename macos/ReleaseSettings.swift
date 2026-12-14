import AppKit
import SwiftUI

@MainActor final class ReleaseSettings: ObservableObject {
  let updates: UpdateController
  let publisher: PublishController
  @Published var revision = 0
  /// A stand-in presentation for fixture pictures and checks; nil in every real run.
  @Published var publishOverride: PublishPresentation? = SettingsFixture.publish()
  var publishPresentation: PublishPresentation { publishOverride ?? publisher.presentation }
  let configuration = ReleaseConfiguration(
    productName: "UniMagic", bundleIdentifier: "com.clozach.unimagic.mac",
    archiveBundleName: "UniMagic.app", infoPrefix: "UniMagic", supportFolder: "UniMagic/Updates",
    releasePage: URL(string: "https://github.com/clozach/UniMagic/releases")!,
    publisherToolSuffix: "/tools/publisher.sh", stableArchiveTemplate: "UniMagic-{version}-macOS-arm64.zip")
  init() {
    let fixture = ProcessInfo.processInfo.environment["UNIMAGIC_FIXTURE"] == "1"
    let productionSupport = FileManager.default.urls(
      for: .applicationSupportDirectory, in: .userDomainMask)[
        0
      ].appendingPathComponent("UniMagic/Updates")
    let support =
      fixture
      ? URL(
        fileURLWithPath: ProcessInfo.processInfo.environment["UNIMAGIC_LIBRARY"]
          ?? NSTemporaryDirectory()
      ).appendingPathComponent("Updates") : productionSupport
    updates = UpdateController(
      environment: .live(
        bundle: .main, support: support, configuration: configuration,
        isBusy: {
          !PickerProcess.safeToUpdate || DesktopBridge.hasPendingRequests
            || NSApp.windows.contains { $0.isVisible && $0.isKeyWindow }
        },
        saveBeforeQuit: { PickerProcess.safeToUpdate && !DesktopBridge.hasPendingRequests && !PhoneSigningService.isRunning },
        quit: { NSApp.terminate(nil) }))
    publisher = PublishController(
      environment: fixture
        ? .configured(info: [:], configuration: configuration)
        : .live(bundle: .main, configuration: configuration))
    updates.observe(owner: self) { [weak self] in self?.revision += 1 }
    publisher.observe(owner: self) { [weak self] _ in self?.revision += 1 }
    if ProcessInfo.processInfo.environment["UNIMAGIC_FIXTURE"] != "1" {
      updates.start()
      publisher.start()
    }
  }
  var snapshot: UpdateStatus.Snapshot {
    SettingsFixture.updates() ?? UpdateStatus.Snapshot(
      productName: "UniMagic", version: updates.runningVersion, availability: updates.availability,
      preference: updates.preference, phase: updates.phase, lastUpdate: updates.lastUpdate,
      canGoBack: updates.canGoBack, now: updates.now)
  }
  func perform(_ row: UpdateMenuRow) {
    switch row {
    case .check: Task { await updates.check() }
    case .install: if let error = updates.installNow() { show(error) }
    case .goBack: if let error = updates.goBack() { show(error) }
    case .getRelease: NSWorkspace.shared.open(configuration.releasePage)
    case .whatsNew: if let page = updates.lastUpdate?.page { NSWorkspace.shared.open(page) }
    case .copyReviewPrompt:
      guard case .ready(let staged) = updates.phase else { return }
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(
        UpdateStatus.reviewPrompt(productName: "UniMagic", installed: updates.runningVersion, staged: staged),
        forType: .string)
    default: break
    }
  }
  private func show(_ error: UpdateFailure) {
    let alert = NSAlert()
    alert.messageText = "Update could not finish"
    alert.informativeText = UpdateStatus.message(for: error, productName: "UniMagic")
    alert.runModal()
  }
}
struct ReleaseSettingsView: View {
  @ObservedObject var release: ReleaseSettings
  var body: some View {
    let snapshot = release.snapshot
    let rows = UpdateStatus.rows(snapshot)
    let actions = rows.filter { row in
      switch row {
      case .check, .install, .getRelease, .copyReviewPrompt: return true
      default: return false
      }
    }
    let history = rows.filter { row in
      switch row {
      case .whatsNew, .goBack: return true
      default: return false
      }
    }
    SettingsGroup(title: "Updates") {
      SettingsRow {
        Text(UpdateStatus.line(snapshot)).font(.system(size: 13)).foregroundStyle(SettingsPalette.ink)
          .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
      }
      if case .available = snapshot.availability {
        SettingsHairline()
        SettingsRow {
          Text("Automatic updates").font(.system(size: 13)).foregroundStyle(SettingsPalette.ink)
          InfoMark(
            text:
              "Choose whether UniMagic should check, download, and install verified releases while idle. No update check runs before your choice."
          )
          Spacer()
          Text("Choose one").font(.system(size: 11, weight: .medium)).foregroundStyle(SettingsPalette.accent)
            .opacity(snapshot.preference == .unasked ? 1 : 0).accessibilityHidden(snapshot.preference != .unasked)
          SegmentedChoice(
            options: [
              .init(
                value: UpdatePreference.automatic, title: "Automatic", key: "a", modifiers: [.command, .option],
                help: "Check, download and install verified releases while idle"),
              .init(
                value: UpdatePreference.manual, title: "Manual", key: "m", modifiers: [.command, .option],
                help: "Check only when you ask"),
            ], selection: snapshot.preference == .unasked ? nil : snapshot.preference
          ) { release.updates.choose($0) }
        }
      }
      if !actions.isEmpty {
        SettingsHairline()
        SettingsRow { ForEach(Array(actions.enumerated()), id: \.offset) { _, row in action(row) } }
      }
      if !history.isEmpty {
        SettingsHairline()
        SettingsRow { ForEach(Array(history.enumerated()), id: \.offset) { _, row in action(row) } }
      }
    }
  }
  @ViewBuilder private func action(_ row: UpdateMenuRow) -> some View {
    switch row {
    case .check(let enabled):
      ShortcutButton(title: "Check now", key: "r", help: "Look for a newer version") { release.perform(row) }
        .disabled(!enabled)
    case .install(let title):
      Button(title) { release.perform(row) }.buttonStyle(QuietButtonStyle(primary: true))
        .keyboardShortcut("i", modifiers: .command).help("\(title) (⌘I)")
    case .copyReviewPrompt:
      ShortcutButton(
        title: "Copy review prompt", key: "c", modifiers: [.command, .shift],
        help: "Copy a prompt that asks an assistant to review this release"
      ) { release.perform(row) }
    case .whatsNew(let title):
      ShortcutButton(title: title, key: "n", help: "Open the release notes") { release.perform(row) }
    case .goBack(let title):
      ShortcutButton(title: title, key: "b", help: "Put the earlier version back") { release.perform(row) }
    case .getRelease:
      ShortcutButton(title: "Get release", key: "g", help: "Open the releases page") { release.perform(row) }
    default: EmptyView()
    }
  }
}
