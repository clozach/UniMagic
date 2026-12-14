import Foundation

enum CategoryPreference: Equatable, Sendable {
    case visibility(String, Bool?)
    case exemplar(String, CategoryExemplar?)
}

enum CategoryEdit {
    case collections([GlyphCollection])
    case preference(CategoryPreference)
}

struct CategoryEditHistory {
    struct Entry {
        let index: Int
        let change: CategoryEdit
    }
    enum Route {
        case edit
        case undo(Entry)
        case redo(Entry)
    }
    var past: [Entry] = []
    var future: [Entry] = []
    var pending = 0
    private(set) var index = 0

    mutating func clear() { past = []; future = [] }
    mutating func reserve() -> Int { index += 1; return index }

    mutating func record(_ inverse: CategoryEdit, at index: Int, route: Route) {
        let entry = Entry(index: index, change: inverse)
        switch route {
        case .edit:
            future.removeAll()
            past.append(entry)
            past.sort { $0.index < $1.index }
            if past.count > 50 { past.removeFirst(past.count - 50) }
        case .undo(let original):
            past.removeAll { $0.index == original.index }
            if self.index == index { future.append(entry) }
        case .redo(let original):
            future.removeAll { $0.index == original.index }
            past.append(entry)
            past.sort { $0.index < $1.index }
        }
    }
}

extension PickerModel {
    var canUndoCollectionEdit: Bool { categoryEdits.pending == 0 && !categoryEdits.past.isEmpty }
    var shouldUndoCollectionFirst: Bool {
        guard canUndoCollectionEdit, let latest = categoryEdits.past.last else { return false }
        return !canUndo || latest.index > learningEditIndex
    }
    var canRedoCollectionEdit: Bool { categoryEdits.pending == 0 && !categoryEdits.future.isEmpty }

    func undoCollectionEdit() {
        guard canUndoCollectionEdit, let entry = categoryEdits.past.last else { return }
        _ = applyCollectionEdit(entry.change, route: .undo(entry))
    }

    func redoCollectionEdit() {
        guard canRedoCollectionEdit, let entry = categoryEdits.future.last else { return }
        _ = applyCollectionEdit(entry.change, route: .redo(entry))
    }

    @discardableResult
    func applyCollectionEdit(_ change: CategoryEdit, route: CategoryEditHistory.Route) -> Bool {
        let index = categoryEdits.reserve()
        switch change {
        case .collections(let next):
            do {
                let previous = storedCollections
                try saveCollections(next)
                categoryEdits.record(.collections(previous), at: index, route: route)
                objectWillChange.send()
                return true
            } catch {
                reloadCollections()
                message = error.localizedDescription
                return false
            }
        case .preference(let change):
            guard let worker else { return false }
            categoryEdits.pending += 1
            objectWillChange.send()
            worker.setPreference(change, usage: data.learning.usage) { [weak self] result in
                Task { @MainActor in
                    guard let self else { return }
                    self.categoryEdits.pending -= 1
                    switch result {
                    case .success(let (snapshot, prior)):
                        if prior != change { self.categoryEdits.record(.preference(prior), at: index, route: route) }
                        self.apply(snapshot)
                        self.ensureSectionLoaded(self.selectedCategoryID)
                    case .failure(let error): self.message = String(describing: error)
                    }
                }
            }
            return true
        }
    }
}
