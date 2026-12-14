import SwiftUI

/// The management projection occupies the same space as the glyph grid.
struct CategoryHeaderManager: UIViewControllerRepresentable {
    @ObservedObject var model: PickerModel
    let filter: String
    var editMembers: (String) -> Void = { _ in }
    let reveal: (BrowseCategory) -> Void

    func makeUIViewController(context: Context) -> PinnedRowsController {
        let controller = PinnedRowsController()
        controller.entryCategoryID = model.selectedCategoryID
        return controller
    }

    func updateUIViewController(_ controller: PinnedRowsController, context: Context) {
        controller.editMembers = editMembers
        controller.model = model
        controller.revealCategory = reveal
        controller.update(categories: model.categories, enabled: Set(model.enabledCategories.map(\.id)), query: filter)
    }
}
