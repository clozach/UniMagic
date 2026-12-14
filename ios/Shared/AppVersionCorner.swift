import SwiftUI

struct AppVersionCorner: View {
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?" }
    private var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?" }
    var body: some View {
        Text("\(version) (\(build))").font(.caption2).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .trailing).frame(height: 24)
            .padding(.horizontal, 20).accessibilityIdentifier("settings-version")
    }
}
