import Foundation

/// States the fixture captures and checks can ask for by name; never read outside UNIMAGIC_FIXTURE.
enum SettingsFixture {
  private static var environment: [String: String] { ProcessInfo.processInfo.environment }
  static var isOn: Bool { environment["UNIMAGIC_FIXTURE"] == "1" }

  static var loginItem: LoginItem.State {
    switch environment["UNIMAGIC_FIXTURE_LOGIN"] {
    case "on": return .on
    case "approval": return .needsApproval
    default: return .off
    }
  }

  static func publish(_ name: String? = environment["UNIMAGIC_FIXTURE_PUBLISH"]) -> PublishPresentation? {
    guard isOn, let name else { return nil }
    let difference = PublishDifference(latestVersion: "1.0.21", detail: "", nextVersion: "1.0.22")
    switch name {
    case "bright": return PublishState.different(difference).presentation
    case "progress":
      var shown = PublishState.preparing(difference).presentation
      shown.progress = 0.42
      return shown
    case "neutral": return PublishState.unknown("").presentation
    default: return nil
    }
  }

  static func updates(_ name: String? = environment["UNIMAGIC_FIXTURE_UPDATES"]) -> UpdateStatus.Snapshot? {
    guard isOn, let name, let version = AppVersion("1.0.21"), let next = AppVersion("1.0.22") else { return nil }
    let now = Date(timeIntervalSince1970: 1_797_250_000)
    let page = URL(string: "https://github.com/clozach/UniMagic/releases/tag/v1.0.21")!
    let release = UpdateRelease(
      version: next, archive: URL(fileURLWithPath: "/tmp/UniMagic.zip"), archiveBytes: 1, page: page)
    func snapshot(
      _ preference: UpdatePreference, _ phase: UpdatePhase, record: Bool = false,
      availability: UpdateAvailability = .available(feed: page)
    ) -> UpdateStatus.Snapshot {
      UpdateStatus.Snapshot(
        productName: "UniMagic", version: version, availability: availability, preference: preference,
        phase: phase,
        lastUpdate: record
          ? UpdateRecord(
            from: "1.0.20", to: "1.0.21", date: now, receipt: URL(fileURLWithPath: "/tmp/receipt"), page: page)
          : nil, canGoBack: record, now: now)
    }
    switch name {
    case "unasked": return snapshot(.unasked, .resting(nil))
    case "manual": return snapshot(.manual, .resting(.current(now)), record: true)
    case "automatic": return snapshot(.automatic, .resting(.current(now)))
    case "ready":
      return snapshot(.manual, .ready(StagedUpdate(release: release, app: URL(fileURLWithPath: "/tmp/UniMagic.app"))), record: true)
    case "failed":
      return snapshot(
        .automatic,
        .resting(
          .failed(
            now,
            .installFailed(
              "the Applications folder refused the copy while another account held UniMagic open, and the earlier version was put back"
            ))))
    case "maintainer": return snapshot(.manual, .resting(nil), availability: .blocked(.maintainerCopy))
    default: return nil
    }
  }
}
