import UIKit

extension PinnedRowsController: UITextFieldDelegate {
    func configureRenameField() {
        nameField.font = .preferredFont(forTextStyle: .body)
        nameField.textColor = EarthPalette.ink; nameField.backgroundColor = EarthPalette.paper
        nameField.returnKeyType = .done; nameField.delegate = self
        nameField.accessibilityLabel = "Collection name"; nameField.accessibilityIdentifier = "collection-rename-field"
        nameField.isHidden = true; view.addSubview(nameField)
    }
    func editName(_ item: PinnedListItem) {
        closeSwipe()
        if renaming?.id != item.id { nameField.resignFirstResponder() }
        renaming = item; nameField.text = item.name; nameField.isHidden = false
        layoutRenameField(); view.bringSubviewToFront(nameField)
        nameField.becomeFirstResponder(); nameField.selectAll(nil)
    }
    func layoutRenameField() {
        guard let item = renaming, let index = rows.firstIndex(of: .item(item)) else { return }
        let rect = table.rectForRow(at: IndexPath(row: index, section: customSection))
        nameField.frame = table.convert(rect.insetBy(dx: 16, dy: 1), to: view)
    }
    func scrollViewDidScroll(_ scrollView: UIScrollView) { layoutRenameField() }
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder(); return false }
    func textFieldDidEndEditing(_ textField: UITextField) {
        guard let item = renaming else { return }
        renaming = nil; nameField.isHidden = true
        let next = (nameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !next.isEmpty && next != item.name { _ = model?.renameCollection(item.id, to: next) }
    }
}
