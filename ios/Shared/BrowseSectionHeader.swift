import UIKit

final class BrowseSectionHeader: UITableViewHeaderFooterView {
    static var height: CGFloat { max(46, UIFont.preferredFont(forTextStyle: .subheadline).lineHeight + UIFont.preferredFont(forTextStyle: .caption2).lineHeight + 8) }
    var trailingContentInset: CGFloat = 0
    let symbol = UILabel(), title = UILabel(), source = UILabel()
    private let tile = UIView(), wash = GradientView()
    private var tint = EarthPalette.marigold
    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        backgroundView = wash
        wash.gradient.startPoint = CGPoint(x: 0, y: 0.5); wash.gradient.endPoint = CGPoint(x: 1, y: 0.5)
        contentView.backgroundColor = .clear
        tile.layer.cornerRadius = 9; tile.layer.cornerCurve = .continuous
        tile.layer.borderWidth = 1
        symbol.textAlignment = .center; symbol.adjustsFontSizeToFitWidth = true; symbol.minimumScaleFactor = 0.2
        let serif = UIFont.preferredFont(forTextStyle: .subheadline)
        title.font = serif.fontDescriptor.withDesign(.serif).flatMap { $0.withSymbolicTraits(.traitBold) }.map { UIFont(descriptor: $0, size: 0) } ?? serif
        source.font = .preferredFont(forTextStyle: .caption2)
        title.adjustsFontForContentSizeCategory = true; source.adjustsFontForContentSizeCategory = true
        title.textColor = EarthPalette.ink; symbol.textColor = EarthPalette.tileInk; source.textColor = EarthPalette.inkMuted
        [tile, symbol, title, source].forEach { contentView.addSubview($0) }
        isAccessibilityElement = true; accessibilityTraits = .header
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: BrowseSectionHeader, _) in self.paint() }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    private func paint() {
        wash.gradient.colors = [EarthPalette.blend(EarthPalette.paperRaised, tint, 0.42), EarthPalette.blend(EarthPalette.paperRaised, tint, 0.1), EarthPalette.paperRaised].map { $0.resolvedColor(with: traitCollection).cgColor }
        wash.gradient.locations = [0, 0.45, 1]
        tile.backgroundColor = tint
        tile.layer.borderColor = EarthPalette.tileInk.withAlphaComponent(0.18).cgColor
    }
    private func artwork(_ name: String) {
        let attachment = NSTextAttachment()
        attachment.image = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .medium))?.withTintColor(EarthPalette.tileInk)
        attachment.bounds = CGRect(x: 0, y: -3, width: 22, height: 22)
        symbol.attributedText = NSAttributedString(attachment: attachment)
    }
    func configure(category: BrowseCategory?, searchTitle: String?, tint: UIColor) {
        self.tint = tint
        if let category {
            if case .customFont(let legacy) = category.exemplar { artwork(CategoryIcon.systemName(for: legacy)) }
            else {
                symbol.attributedText = nil
                let display = GlyphDisplay.label(symbol: category.symbol)
                symbol.text = display
                symbol.font = display.hasPrefix("U+") ? .monospacedSystemFont(ofSize: 10, weight: .medium) : GlyphDisplay.font(for: category.symbol, size: 20)
            }
            title.text = category.title; source.text = category.sourceLabel
            accessibilityLabel = category.title + ", " + category.sourceLabel
            accessibilityIdentifier = "browse-header-" + category.id
        } else {
            artwork("sparkles")
            title.text = searchTitle; source.text = nil
            accessibilityLabel = searchTitle; accessibilityIdentifier = "browse-search-header"
        }
        paint(); setNeedsLayout()
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        tile.frame = CGRect(x: 12, y: (bounds.height - 34) / 2, width: 42, height: 34)
        symbol.frame = tile.frame.insetBy(dx: 3, dy: 2)
        let x: CGFloat = 66
        let titleHeight = title.font.lineHeight
        title.frame = CGRect(x: x, y: source.text == nil ? (bounds.height - titleHeight) / 2 : 4, width: max(0, bounds.width - x - 12 - trailingContentInset), height: titleHeight)
        source.frame = CGRect(x: x, y: titleHeight + 4, width: max(0, bounds.width - x - 12 - trailingContentInset), height: source.font.lineHeight)
    }
}
