import UIKit

final class GradientView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    var gradient: CAGradientLayer { layer as! CAGradientLayer }
    override init(frame: CGRect) { super.init(frame: frame); isUserInteractionEnabled = false }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

extension Notification.Name {
    static let glyphSearchSubmitted = Notification.Name("unimagic.glyph-search-submitted")
}

enum Sparkle {
    static func path(in rect: CGRect) -> CGPath {
        let path = CGMutablePath(), center = CGPoint(x: rect.midX, y: rect.midY), pinch: CGFloat = 0.16
        let tips = [CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.midY), CGPoint(x: rect.midX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.midY)]
        path.move(to: tips[0])
        for index in 1...4 {
            let tip = tips[index % 4], previous = tips[index - 1]
            path.addQuadCurve(to: tip, control: CGPoint(x: center.x + (previous.x + tip.x - 2 * center.x) * pinch, y: center.y + (previous.y + tip.y - 2 * center.y) * pinch))
        }
        path.closeSubpath()
        return path
    }
    static func star(size: CGFloat, color: UIColor, traits: UITraitCollection) -> CAShapeLayer {
        let star = CAShapeLayer()
        star.bounds = CGRect(x: 0, y: 0, width: size, height: size)
        star.path = path(in: star.bounds); star.fillColor = color.resolvedColor(with: traits).cgColor
        return star
    }
    static func burst(in view: UIView, at point: CGPoint) {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let count = Int.random(in: 9...12), turn = CGFloat.random(in: 0..<(2 * .pi))
        for index in 0..<count {
            let star = star(size: .random(in: 9...22), color: EarthPalette.tesserae.randomElement() ?? EarthPalette.marigold, traits: view.traitCollection)
            let angle = turn + (CGFloat(index) + .random(in: -0.35...0.35)) / CGFloat(count) * 2 * .pi
            let reach = CGFloat.random(in: 46...92), spin = CGFloat.random(in: -1.2...1.2)
            let end = CGPoint(x: point.x + cos(angle) * reach, y: point.y + sin(angle) * reach)
            star.position = end; star.opacity = 0
            view.layer.addSublayer(star)
            let move = CABasicAnimation(keyPath: "position"); move.fromValue = point; move.toValue = end
            let fade = CAKeyframeAnimation(keyPath: "opacity"); fade.values = [0, 1, 1, 0]; fade.keyTimes = [0, 0.18, 0.6, 1]
            let grow = CAKeyframeAnimation(keyPath: "transform.scale"); grow.values = [0.2, 1.1, 0.6]
            let twirl = CABasicAnimation(keyPath: "transform.rotation.z"); twirl.fromValue = 0; twirl.toValue = spin
            let group = CAAnimationGroup(); group.animations = [move, fade, grow, twirl]; group.duration = .random(in: 0.6...0.95)
            group.timingFunction = CAMediaTimingFunction(name: .easeOut)
            CATransaction.begin(); CATransaction.setCompletionBlock { star.removeFromSuperlayer() }
            star.add(group, forKey: nil); CATransaction.commit()
        }
    }
}
