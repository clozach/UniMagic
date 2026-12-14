import SwiftUI
import UIKit

final class IndexedBrowserContainer: UIView {
    let table = GlyphIndexTableView(frame: .zero, style: .plain)
    let chooser = HatChooser()
    var openChooser: (() -> Void)?
    var searchSubmitted: (() -> Void)?
    private let glow = GradientView(), stage = GradientView(), stageGlow = GradientView(), stageMask = GradientView()
    private let glowMask = GradientView(), stageGlowMask = GradientView()
    private var exemplar: CategoryExemplar?
    var isKeyboard = false
    private var tint = EarthPalette.marigold, tintIndex = -1
    var mouth: CGPoint { convert(chooser.mouth, from: chooser) }
    override init(frame: CGRect) {
        super.init(frame: frame)
        [glow, table, stage, chooser].forEach { addSubview($0) }
        stage.addSubview(stageGlow); stage.mask = stageMask
        glow.mask = glowMask; stageGlow.mask = stageGlowMask
        stageMask.gradient.colors = [UIColor.clear.cgColor, UIColor.black.cgColor, UIColor.black.cgColor]
        [glowMask, stageGlowMask].forEach { $0.gradient.colors = [UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor, UIColor.clear.cgColor] }
        [glow, stageGlow].forEach { $0.gradient.type = .radial; $0.gradient.locations = [0, 0.1, 0.38, 0.72, 1] }
        chooser.accessibilityIdentifier = "browse-category"
        chooser.accessibilityHint = "Opens the category chooser"
        chooser.addTarget(self, action: #selector(pressed), for: .touchUpInside)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: IndexedBrowserContainer, _) in self.paint() }
        NotificationCenter.default.addObserver(self, selector: #selector(submitted), name: .glyphSearchSubmitted, object: nil)
        paint()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    @objc private func pressed() { window?.endEditing(true); openChooser?() }
    @objc private func submitted() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.searchSubmitted?() }
    }
    private func paint() {
        let dark = traitCollection.userInterfaceStyle == .dark
        let core = dark ? tint : EarthPalette.blend(tint, .white, 0.5)
        let stops: [(UIColor, CGFloat)] = [(core, dark ? 0.6 : 0.85), (tint, dark ? 0.4 : 0.55), (tint, dark ? 0.18 : 0.26), (tint, dark ? 0.07 : 0.1), (tint, 0)]
        let colors = stops.map { $0.0.resolvedColor(with: traitCollection).withAlphaComponent($0.1).cgColor }
        glow.gradient.colors = colors; stageGlow.gradient.colors = colors
        setNeedsLayout()
    }
    override func didMoveToWindow() { super.didMoveToWindow(); setNeedsLayout() }
    func update(category: BrowseCategory?, tintIndex next: Int) {
        if next != tintIndex {
            let animated = tintIndex >= 0 && window != nil
            tintIndex = next; tint = EarthPalette.tesserae[next % EarthPalette.tesserae.count]
            if animated {
                for view in [glow, stageGlow] { UIView.transition(with: view, duration: 0.35, options: [.transitionCrossDissolve, .allowUserInteraction]) { self.paint() } }
            } else { paint() }
        }
        chooser.accessibilityLabel = category.map { "Category: " + $0.title } ?? "Choose category"
        let next = category?.exemplar
        guard exemplar != next else { return }
        exemplar = next
        show(next, animated: window != nil && !UIAccessibility.isReduceMotionEnabled)
    }
    private func show(_ next: CategoryExemplar?, animated: Bool) {
        let size = chooser.metrics.glyph
        let font: UIFont, display: String
        if case .customFont = next { font = .systemFont(ofSize: size); display = "" }
        else {
            display = GlyphDisplay.label(symbol: next?.symbol ?? "")
            font = display.hasPrefix("U+") ? .monospacedSystemFont(ofSize: 11, weight: .medium) : GlyphDisplay.font(for: next?.symbol ?? "", size: size)
        }
        chooser.accessibilityValue = display != next?.symbol ? display : nil
        if case .customFont(let symbol) = next {
            chooser.icon.image = UIImage(systemName: CategoryIcon.systemName(for: symbol), withConfiguration: UIImage.SymbolConfiguration(pointSize: size - 2, weight: .medium))
        } else { chooser.icon.image = next == nil ? UIImage(systemName: "line.3.horizontal.decrease") : nil }
        let update = { self.chooser.label.font = font; self.chooser.label.text = display }
        if animated {
            UIView.transition(with: chooser, duration: 0.18, options: [.transitionCrossDissolve, .allowUserInteraction], animations: update)
        } else { update() }
    }
    private func aim(_ view: GradientView) {
        let size = view.bounds.size, center = view.convert(mouth, from: self)
        guard size.width > 0, size.height > 0 else { return }
        let reach = CGSize(width: traitCollection.verticalSizeClass == .compact ? bounds.width / 2 : bounds.width * 0.7, height: min(bounds.height * 0.9, 560))
        view.gradient.startPoint = CGPoint(x: center.x / size.width, y: center.y / size.height)
        view.gradient.endPoint = CGPoint(x: (center.x + reach.width) / size.width, y: (center.y + reach.height) / size.height)
    }
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hit = super.hitTest(point, with: event) else { return nil }
        if isKeyboard { return hit }
        if hit === chooser || stage.isHidden || point.y < chooser.frame.minY - 2 { return hit }
        return table
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        table.frame = bounds; glow.frame = bounds
        if isKeyboard {
            chooser.isHidden = true; stage.isHidden = true; glow.isHidden = true
            return
        }
        let metrics = HatChooser.Metrics.fitting(height: bounds.height, compact: traitCollection.verticalSizeClass == .compact)
        if chooser.metrics != metrics { chooser.metrics = metrics; show(exemplar, animated: false) }
        let size = metrics.size, bottom = bounds.height - safeAreaInsets.bottom, cramped = bounds.height < HatChooser.Metrics.cramped
        stage.isHidden = cramped
        chooser.frame = CGRect(x: cramped ? bounds.width - safeAreaInsets.right - size.width - 8 : ((bounds.width - size.width) / 2).rounded(), y: max(0, bottom - size.height - 4), width: size.width, height: size.height)
        chooser.layoutIfNeeded()
        let top = max(0, chooser.frame.minY - 2 - metrics.fade)
        stage.frame = CGRect(x: 0, y: top, width: bounds.width, height: bounds.height - top)
        if let window, window.bounds.height > 0 {
            let span = stage.convert(stage.bounds, to: window)
            stage.gradient.colors = (0...4).map { EarthPalette.backdrop(at: (span.minY + span.height * CGFloat($0) / 4) / window.bounds.height).resolvedColor(with: traitCollection).cgColor }
        }
        stageMask.frame = stage.bounds
        stageMask.gradient.locations = [0, NSNumber(value: Double(metrics.fade / max(1, stage.bounds.height))), 1]
        stageGlow.frame = CGRect(x: 0, y: -top, width: bounds.width, height: bounds.height)
        aim(glow); aim(stageGlow)
        let ebb = [mouth.y + metrics.hat.height * 0.3, mouth.y + metrics.hat.height * 0.86].map { NSNumber(value: Double(min(1, $0 / max(1, bounds.height)))) }
        for mask in [glowMask, stageGlowMask] { mask.frame = bounds; mask.gradient.locations = [0, ebb[0], ebb[1], 1] }
        let inset = cramped ? 0 : max(0, bottom - top)
        if table.contentInset.bottom != inset { table.contentInset.bottom = inset; table.verticalScrollIndicatorInsets.bottom = inset }
    }
}
