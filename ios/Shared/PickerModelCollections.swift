import Foundation

extension PickerModel {
    var canEditCollections: Bool { collectionFile?.writable == true }

    func reloadCollections() {
        guard let collectionFile else { return }
        do {
            let document = try collectionFile.read()
            guard collectionRevision != document?.revision else { return }
            collectionRevision = document?.revision
            categoryEdits.clear()
            setCollections(document?.collections ?? [])
        } catch { message = error.localizedDescription }
    }

    @discardableResult
    func createCollection(named name: String, glyphs: [CollectionGlyph]) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { message = "Enter a collection name."; return nil }
        var seen: Set<String> = []
        let members = glyphs.filter { !$0.symbol.isEmpty && !$0.id.isEmpty && seen.insert($0.id).inserted }
        guard let first = members.first else { message = "Choose a glyph to start the collection."; return nil }
        let new = GlyphCollection(name: trimmed, first: first, remaining: Array(members.dropFirst()))
        return editCollections(storedCollections + [new]) ? new.id : nil
    }

    @discardableResult
    func appendGlyph(_ glyph: Glyph, to id: String) -> Bool {
        updateCollection(id) { item in
            guard !item.glyphs.contains(where: { $0.id == glyph.id }) else { return item }
            return item.replacingGlyphs(item.glyphs + [CollectionGlyph(glyph)])
        }
    }

    @discardableResult
    func removeGlyph(_ glyphID: String, from id: String) -> Bool {
        updateCollection(id) { $0.replacingGlyphs($0.glyphs.filter { $0.id != glyphID }) }
    }

    @discardableResult
    func renameCollection(_ id: String, to name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { message = "Enter a collection name."; return false }
        return updateCollection(id) { collection in
            var renamed = collection
            renamed.name = trimmed
            return renamed
        }
    }

    @discardableResult
    func moveGlyph(_ glyphID: String, in id: String, before anchor: String?) -> Bool {
        updateCollection(id) { $0.replacingGlyphs(movingCollectionItems($0.glyphs, ids: [glyphID], before: anchor)) }
    }

    @discardableResult
    func moveCollections(_ ids: Set<String>, before anchor: String?) -> Bool {
        guard !ids.isEmpty, ids.isSubset(of: Set(storedCollections.map(\.id))),
              anchor.map({ next in !ids.contains(next) && storedCollections.contains(where: { $0.id == next }) }) ?? true else { return false }
        return editCollections(movingCollectionItems(storedCollections, ids: ids, before: anchor))
    }

    @discardableResult
    func deleteCollection(_ id: String) -> Bool {
        updateCollection(id) { _ in nil }
    }

    private func updateCollection(_ id: String, _ transform: (GlyphCollection) -> GlyphCollection?) -> Bool {
        var updated = storedCollections
        guard let index = updated.firstIndex(where: { $0.id == id }) else { return false }
        if let replacement = transform(updated[index]) { updated[index] = replacement }
        else { updated.remove(at: index) }
        return editCollections(updated)
    }

    private func editCollections(_ updated: [GlyphCollection]) -> Bool {
        guard updated != storedCollections else { return false }
        return applyCollectionEdit(.collections(updated), route: .edit)
    }

    func saveCollections(_ updated: [GlyphCollection]) throws {
        guard let collectionFile else { throw CollectionError.message("The shared collections are unavailable.") }
        let document = try collectionFile.write(updated, expected: collectionRevision)
        collectionRevision = document.revision
        setCollections(document.collections)
    }
}
