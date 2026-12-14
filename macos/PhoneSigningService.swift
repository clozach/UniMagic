import Foundation
import SwiftUI

@MainActor final class PhoneSigningService: ObservableObject {
  static private(set) var isRunning = false
  enum Operation { case idle, renewing }
  @Published private(set) var operation = Operation.idle
  @Published private(set) var message =
    "While UniMagic is running, this Mac checks every six hours that the iPhone app it installed is still signed, and renews the signing when it is due."
  static let noPhoneApp =
    "This download is the Mac app only, so there is no iPhone app here to keep signed. To put UniMagic on an iPhone, build it from its source."
  private var timer: Timer?
  private var lastAttempt = Date.distantPast
  init() {
    guard ProcessInfo.processInfo.environment["UNIMAGIC_FIXTURE"] != "1" else { return }
    if !FileManager.default.isReadableFile(
      atPath: Bundle.main.resourceURL!.appendingPathComponent("paired-mac/keeper/product-cli.mjs").path)
    {
      message = Self.noPhoneApp
      return
    }
    timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
      Task { @MainActor in self?.renewIfDue() }
    }
  }
  func renewIfDue(now: Date = Date()) {
    guard case .idle = operation, now.timeIntervalSince(lastAttempt) >= 6 * 3600 else { return }
    let resources = Bundle.main.resourceURL!
    let executable = resources.appendingPathComponent("node")
    let script = resources.appendingPathComponent("paired-mac/keeper/product-cli.mjs")
    guard FileManager.default.isReadableFile(atPath: script.path) else {
      message = Self.noPhoneApp
      return
    }
    lastAttempt = now
    operation = .renewing
    Self.isRunning = true
    let environment = ProcessInfo.processInfo.environment.filter {
      !$0.key.hasPrefix("NODE_") && !$0.key.hasPrefix("DYLD_")
    }
    Task {
      let result = await Task.detached(priority: .utility) {
        await executeKeeper(
          executable: executable, script: script, arguments: ["renew"], environment: environment)
      }.value
      message = result.message
      operation = .idle
      Self.isRunning = false
    }
  }
}
struct PhoneSigningSettingsView: View {
  @ObservedObject var service: PhoneSigningService
  var body: some View {
    SettingsGroup(
      title: "iPhone signing", info: "Keep this Mac awake and the phone paired so renewal can run."
    ) {
      SettingsRow {
        Text(service.message).font(.system(size: 13)).foregroundStyle(SettingsPalette.ink)
          .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
      }
    }
  }
}
