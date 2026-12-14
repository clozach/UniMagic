import UIKit

final class CollectionRowHold: UILongPressGestureRecognizer {
    private struct Sample {
        let time: TimeInterval
        let point: CGPoint
    }
    private var samples: [Sample] = []
    private var lastUpwardThrow: TimeInterval?
    private var releaseTime: TimeInterval?

    var hasRecentUpwardThrow: Bool {
        guard let releaseTime, let lastUpwardThrow else { return false }
        return releaseTime - lastUpwardThrow <= 0.16
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        samples.removeAll(keepingCapacity: true)
        lastUpwardThrow = nil
        releaseTime = nil
        sample(touches, event)
        super.touchesBegan(touches, with: event)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        sample(touches, event)
        super.touchesMoved(touches, with: event)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        sample(touches, event)
        releaseTime = touches.first?.timestamp
        super.touchesEnded(touches, with: event)
    }

    private func sample(_ touches: Set<UITouch>, _ event: UIEvent) {
        guard let touch = touches.first else { return }
        for value in event.coalescedTouches(for: touch) ?? [touch] {
            let current = Sample(time: value.timestamp, point: value.location(in: view?.window))
            if let previous = samples.last, current.time <= previous.time { continue }
            samples.removeAll { current.time - $0.time > 0.18 }
            if samples.contains(where: { previous in
                let rise = previous.point.y - current.point.y
                let dt = current.time - previous.time
                return rise >= 18 && rise >= 650 * dt && abs(current.point.x - previous.point.x) < rise * 0.8
            }) { lastUpwardThrow = current.time }
            samples.append(current)
        }
    }
}
