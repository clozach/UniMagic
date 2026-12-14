import AppKit
import ServiceManagement
import SwiftUI

/// Whether macOS opens UniMagic at login. ⌃⌘Space works only while UniMagic is running.
@MainActor final class LoginItem: ObservableObject {
  enum State { case off, on, needsApproval }
  @Published private(set) var state = State.off
  @Published private(set) var problem = ""

  init() { refresh() }

  func refresh() {
    guard !SettingsFixture.isOn else {
      state = SettingsFixture.loginItem
      return
    }
    switch SMAppService.mainApp.status {
    case .enabled: state = .on
    case .requiresApproval: state = .needsApproval
    default: state = .off
    }
  }

  func choose(_ wanted: Bool) {
    guard !SettingsFixture.isOn else { return }
    problem = ""
    do {
      if wanted { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    } catch { problem = error.localizedDescription }
    refresh()
    if state != .off, wanted { problem = "" }
  }

  func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }

  /// True while the app is handling the launch macOS makes at login, when no picker should appear.
  static var openedThisLaunch: Bool {
    guard let event = NSAppleEventManager.shared().currentAppleEvent,
      event.eventID == AEEventID(kAEOpenApplication)
    else { return false }
    return event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
  }
}

struct LoginItemRow: View {
  @ObservedObject var item: LoginItem
  var body: some View {
    SettingsRow {
      Text("Open at login").font(.system(size: 13)).foregroundStyle(SettingsPalette.ink)
      InfoMark(text: "⌃⌘Space works while UniMagic is running. On keeps it ready after you restart your Mac.")
      Spacer()
      if !item.problem.isEmpty {
        Text(item.problem).font(.system(size: 11)).foregroundStyle(SettingsPalette.alert).lineLimit(2)
          .help(item.problem)
      }
      if item.state == .needsApproval {
        ShortcutButton(
          title: "Allow in System Settings…", key: "l", modifiers: [.command, .control],
          help: "macOS is waiting for you to allow UniMagic under Login Items"
        ) { item.openSystemSettings() }
      }
      SegmentedChoice(
        options: [
          .init(value: true, title: "On", key: "l", modifiers: [.command, .option], help: "Open UniMagic when you log in"),
          .init(
            value: false, title: "Off", key: "l", modifiers: [.command, .option, .shift],
            help: "Open UniMagic only when you ask"),
        ], selection: item.state != .off
      ) { item.choose($0) }
    }
  }
}
