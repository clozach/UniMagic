import SwiftUI

struct TransformerRequest: View {
    @ObservedObject var store: TransformerStore
    let current: Transformer?
    let saved: () -> Void
    @State private var request = ""
    @State private var work: Task<Void, Never>?
    @State private var draft: Transformer?
    @State private var issue: String?
    @State private var sample = "Come, oh my Angels\nlet us dance"
    @State private var saveError: String?

    var body: some View {
        HStack {
            TextField(current == nil ? "Describe a new transformer" : "Describe a change", text: $request, axis: .vertical)
                .accessibilityIdentifier(current == nil ? "transformer-create" : "transformer-update")
                .disabled(work != nil)
            if let work {
                Button("Cancel") { work.cancel() }.buttonStyle(.borderless)
            } else {
                Button(action: submit) {
                    Image(systemName: "arrow.up.circle.fill").font(.title).frame(width: 44, height: 44)
                }.buttonStyle(.borderless).accessibilityLabel("Ask model")
                    .disabled(request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        if let issue { Text(issue).font(.footnote).foregroundStyle(.red) }
        Text(current == nil ? "OpenRouter charges for sending your request. Review before saving." :
             "OpenRouter receives your request and the definition. Charges apply. Your search words and sample stay local.")
            .font(.footnote).foregroundStyle(Color.earthInkMuted)
            .sheet(item: $draft) { item in
                NavigationStack {
                    List {
                        TransformerLabel(item: item)
                        Text(item.keywords.joined(separator: " · "))
                        TransformerExample(item: item, sample: $sample)
                        if let saveError { Text(saveError).foregroundStyle(.red) }
                    }.transformerStyle().navigationTitle("Review").navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Discard") { draft = nil } }
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Save") {
                                    do {
                                        try store.change { try $0.put(item) }
                                        request = ""
                                        draft = nil
                                        saved()
                                    } catch { saveError = error.localizedDescription }
                                }
                            }
                        }
                }
            }
            .onDisappear { if draft == nil { work?.cancel() } }
    }

    private func submit() {
        issue = nil
        saveError = nil
        work = Task {
            defer { work = nil }
            do {
                let item = try await TransformerGenerator.generate(request, current: current)
                try Task.checkCancellation()
                draft = item
            } catch { if !Task.isCancelled { issue = error.localizedDescription } }
        }
    }
}

struct TransformerKeySettings: View {
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var configured = false
    @State private var issue: String?
    @State private var forgetting = false
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("OpenRouter API key", text: $key).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button(configured ? "Replace key" : "Save key") {
                        do { try ModelKey.save(key); dismiss() }
                        catch { issue = error.localizedDescription }
                    }.disabled(key.isEmpty)
                    if configured {
                        Button("Forget key", role: .destructive) { forgetting = true }
                            .confirmationDialog("Remove the saved OpenRouter key?", isPresented: $forgetting, titleVisibility: .visible) {
                                Button("Forget key", role: .destructive) {
                                    do { try ModelKey.forget(); dismiss() }
                                    catch { issue = error.localizedDescription }
                                }
                            }
                    }
                    if let issue { Text(issue).foregroundStyle(.red) }
                } footer: {
                    Text("UniMagic keeps your key in this device’s Keychain and uses it only to write or change transformers. The keyboard runs offline.")
                }
            }.transformerStyle().navigationTitle("Key settings")
                .toolbar { Button("Done") { dismiss() } }
                .onAppear {
                    do { configured = try ModelKey.read() != nil }
                    catch { issue = error.localizedDescription }
                }
        }
    }
}
