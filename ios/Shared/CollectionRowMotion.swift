import UIKit

@MainActor final class CollectionRowMotion {
    private unowned let owner: PinnedRowsController
    private var carried: [String: UILabel] = [:]
    private let carrier = UIView()
    private struct Flight {
        let label: UILabel
        let origin: CGRect
        let start: CFTimeInterval
    }
    private var flights: [String: Flight] = [:]
    private var clock: CADisplayLink?

    init(_ owner: PinnedRowsController) {
        self.owner = owner
        carrier.isUserInteractionEnabled = false
        carrier.accessibilityElementsHidden = true
    }

    func opacity(for id: String) -> Float {
        if carried[id] != nil { return 0 }
        guard let flight = flights[id] else { return 1 }
        return Float(min(1, max(0, (CACurrentMediaTime() - flight.start - 0.24) / 0.09)))
    }

    private func makeLabel(_ name: String) -> UILabel {
        let label = UILabel()
        label.text = name
        label.textColor = EarthPalette.ink
        label.backgroundColor = EarthPalette.paperRaised
        label.textAlignment = .center
        label.font = .preferredFont(forTextStyle: .headline)
        label.layer.cornerRadius = 12
        label.clipsToBounds = true
        label.isUserInteractionEnabled = false
        label.isAccessibilityElement = false
        return label
    }

    func lift(_ items: [PinnedListItem], at point: CGPoint) {
        owner.view.addSubview(carrier)
        carrier.center = point
        for (offset, item) in items.enumerated().reversed() {
            let previous = flights.removeValue(forKey: item.id)
            let source = previous?.label.frame ?? owner.restingFrame(for: item)
            previous?.label.removeFromSuperview()
            guard let source else { continue }
            let label = makeLabel(item.name)
            carrier.addSubview(label)
            label.frame = owner.view.convert(source, to: carrier)
            carried[item.id] = label
            if offset == 0 && items.count > 1 { label.text = "\(items.count) collections" }
            let width = min(max(80, label.intrinsicContentSize.width + 24), owner.view.bounds.width - 12)
            let changes = {
                label.bounds.size = CGSize(width: width, height: 44)
                label.center = .zero
                label.alpha = offset == 0 ? 1 : 0
            }
            if UIAccessibility.isReduceMotionEnabled { changes() }
            else {
                UIView.animate(withDuration: 0.19, delay: 0, usingSpringWithDamping: 0.78,
                               initialSpringVelocity: 0, options: [.allowUserInteraction], animations: changes)
            }
        }
        owner.refreshMotionOpacity()
    }

    func track(_ point: CGPoint) { carrier.center = point }

    func settle(_ ids: Set<String>, change: () -> Void) {
        let moving = owner.items.filter { ids.contains($0.id) }
        for item in moving {
            let held = carried.removeValue(forKey: item.id)
            let old = flights.removeValue(forKey: item.id)
            let label = held ?? old?.label ?? makeLabel(item.name)
            let origin: CGRect?
            if held != nil {
                origin = carrier.convert(label.layer.presentation()?.frame ?? label.frame, to: owner.view)
            } else {
                origin = old?.label.frame ?? owner.restingFrame(for: item)
            }
            label.layer.removeAllAnimations()
            label.removeFromSuperview()
            guard let origin, !UIAccessibility.isReduceMotionEnabled else { continue }
            label.text = item.name
            label.alpha = 1
            owner.view.addSubview(label)
            label.frame = origin
            flights[item.id] = Flight(label: label, origin: origin, start: CACurrentMediaTime())
        }
        carrier.removeFromSuperview()
        change()
        owner.refreshMotionOpacity()
        if !flights.isEmpty, clock == nil {
            let link = CADisplayLink(target: self, selector: #selector(advance))
            clock = link
            link.add(to: .main, forMode: .common)
        }
    }

    @objc private func advance() {
        let now = CACurrentMediaTime()
        for (id, flight) in flights {
            guard let item = owner.itemByID[id], var target = owner.restingFrame(for: item) else {
                flight.label.removeFromSuperview(); flights.removeValue(forKey: id); continue
            }
            let bounds = owner.view.bounds
            target.origin.x = min(bounds.maxX, max(bounds.minX - target.width, target.minX))
            target.origin.y = min(bounds.maxY, max(bounds.minY - target.height, target.minY))
            let elapsed = now - flight.start
            let progress = 1 - pow(1 - min(1, elapsed / 0.33), 3)
            let start = flight.origin
            flight.label.frame = CGRect(x: start.minX + (target.minX - start.minX) * progress,
                                        y: start.minY + (target.minY - start.minY) * progress,
                                        width: start.width + (target.width - start.width) * progress,
                                        height: start.height + (target.height - start.height) * progress)
            let landed = opacity(for: id)
            flight.label.alpha = 1 - CGFloat(landed)
            owner.motionView(for: id)?.layer.opacity = landed
            if elapsed >= 0.33 { flight.label.removeFromSuperview(); flights.removeValue(forKey: id) }
        }
        if flights.isEmpty { clock?.invalidate(); clock = nil }
    }

    func reset() {
        clock?.invalidate(); clock = nil
        for face in carried.values { face.removeFromSuperview() }
        for flight in flights.values { flight.label.removeFromSuperview() }
        carried.removeAll(); flights.removeAll()
        carrier.removeFromSuperview()
        owner.refreshMotionOpacity()
    }
}
