import UIKit

final class BrowseGlyphRowCell: UITableViewCell {
    private var tiles: [GlyphTile] = []
    private var items: [PickerGlyphItem?] = []
    var pick: ((PickerGlyphItem) -> Void)?
    var details: ((PickerGlyphItem) -> Void)?
    var hasGlyphs: Bool { tiles.contains { !$0.isHidden } }

    func configure(items: [PickerGlyphItem?], columns: Int, inserts: Bool, enabled: Bool, showSelectionBoxes: Bool) {
        self.items = items
        if tiles.count != columns {
            for tile in tiles { tile.removeFromSuperview() }
            tiles = (0..<columns).map { index in
                let tile = GlyphTile()
                tile.tag = index
                tile.addTarget(self, action: #selector(picked(_:)), for: .touchUpInside)
                tile.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(held(_:))))
                tile.accessibilityCustomActions = [UIAccessibilityCustomAction(name: "Details") { [weak self] _ in
                    guard let self, let item = self.item(index) else { return false }
                    self.details?(item); return true
                }]
                contentView.addSubview(tile)
                return tile
            }
            setNeedsLayout()
        }
        for (index, tile) in tiles.enumerated() {
            guard let item = item(index) else { tile.isHidden = true; continue }
            tile.isHidden = false; tile.isEnabled = enabled
            let glyph = item.glyph, label = GlyphDisplay.label(glyph)
            let shape = GlyphDisplay.showsShape(glyph.symbol)
            tile.face.show(label, font: shape ? GlyphDisplay.font(for: glyph.symbol, size: 30) : .preferredFont(forTextStyle: .caption1),
                           outlined: shape && showSelectionBoxes)
            tile.accessibilityLabel = glyph.name
            tile.accessibilityHint = inserts ? "Inserts character" : "Copies character"
            tile.accessibilityIdentifier = "glyph-" + glyph.id
        }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        guard !tiles.isEmpty else { return }
        let width = (contentView.bounds.width - 16 - CGFloat(tiles.count - 1) * 4) / CGFloat(tiles.count)
        for (index, tile) in tiles.enumerated() {
            tile.frame = CGRect(x: 8 + CGFloat(index) * (width + 4), y: 0, width: max(0, width), height: contentView.bounds.height)
        }
    }
    private func item(_ index: Int) -> PickerGlyphItem? { items.indices.contains(index) ? items[index] : nil }
    @objc private func picked(_ tile: GlyphTile) {
        guard let item = item(tile.tag) else { return }
        pick?(item)
        if let window { Sparkle.burst(in: window, at: contentView.convert(tile.center, to: window)) }
    }
    func emanate(from origin: CGPoint, reach: CGFloat) {
        for tile in tiles where !tile.isHidden {
            let dx = origin.x - tile.center.x, dy = origin.y - tile.center.y, rest = tile.alpha
            tile.transform = CGAffineTransform(translationX: dx * 0.3, y: dy * 0.3).scaledBy(x: 0.3, y: 0.3); tile.alpha = 0
            UIView.animate(withDuration: 0.5, delay: Double(min(1, hypot(dx, dy) / max(1, reach))) * 0.22, usingSpringWithDamping: 0.78, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
                tile.transform = .identity; tile.alpha = rest
            }
        }
    }
    @objc private func held(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, let tile = recognizer.view as? GlyphTile, let item = item(tile.tag) else { return }
        details?(item)
    }
}
