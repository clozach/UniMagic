import SwiftUI

extension PinnedRowsController {
    func numberOfSections(in tableView: UITableView) -> Int { 3 }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 0 { return utilities.count }
        return section == customSection ? rows.count : builtIns.count
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        if indexPath.section == customSection, case .gap = rows[indexPath.row] { return 24 }
        return BrowseSectionHeader.height
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section != customSection {
            return headerCell(indexPath.section == 0 ? utilities[indexPath.row] : builtIns[indexPath.row], at: indexPath)
        }
        switch rows[indexPath.row] {
        case .item(let item):
            guard let category = categoryByID[GlyphCollection.browseID(item.id)] else { return UITableViewCell() }
            let cell = headerCell(category, at: indexPath)
            cell.layer.removeAnimation(forKey: "collection-settle")
            cell.layer.opacity = motion.opacity(for: item.id)
            return cell
        case .gap(let id):
            let cell = tableView.dequeueReusableCell(withIdentifier: "gap", for: indexPath)
            cell.selectionStyle = .none; cell.backgroundColor = .clear
            cell.separatorInset.left = tableView.bounds.width
            let selecting = !pinned.isEmpty || drag != nil
            cell.isAccessibilityElement = selecting; cell.accessibilityElementsHidden = !selecting
            cell.accessibilityTraits = .button
            cell.accessibilityIdentifier = "collection-gap-" + (id ?? "end")
            let next = id.flatMap { identity in items.first { $0.id == identity }?.name }
            cell.accessibilityLabel = next.map { "Place selection before " + $0 } ?? "Place selection at end"
            let bar = cell.contentView.viewWithTag(103) ?? UIView()
            if bar.superview == nil {
                bar.tag = 103; bar.isUserInteractionEnabled = false; bar.translatesAutoresizingMaskIntoConstraints = false
                cell.contentView.addSubview(bar)
                NSLayoutConstraint.activate([
                    bar.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 14),
                    bar.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -14),
                    bar.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor), bar.heightAnchor.constraint(equalToConstant: 3)
                ])
            }
            bar.layer.cornerRadius = 1.5; bar.isHidden = !selecting
            bar.transform = indexPath.row == activeGap ? CGAffineTransform(scaleX: 1, y: 2) : .identity
            bar.backgroundColor = EarthPalette.accent.withAlphaComponent(indexPath.row == activeGap ? 1 : 0.40)
            return cell
        }
    }
    func tableView(_ tableView: UITableView, didSelectRowAt path: IndexPath) {
        tableView.deselectRow(at: path, animated: false)
        guard path.section == customSection, case .gap(let before) = rows[path.row] else { return }
        place(pinned, before: before)
    }

    private func headerCell(_ category: BrowseCategory, at path: IndexPath) -> CollectionManagerCell {
        let cell = table.dequeueReusableCell(withIdentifier: "row", for: path) as! CollectionManagerCell
        let shown = enabledIDs.contains(category.id)
        let canToggle = model?.canEditCategoryVisibility == true
        let canEdit = model?.canEditCollections == true
        cell.layer.removeAnimation(forKey: "collection-settle")
        cell.layer.opacity = 1
        cell.show(category, tint: tints[category.id] ?? EarthPalette.marigold, shown: shown, canToggle: canToggle,
                  editable: canEdit, symbolMenu: symbolMenu(category))
        cell.onVisibility = { [weak self] in
            self?.closeSwipe()
            self?.model?.setCategoryEnabled(category.id, enabled: !shown)
        }
        cell.onReveal = { [weak self, weak cell] in
            guard let self else { return }
            if openCell != nil { closeSwipe(); return }
            if enabledIDs.contains(category.id) { revealCategory(category) }
            else if canToggle { offerToShow(category, from: cell) }
        }
        cell.onEdit = nil; cell.onDelete = nil; cell.onPin = nil; cell.onEditMembers = nil
        if let item = cell.item, canEdit {
            cell.onEdit = { [weak self] in self?.editName(item) }
            cell.onDelete = { [weak self] in self?.confirmDeletion(item) }
            cell.onEditMembers = { [weak self] in self?.editMembers(item.id) }
            cell.onPin = { [weak self] in self?.pin([item.id]) }
        }
        return cell
    }

    private func offerToShow(_ category: BrowseCategory, from cell: UIView?) {
        let sheet = UIAlertController(title: category.title, message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Show in picker", style: .default) { [weak self] _ in
            self?.model?.setCategoryEnabled(category.id, enabled: true)
        })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.popoverPresentationController?.sourceView = cell ?? view
        present(sheet, animated: true)
    }

    private func confirmDeletion(_ item: PinnedListItem) {
        closeSwipe()
        let alert = UIAlertController(title: "Delete “" + item.name + "”?", message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in self?.model?.deleteCollection(item.id) })
        present(alert, animated: true)
    }

    private func symbolMenu(_ category: BrowseCategory) -> UIMenu {
        let choices = UIDeferredMenuElement.uncached { [weak self] complete in
            Task { @MainActor in
                guard let model = self?.model else { complete([]); return }
                let samples = await model.samples(for: category.id)
                var actions = samples.map { sample in
                    let glyph = sample.glyph
                    return UIAction(title: GlyphDisplay.label(glyph) + "  " + glyph.name) { _ in
                        model.setCategoryExemplar(category.id, exemplar: .unicode(glyph.symbol))
                    }
                }
                if category.exemplarOverride != nil {
                    actions.append(UIAction(title: "Reset original symbol", image: UIImage(systemName: "arrow.counterclockwise")) { _ in
                        model.setCategoryExemplar(category.id, exemplar: nil)
                    })
                }
                if actions.isEmpty {
                    actions.append(UIAction(title: "Hold a glyph to choose its symbol", attributes: .disabled) { _ in })
                }
                complete(actions)
            }
        }
        let symbols = UIMenu(title: "Category symbol", options: .displayInline, children: [choices])
        guard let id = category.collectionID, model?.canEditCollections == true else { return symbols }
        let members = UIAction(title: "Edit glyphs", image: UIImage(systemName: "square.grid.3x3")) { [weak self] _ in self?.editMembers(id) }
        return UIMenu(children: [members, symbols])
    }
}
