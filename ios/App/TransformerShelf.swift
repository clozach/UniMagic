import SwiftUI

@MainActor final class TransformerStore: ObservableObject {
    @Published private(set) var library = TransformerLibrary()
    @Published var issue: String?
    @Published private var previous: TransformerLibrary?
    var canUndo: Bool { previous != nil }
    init() {
        do { library = try .load(keyboard: false) }
        catch { issue = error.localizedDescription }
    }

    func change(_ edit: (inout TransformerLibrary) throws -> Void) throws {
        var draft = library
        try edit(&draft)
        guard draft != library else { return }
        let file = try TransformerLibrary.location(keyboard: false)
        try draft.save(to: file)
        previous = library
        library = draft
    }

    func undo() {
        guard let previous else { return }
        do { try change { $0 = previous }; self.previous = nil }
        catch { issue = error.localizedDescription }
    }
}

struct TransformerShelf: View {
    @StateObject private var store = TransformerStore()
    @State private var query = ""
    @State private var keySettings = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Find a transformer", text: $query).autocorrectionDisabled()
                        .accessibilityIdentifier("transformer-search")
                }
                Section {
                    ForEach(store.library.search(query)) { item in
                        NavigationLink {
                            TransformerDetails(store: store, id: item.id)
                        } label: { TransformerLabel(item: item) }
                        .accessibilityIdentifier("transformer-" + item.id)
                    }
                    if store.library.search(query).isEmpty { Text("No matches").foregroundStyle(.secondary) }
                } footer: {
                    Text("Select text in an editor, switch to UniMagic and tap the transformer key.")
                }
                Section("Create a transformer") {
                    TransformerRequest(store: store, current: nil, saved: { query = "" })
                }
            }
            .transformerStyle()
            .navigationTitle("Transformers")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Undo", systemImage: "arrow.uturn.backward", action: store.undo).disabled(!store.canUndo)
                    Button("Key settings", systemImage: "key") { keySettings = true }
                }
            }
            .sheet(isPresented: $keySettings) { TransformerKeySettings() }
        }
        .alert("Transformer library", isPresented: Binding(get: { store.issue != nil }, set: { if !$0 { store.issue = nil } })) {
            Button("OK") { store.issue = nil }
        } message: { Text(store.issue ?? "") }
    }
}

struct TransformerLabel: View {
    let item: Transformer
    var body: some View {
        HStack(spacing: 14) {
            Text(item.icon).font(.system(size: 24, weight: .medium, design: .serif)).minimumScaleFactor(0.6)
                .lineLimit(1).frame(width: 66, height: 52)
                .background(Color.earthPaperRaised, in: RoundedRectangle(cornerRadius: 13))
                .foregroundStyle(Color.earthAccent)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.headline)
                Text(item.summary).font(.subheadline).foregroundStyle(Color.earthInkMuted)
            }.fixedSize(horizontal: false, vertical: true)
        }.padding(.vertical, 5)
    }
}

extension View {
    func transformerStyle() -> some View {
        scrollContentBackground(.hidden).background(Color.earthPaper)
            .foregroundStyle(Color.earthInk).tint(Color.earthAccent)
    }
}

struct TransformerDetails: View {
    @ObservedObject var store: TransformerStore
    let id: String
    @State private var word = ""
    @State private var delete = false
    @State private var sample = "Come, oh my Angels\nlet us dance"
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        if let item = store.library.items.first(where: { $0.id == id }) {
            List {
                Section {
                    TransformerLabel(item: item)
                    Text(item.keywords.joined(separator: " · ")).font(.subheadline)
                }
                Section("Update this transformer") {
                    TransformerRequest(store: store, current: item, saved: {})
                }
                Section("Your search words") {
                    HStack {
                        TextField("Teach a word", text: $word).autocorrectionDisabled().accessibilityIdentifier("transformer-word")
                            .onSubmit(teach)
                        Button("Teach", action: teach).buttonStyle(.borderless).accessibilityIdentifier("transformer-teach")
                            .disabled(word.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    ForEach(store.library.aliases(id), id: \.self) { term in
                        HStack {
                            Text(term)
                            Spacer()
                            Button("Forget", role: .destructive) {
                                do { try store.change { $0.learning = $0.learning.unlearn(term: term, hexseq: id) } }
                                catch { store.issue = error.localizedDescription }
                            }.buttonStyle(.borderless)
                        }
                    }
                }
                TransformerExample(item: item, sample: $sample)
                Section {
                    Button("Delete transformer", role: .destructive) { delete = true }
                        .confirmationDialog("Delete " + item.name + "?", isPresented: $delete, titleVisibility: .visible) {
                            Button("Delete", role: .destructive) {
                                do {
                                    try store.change { library in
                                        library.items.removeAll { $0.id == id }
                                        library.learning.learned.removeAll { $0.hexseq == id }
                                    }
                                    dismiss()
                                } catch { store.issue = error.localizedDescription }
                            }
                        }
                }
            }.transformerStyle().navigationTitle(item.name).navigationBarTitleDisplayMode(.inline)
        }
    }
    private func teach() {
        do {
            try store.change { $0.learning = $0.learning.teach(term: word, hexseq: id) }
            word = ""
        } catch { store.issue = error.localizedDescription }
    }
}

struct TransformerExample: View {
    let item: Transformer
    @Binding var sample: String
    var body: some View {
        Section("Steps") {
            ForEach(item.steps.indices, id: \.self) { i in Text(item.steps[i].description) }
        }
        Section("Try it locally") {
            TextField("Sample text", text: $sample, axis: .vertical)
            if let output = try? item.apply(to: sample), !output.isEmpty {
                Text(output).textSelection(.enabled).foregroundStyle(Color.earthAccent)
            } else { Text("No replacement").foregroundStyle(.secondary) }
        }
    }
}
