import SwiftUI
import UIKit

@main struct UnimagicApp: App {
    @StateObject private var model = PickerModel()
    @State private var openRequest = 0
    @State private var transformers = false
    init() {
        UINavigationBar.appearance().titleTextAttributes = [.foregroundColor: EarthPalette.ink]
        forgetPairedMacUpdateChoice()
    }
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                GlyphPicker(model: model, host: .standaloneApp, searchToken: openRequest) { UIPasteboard.general.string = $0 }
                    .foregroundStyle(Color.earthInk).background(MagicBackdrop().ignoresSafeArea())
                    .environment(\.openTransformers, { transformers = true })
                    .sheet(isPresented: $transformers) { TransformerShelf() }
            }.tint(Color.earthAccent).onOpenURL { url in
                guard url.scheme == "unimagic", url.host == "picker" else { return }
                model.help = false; model.detail = nil
                openRequest += 1
            }
        }
    }
}

private func forgetPairedMacUpdateChoice() {
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    for name in ["paired-mac-updates-v1.json", "paired-mac-update-status-v1.json"] {
        try? FileManager.default.removeItem(at: support.appendingPathComponent(name))
    }
}
