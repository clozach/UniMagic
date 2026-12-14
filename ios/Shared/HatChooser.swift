import UIKit

final class HatChooser: UIControl {
    struct Metrics: Equatable {
        let hat: CGSize, float: CGFloat, glyph: CGFloat
        static let regular = Metrics(hat: CGSize(width: 104, height: 68), float: 26, glyph: 23)
        static let compact = Metrics(hat: CGSize(width: 92, height: 60), float: 24, glyph: 21)
        static let tiny = Metrics(hat: CGSize(width: 58, height: 38), float: 18, glyph: 15)
        static func fitting(height: CGFloat, compact: Bool) -> Metrics { height < cramped ? tiny : compact ? self.compact : regular }
        static let cramped: CGFloat = 200
        var fade: CGFloat { min(44, hat.height * 0.55) }
        var size: CGSize { CGSize(width: hat.width, height: hat.height + float) }
    }
    var metrics = Metrics.regular { didSet { setNeedsLayout() } }
    let label = UILabel(), icon = UIImageView()
    private let hat = UIImageView(image: UIImage(named: "Hat")), shadow = GradientView()
    private var stars: [CAShapeLayer] = []
    private static let constellation: [(x: CGFloat, y: CGFloat, size: CGFloat, color: UIColor)] = [
        (-43, -14, 9, EarthPalette.marigold), (42, -23, 7, EarthPalette.coral), (-32, -37, 5, EarthPalette.powder), (60, -11, 5, EarthPalette.marigold)]
    var mouth: CGPoint { CGPoint(x: bounds.width * 0.52, y: metrics.float + metrics.hat.height * 0.13) }
    var anchor: CGRect { CGRect(x: bounds.midX - 22, y: 0, width: 44, height: metrics.float) }
    override init(frame: CGRect) {
        super.init(frame: frame)
        hat.contentMode = .scaleAspectFit
        shadow.gradient.type = .radial
        shadow.gradient.startPoint = CGPoint(x: 0.5, y: 0.5); shadow.gradient.endPoint = CGPoint(x: 1, y: 1)
        label.textAlignment = .center; label.textColor = EarthPalette.ink
        label.numberOfLines = 1; label.adjustsFontSizeToFitWidth = true; label.minimumScaleFactor = 0.2
        icon.contentMode = .center; icon.tintColor = EarthPalette.ink
        [shadow, hat, label, icon].forEach { $0.isUserInteractionEnabled = false; addSubview($0) }
        isAccessibilityElement = true; accessibilityTraits = .button
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: HatChooser, _) in self.paint() }
        paint()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.6 : 1 } }
    private func paint() {
        let dark = traitCollection.userInterfaceStyle == .dark
        shadow.gradient.colors = [UIColor.black.withAlphaComponent(dark ? 0.5 : 0.2).cgColor, UIColor.black.withAlphaComponent(0).cgColor]
        stars.forEach { $0.removeFromSuperlayer() }
        stars = Self.constellation.map { Sparkle.star(size: $0.size, color: $0.color, traits: traitCollection) }
        stars.forEach { $0.opacity = 0.75; layer.addSublayer($0) }
        setNeedsLayout()
    }
    private func twinkle() {
        for (index, star) in stars.enumerated() {
            let pulse = CAKeyframeAnimation(keyPath: "opacity")
            pulse.values = [0.75, 0.15, 1, 0.75]; pulse.duration = 0.9; pulse.beginTime = CACurrentMediaTime() + Double(index) * 0.12
            star.add(pulse, forKey: "twinkle")
        }
    }
    func puff() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        twinkle()
        hat.transform = CGAffineTransform(scaleX: 1.07, y: 0.9)
        UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState]) { self.hat.transform = .identity }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        let size = metrics.hat, scale = size.width / Metrics.regular.hat.width
        hat.bounds = CGRect(origin: .zero, size: size)
        hat.center = CGPoint(x: bounds.midX, y: metrics.float + size.height / 2)
        shadow.frame = CGRect(x: size.width * 0.12, y: metrics.float + size.height * 0.84, width: size.width * 0.84, height: size.height * 0.2)
        let box = CGRect(x: mouth.x - 24, y: -2, width: 48, height: metrics.float + 12)
        label.frame = box; icon.frame = box
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (star, spot) in zip(stars, Self.constellation) { star.position = CGPoint(x: mouth.x + spot.x * scale, y: mouth.y + spot.y * scale) }
        CATransaction.commit()
    }
}
