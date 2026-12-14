import Foundation

@main
struct ManualCollectionTests {
    @MainActor
    static func settled(_ model: PickerModel) async throws {
        for _ in 0..<1_000 {
            if case .ready = model.data.library, model.categoryEdits.pending == 0 { return }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        fatalError("Timed out waiting for the picker")
    }

    // Optional 1.0.13 fixture from a preserved installation, opened read-only.
    static func verifyMigration(_ originalURL: URL) throws {
        let original = try Data(contentsOf: originalURL)
        let decoder = JSONDecoder()
        var raw = try JSONSerialization.jsonObject(with: original) as! [String: Any]
        var rows = raw["collections"] as! [[String: Any]]
        let all = try decoder.decode([GlyphCollection].self, from: JSONSerialization.data(withJSONObject: rows))
        precondition(all.filter(LegacyCollectionStarters.isUntouched).count == 6)
        let survivors = all.filter { !LegacyCollectionStarters.isUntouched($0) }
        let migrated = try decoder.decode(CollectionFile.Document.self, from: original)
        precondition(migrated.collections == survivors)
        guard let row = rows.firstIndex(where: { $0["id"] as? String == "legacy:Music" }) else { fatalError("Missing Music fixture") }
        var renamed = rows[row], new = rows[row]
        renamed["name"] = "My music"
        new["id"] = "a-user-created-copy"
        rows.append(new)
        var reordered = rows[row]["glyphs"] as! [[String: Any]]
        reordered.swapAt(0, 1)
        rows[row]["glyphs"] = reordered
        raw["collections"] = rows
        let customized = try decoder.decode(CollectionFile.Document.self, from: JSONSerialization.data(withJSONObject: raw))
        precondition(customized.collections.count == survivors.count + 2 && customized.collections.last?.id == "a-user-created-copy")
        rows[row] = renamed
        raw["collections"] = rows
        let withRename = try decoder.decode(CollectionFile.Document.self, from: JSONSerialization.data(withJSONObject: raw))
        precondition(withRename.collections.contains { $0.id == "legacy:Music" && $0.name == "My music" })
        let restored = try decoder.decode(CollectionFile.Document.self, from: JSONEncoder().encode(CollectionFile.Document(collections: all)))
        precondition(restored.collections == all, "A completed migration must not repeatedly remove collections.")
        print("Saved snapshot passed: six stock starters retired; \(survivors.count) user-created or edited collections preserved in order.")
    }

    @MainActor
    static func main() async throws {
        for path in CommandLine.arguments.dropFirst(2) { try verifyMigration(URL(fileURLWithPath: path)) }
        let corpus = URL(fileURLWithPath: CommandLine.arguments[1])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("manual-collections-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let shared = root.appendingPathComponent("group/visibility.json")
        let file = shared.deletingLastPathComponent().appendingPathComponent("glyph-collections-v1.json")
        func picker(_ name: String, reader: Bool = false) -> PickerModel {
            PickerModel(environment: .init(databaseURL: corpus, directory: root.appendingPathComponent(name), seedURL: nil),
                        historyHost: reader ? .nativeKeyboard : .nativeApp,
                        visibility: reader ? .keyboardReader(shared) : .appPublisher(shared))
        }
        let engine = try GlyphSearch(databaseURL: corpus)
        let heart = engine.glyph(id: "2764")!
        let star = engine.glyph(id: "2605")!
        let app = picker("app")
        try await settled(app)
        precondition(app.storedCollections.isEmpty && !app.canUndoCollectionEdit)
        precondition(app.createCollection(named: "Dream", glyphs: []) == nil)
        precondition(!FileManager.default.fileExists(atPath: file.path), "An empty draft must never create a file.")
        let id = app.createCollection(named: " Dream ", glyphs: [CollectionGlyph(heart)])!
        let section = GlyphCollection.browseID(id)
        precondition(app.storedCollections.first?.name == "Dream")
        precondition(app.shouldUndoCollectionFirst)
        app.teach("sweet", glyph: heart)
        precondition(!app.shouldUndoCollectionFirst)
        app.undo()
        precondition(app.shouldUndoCollectionFirst)
        precondition(!app.appendGlyph(heart, to: id))
        precondition(app.appendGlyph(star, to: id))
        let space = app.createCollection(named: "Space", glyphs: [CollectionGlyph(star), CollectionGlyph(star)])!
        precondition(app.storedCollections[1].glyphs.count == 1)
        precondition(app.moveCollections([space], before: id))
        precondition(app.renameCollection(id, to: "Dreams"))
        precondition(app.moveGlyph(star.id, in: id, before: heart.id))
        precondition(app.storedCollections[1].glyphs.map(\.id) == [star.id, heart.id])
        let samples = await app.samples(for: section)
        precondition(samples.map(\.glyph.id) == [star.id, heart.id])
        let contexts = await app.contexts(for: heart)
        precondition(contexts.contains { $0.categoryID == section && $0.position == 1 })
        precondition(app.removeGlyph(star.id, from: id))
        app.setCategoryEnabled(section, enabled: false)
        try await settled(app)
        app.setCategoryExemplar(section, exemplar: .unicode("!"))
        try await settled(app)
        precondition(app.categories.contains { $0.id == section && $0.symbol == "!" })
        precondition(!app.sections.contains { $0.id == section })
        precondition(app.removeGlyph(heart.id, from: id))
        precondition(app.storedCollections.map(\.id) == [space])
        let afterDelete = try JSONDecoder().decode(CollectionFile.Document.self, from: Data(contentsOf: file))
        precondition(afterDelete.collections.map(\.id) == [space])
        app.undoCollectionEdit()
        precondition(app.storedCollections.map(\.id) == [space, id] && app.storedCollections[1].glyphs.map(\.id) == [heart.id])
        app.undoCollectionEdit()
        try await settled(app)
        precondition(app.preferences.exemplarOverrides[section] == nil)
        app.undoCollectionEdit()
        try await settled(app)
        precondition(app.preferences.categoryVisibility[section] == nil && app.sections.contains { $0.id == section })
        app.redoCollectionEdit()
        try await settled(app)
        precondition(app.preferences.categoryVisibility[section] == false)
        app.redoCollectionEdit()
        try await settled(app)
        precondition(app.preferences.exemplarOverrides[section] == .unicode("!"))
        app.redoCollectionEdit()
        precondition(app.storedCollections.map(\.id) == [space])
        app.undoCollectionEdit()
        let keyboard = picker("keyboard", reader: true)
        try await settled(keyboard)
        precondition(keyboard.storedCollections == app.storedCollections && !keyboard.canEditCollections)
        precondition(!keyboard.sections.contains { $0.id == section })
        let before = try Data(contentsOf: file)
        precondition(!keyboard.deleteCollection(space))
        let after = try Data(contentsOf: file)
        precondition(before == after)
        let stale = picker("second-window")
        try await settled(stale)
        precondition(app.deleteCollection(space))
        precondition(!stale.renameCollection(id, to: "Stale"))
        precondition(stale.storedCollections == app.storedCollections && !stale.canUndoCollectionEdit)
        keyboard.refreshConfiguration()
        precondition(keyboard.storedCollections == app.storedCollections)
        var raw = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as! [String: Any]
        var rows = raw["collections"] as! [[String: Any]]
        rows += [["id": "old-empty", "name": "Empty", "glyphs": []]]
        raw["collections"] = rows
        try JSONSerialization.data(withJSONObject: raw).write(to: file, options: .atomic)
        let loaded = picker("legacy")
        try await settled(loaded)
        precondition(loaded.storedCollections == app.storedCollections)
        precondition(loaded.renameCollection(id, to: "Still here"))
        let migrated = try JSONDecoder().decode(CollectionFile.Document.self, from: Data(contentsOf: file))
        precondition(migrated.collections.count == 1 && migrated.collections[0].name == "Still here")
        raw["schemaVersion"] = 2
        let future = try JSONSerialization.data(withJSONObject: raw)
        try future.write(to: file, options: .atomic)
        precondition(!loaded.deleteCollection(id))
        let retained = try Data(contentsOf: file)
        precondition(retained == future)
        print("Nonempty creation, exact membership, add/reorder/rename, atomic last-member delete, Undo/Redo with visibility and exemplars, legacy restore, read-only keyboard, stale-writer and unknown-schema preservation passed.")
    }
}
