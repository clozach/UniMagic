import UIKit

struct PinnedListItem: Identifiable, Equatable {
    let id: String
    let name: String
}

final class CollectionManagerCell: UITableViewCell {
    static let actionWidth: CGFloat = 80
    private let face = UIView()
    private let header = BrowseSectionHeader(reuseIdentifier: nil)
    private let open = UIButton(type: .custom), symbol = UIButton(type: .custom), eye = UIButton(type: .system)
    private let edit = UIButton(type: .system), delete = UIButton(type: .system)
    private let releaseLabel = UILabel()
    private(set) var item: PinnedListItem?
    private(set) var offset: CGFloat = 0
    var onEdit: (() -> Void)?, onDelete: (() -> Void)?, onReveal: (() -> Void)?, onPin: (() -> Void)?, onVisibility: (() -> Void)?
    var onEditMembers: (() -> Void)?
    private var armed = false

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        clipsToBounds = true; selectionStyle = .none
        backgroundColor = EarthPalette.paper
        for control in [edit, delete] {
            control.setTitleColor(.white, for: .normal)
            contentView.addSubview(control)
        }
        edit.setTitle("Edit", for: .normal); edit.backgroundColor = EarthPalette.accent
        delete.setTitle("Delete", for: .normal); delete.backgroundColor = .systemRed
        edit.addAction(UIAction { [weak self] _ in self?.onEdit?() }, for: .touchUpInside)
        delete.addAction(UIAction { [weak self] _ in self?.onDelete?() }, for: .touchUpInside)
        releaseLabel.text = "Release to delete"; releaseLabel.textAlignment = .center
        releaseLabel.backgroundColor = .systemRed; releaseLabel.textColor = .white
        contentView.addSubview(releaseLabel); contentView.addSubview(face)
        for child in [header, open, symbol, eye] { face.addSubview(child) }
        header.isAccessibilityElement = false
        header.isUserInteractionEnabled = false
        header.trailingContentInset = 44
        symbol.showsMenuAsPrimaryAction = true
        eye.tintColor = EarthPalette.inkMuted
        eye.addAction(UIAction { [weak self] _ in self?.onVisibility?() }, for: .touchUpInside)
        open.addAction(UIAction { [weak self] _ in self?.onReveal?() }, for: .touchUpInside)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ category: BrowseCategory, tint: UIColor, shown: Bool, canToggle: Bool, editable: Bool, symbolMenu: UIMenu) {
        item = category.collectionID.map { PinnedListItem(id: $0, name: category.title) }
        header.configure(category: category, searchTitle: nil, tint: tint)
        open.accessibilityTraits = [.button, .header]
        open.accessibilityLabel = category.title + ", " + category.sourceLabel
        open.accessibilityValue = shown ? "Shown" : "Hidden"
        open.accessibilityIdentifier = "category-reveal-" + category.id
        symbol.menu = symbolMenu; symbol.accessibilityLabel = "Symbol for " + category.title
        symbol.accessibilityValue = category.exemplarOverride == nil ? "Original" : "Custom"
        symbol.accessibilityIdentifier = "category-symbol-settings-" + category.id
        eye.setImage(UIImage(systemName: shown ? "eye" : "eye.slash"), for: .normal)
        eye.accessibilityLabel = (shown ? "Hide " : "Show ") + category.title
        eye.accessibilityValue = shown ? "Shown" : "Hidden"
        eye.accessibilityIdentifier = "category-enabled-" + category.id
        eye.isEnabled = canToggle
        open.accessibilityCustomActions = editable && item != nil ? [
            UIAccessibilityCustomAction(name: "Edit name") { [weak self] _ in self?.onEdit?(); return true },
            UIAccessibilityCustomAction(name: "Edit glyphs") { [weak self] _ in self?.onEditMembers?(); return true },
            UIAccessibilityCustomAction(name: "Pin for moving") { [weak self] _ in self?.onPin?(); return true },
            UIAccessibilityCustomAction(name: "Delete") { [weak self] _ in self?.onDelete?(); return true }
        ] : []
        setOffset(0)
    }

    func setOffset(_ x: CGFloat, armed: Bool = false) {
        self.armed = armed; offset = x; setNeedsLayout(); layoutIfNeeded()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let b = contentView.bounds
        face.frame = b.offsetBy(dx: offset, dy: 0)
        header.frame = face.bounds
        symbol.frame = CGRect(x: 4, y: 0, width: 56, height: b.height)
        open.frame = CGRect(x: 60, y: 0, width: max(0, b.width - 104), height: b.height)
        eye.frame = CGRect(x: b.width - 44, y: 0, width: 44, height: b.height)
        edit.isHidden = offset <= 0
        delete.isHidden = offset >= 0 || armed
        releaseLabel.isHidden = !armed
        let width = min(Self.actionWidth, b.width / 4)
        edit.frame = CGRect(x: 0, y: 0, width: width, height: b.height)
        let trailingWidth = max(width, -offset)
        delete.frame = CGRect(x: b.width - trailingWidth, y: 0, width: trailingWidth, height: b.height)
        releaseLabel.frame = delete.frame
    }
}
