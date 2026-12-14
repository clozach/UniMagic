import UIKit

final class CollectionManagerShelf: UIView {
    private let rail = UIButton(type: .system)
    private let scroll = UIScrollView()
    private let chips = UIStackView()
    private var ids: [String] = []
    private var activeChip: String?
    private var itemViews = [String: UIView]()
    var unpin: (String) -> Void = { _ in }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = EarthPalette.paperRaised; clipsToBounds = true
        let bar = UIView()
        bar.backgroundColor = EarthPalette.accent; bar.layer.cornerRadius = 3
        bar.translatesAutoresizingMaskIntoConstraints = false; bar.isUserInteractionEnabled = false
        rail.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.widthAnchor.constraint(equalToConstant: 6), bar.heightAnchor.constraint(equalToConstant: 32),
            bar.centerXAnchor.constraint(equalTo: rail.centerXAnchor), bar.centerYAnchor.constraint(equalTo: rail.centerYAnchor)
        ])
        rail.accessibilityLabel = "Move pinned collections together"
        rail.accessibilityHint = "Drag the group onto a highlighted gap, or activate a gap in the list"
        rail.accessibilityIdentifier = "collection-magnet-group"
        rail.addAction(UIAction { _ in UIAccessibility.post(notification: .announcement, argument: "Drag down to a gap, or tap a gap to move the pinned collections.") }, for: .touchUpInside)
        addSubview(rail); addSubview(scroll)
        scroll.showsHorizontalScrollIndicator = false; scroll.addSubview(chips)
        chips.axis = .horizontal; chips.spacing = 4; chips.alignment = .center
        chips.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            chips.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 4),
            chips.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -6),
            chips.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            chips.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            chips.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override var intrinsicContentSize: CGSize { CGSize(width: UIView.noIntrinsicMetric, height: ids.isEmpty ? 0 : 60) }
    override func layoutSubviews() {
        super.layoutSubviews()
        let width: CGFloat = ids.count > 1 ? 44 : 0
        rail.frame = CGRect(x: 0, y: 0, width: width, height: bounds.height)
        rail.isHidden = width == 0
        scroll.frame = CGRect(x: width, y: 0, width: bounds.width - width, height: bounds.height)
    }
    func show(_ items: [PinnedListItem]) {
        ids = items.map(\.id)
        if let activeChip, !ids.contains(activeChip) { self.activeChip = nil }
        for child in chips.arrangedSubviews { child.removeFromSuperview() }
        itemViews.removeAll()
        for item in items {
            let chip = UIButton(type: .system)
            var style = UIButton.Configuration.tinted()
            style.title = item.name; style.baseForegroundColor = EarthPalette.ink; style.baseBackgroundColor = EarthPalette.accent
            style.cornerStyle = .capsule; style.contentInsets = NSDirectionalEdgeInsets(top: 7, leading: 13, bottom: 7, trailing: 13)
            chip.configuration = style
            chip.accessibilityLabel = item.name + ", pinned"
            chip.accessibilityIdentifier = "collection-magnet-" + item.id
            chip.accessibilityCustomActions = [UIAccessibilityCustomAction(name: "Deselect") { [weak self] _ in self?.unpin(item.id); return true }]
            let wrap = UIView(), remove = UIButton(type: .system)
            chips.addArrangedSubview(wrap)
            wrap.addSubview(chip); wrap.addSubview(remove); chip.translatesAutoresizingMaskIntoConstraints = false
            remove.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                chip.leadingAnchor.constraint(equalTo: wrap.leadingAnchor), chip.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -8),
                chip.centerYAnchor.constraint(equalTo: wrap.centerYAnchor),
                wrap.heightAnchor.constraint(equalTo: chips.heightAnchor),
                remove.trailingAnchor.constraint(equalTo: wrap.trailingAnchor), remove.topAnchor.constraint(equalTo: wrap.topAnchor),
                remove.widthAnchor.constraint(equalToConstant: 34), remove.heightAnchor.constraint(equalToConstant: 34)
            ])
            remove.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
            remove.tintColor = EarthPalette.ink
            remove.accessibilityLabel = "Deselect " + item.name; remove.accessibilityIdentifier = "collection-unpin-" + item.id
            remove.isHidden = activeChip != item.id
            remove.addAction(UIAction { [weak self] _ in self?.unpin(item.id) }, for: .touchUpInside)
            chip.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                activeChip = activeChip == item.id ? nil : item.id
                for (id, view) in itemViews { view.subviews.last?.isHidden = id != activeChip }
            }, for: .touchUpInside)
            itemViews[item.id] = wrap
        }
        isHidden = ids.isEmpty
        invalidateIntrinsicContentSize(); setNeedsLayout()
    }
    func chip(for id: String) -> UIView? { itemViews[id]?.subviews.first }

    func selection(at point: CGPoint) -> Set<String>? {
        if !rail.isHidden && rail.frame.contains(point) { return Set(ids) }
        for (id, wrap) in itemViews where wrap.bounds.contains(convert(point, to: wrap)) { return [id] }
        return nil
    }
    func canDrag(from point: CGPoint, velocity: CGPoint) -> Bool {
        guard selection(at: point) != nil else { return false }
        if !rail.isHidden && rail.frame.contains(point) { return true }
        return scroll.contentSize.width <= scroll.bounds.width || abs(velocity.y) > abs(velocity.x)
    }
}
