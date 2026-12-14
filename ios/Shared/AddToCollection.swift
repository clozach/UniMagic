import SwiftUI

private enum CollectionDestination: Hashable {
    case new(String)
    case existing(String)
}

struct AddToCollection: View {
    private enum Step: Hashable { case name, existing, firstGlyph(CollectionDestination) }
    @ObservedObject var model: PickerModel
    let glyph: Glyph?
    let proposedName: String?
    var didSave: (String) -> Void = { _ in }
    @State private var path: [Step]
    @State private var name: String
    @State private var error = ""
    @Environment(\.dismiss) private var dismiss

    init(model: PickerModel, glyph: Glyph? = nil, proposedName: String? = nil, didSave: @escaping (String) -> Void = { _ in }) {
        self.model = model; self.glyph = glyph; self.proposedName = proposedName; self.didSave = didSave
        _name = State(initialValue: proposedName ?? "")
        _path = State(initialValue: [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let proposedName {
                    firstGlyph(.new(proposedName))
                } else {
                    List {
                        Button { path.append(.name) } label: { Label("Add to New Collection", systemImage: "rectangle.stack.badge.plus") }
                        if !model.storedCollections.isEmpty {
                            Button { path.append(.existing) } label: { Label("Add to Existing Collection", systemImage: "rectangle.stack") }
                        }
                    }.navigationTitle(glyph.map { GlyphDisplay.label($0) } ?? "Add to collection")
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .navigationDestination(for: Step.self) { step in
                switch step {
                case .name:
                    Form {
                        TextField("Collection name", text: $name).accessibilityIdentifier("new-collection-name")
                        Button(glyph == nil ? "Choose first glyph" : "Create collection") {
                            proceed(.new(name.trimmingCharacters(in: .whitespacesAndNewlines)))
                        }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }.navigationTitle("New collection").navigationBarTitleDisplayMode(.inline)
                case .existing:
                    List(model.storedCollections) { collection in
                        let alreadyAdded = glyph.map { item in collection.glyphs.contains { $0.id == item.id } } ?? false
                        Button { proceed(.existing(collection.id)) } label: {
                            HStack { Text(collection.name); Spacer(); if alreadyAdded { Image(systemName: "checkmark") } }
                        }.disabled(alreadyAdded)
                    }.navigationTitle("Existing collections").navigationBarTitleDisplayMode(.inline)
                case .firstGlyph(let target): firstGlyph(target)
                }
            }
        }.tint(Color.earthAccent)
        .alert("Collection edit", isPresented: Binding(get: { !error.isEmpty }, set: { if !$0 { error = "" } })) { Button("OK") {} } message: { Text(error) }
    }

    private func proceed(_ target: CollectionDestination) {
        if let glyph { save(glyph, to: target) } else { path.append(.firstGlyph(target)) }
    }
    private func firstGlyph(_ target: CollectionDestination) -> some View {
        let existing: [CollectionGlyph]
        let title: String
        switch target {
        case .new:
            existing = []
            title = "Choose first glyph"
        case .existing(let id):
            existing = model.storedCollections.first { $0.id == id }?.glyphs ?? []
            title = "Choose a glyph"
        }
        return CollectionGlyphChooser(model: model, initialQuery: proposedName ?? model.query, members: existing) { glyph in save(glyph, to: target) }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }
    private func save(_ glyph: Glyph, to target: CollectionDestination) {
        let id: String
        switch target {
        case .new(let name):
            guard let created = model.createCollection(named: name, glyphs: [CollectionGlyph(glyph)]) else { error = model.message; return }
            id = created
        case .existing(let existing):
            guard model.appendGlyph(glyph, to: existing) else { error = "This glyph could not be added. " + model.message; return }
            id = existing
        }
        dismiss()
        didSave(GlyphCollection.browseID(id))
    }
}

struct CollectionGlyphChooser: View {
    @ObservedObject var model: PickerModel
    @State private var query: String
    @State private var hits: [Glyph] = []
    @State private var displayedQuery: String?
    let members: Set<String>
    let choose: (Glyph) -> Void
    init(model: PickerModel, initialQuery: String, members: [CollectionGlyph] = [], choose: @escaping (Glyph) -> Void) {
        self.model = model; _query = State(initialValue: initialQuery); self.choose = choose
        self.members = Set(members.map(\.id))
    }
    var body: some View {
        VStack {
            HStack {
                TextField("Find a glyph", text: $query).textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().accessibilityIdentifier("collection-glyph-search")
                if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("Clear glyph search") }
            }.padding(.horizontal)
            if displayedQuery != query { ProgressView() }
            else if hits.isEmpty { ContentUnavailableView("No matching glyphs", systemImage: "magnifyingglass") }
            List(hits, id: \.id) { item in
                Button { choose(item) } label: {
                    HStack {
                        Text(GlyphDisplay.label(item)).font(Font(GlyphDisplay.font(for: item.symbol, size: 20))).frame(minWidth: 46); Text(item.name)
                        if members.contains(item.id) { Spacer(); Image(systemName: "checkmark") }
                    }
                }.disabled(members.contains(item.id)).accessibilityIdentifier("choose-glyph-" + item.id)
            }.listStyle(.plain)
        }.task(id: query) {
            let words = query
            let values: [Glyph]
            if words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let recent = model.sections.first(where: { $0.category.isRecent })?.glyphs ?? []
                let sampleID = model.enabledCategories.first(where: { !$0.isUtility && $0.memberCount > 0 })?.id
                let sample = await model.samples(for: sampleID ?? "")
                var seen: Set<String> = []
                values = (recent + sample.map(\.glyph)).filter { seen.insert($0.id).inserted }
            } else if let worker = model.worker {
                values = await withCheckedContinuation { continuation in
                    worker.search(query: words, store: model.data.learning) { continuation.resume(returning: $0) }
                }
            } else { values = [] }
            guard !Task.isCancelled, query == words else { return }
            hits = values; displayedQuery = words
        }
    }
}
