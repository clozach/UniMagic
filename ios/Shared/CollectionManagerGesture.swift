import UIKit

struct CollectionManagerDrag {
    let ids: Set<String>
    let fromShelf: Bool
    let start: CGPoint
    let began: CFTimeInterval
    var point: CGPoint
    var moved = false
    var edgeVelocity: CGFloat = 0
}

extension PinnedRowsController {
    func closeSwipe() {
        openCell?.setOffset(0); openCell = nil
    }
    @objc func handleSwipe(_ gesture: UIPanGestureRecognizer) {
        if gesture.state == .began {
            let pt = gesture.location(in: table)
            guard let path = table.indexPathForRow(at: pt), path.section == customSection, let cell = table.cellForRow(at: path) as? CollectionManagerCell else { return }
            if cell !== openCell { closeSwipe() }; openCell = cell; swipeStart = cell.offset
            view.endEditing(true)
        }
        guard let cell = openCell, let item = cell.item else { return }
        let width = cell.bounds.width, unit = min(CollectionManagerCell.actionWidth, width / 4)
        let raw = swipeStart + gesture.translation(in: table).x
        let x = max(-width, min(unit, raw))
        let full = width * 0.78
        switch gesture.state {
        case .began, .changed:
            if x <= -full && cell.offset > -full { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
            cell.setOffset(x, armed: x <= -full)
        case .ended:
            if x <= -full { openCell = nil; _ = model?.deleteCollection(item.id); return }
            let snap: CGFloat
            if x < -unit * 0.45 { snap = -unit }
            else if x >= unit * 0.45 { snap = unit }
            else { snap = 0 }
            UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.18) { cell.setOffset(snap) }
            if snap == 0 { openCell = nil }
        case .cancelled, .failed: closeSwipe()
        default: break
        }
    }

    @objc func handleHold(_ gesture: UILongPressGestureRecognizer) {
        let pt = gesture.location(in: view)
        switch gesture.state {
        case .began:
            let loc = gesture.location(in: table)
            guard let path = table.indexPathForRow(at: loc), path.section == customSection, case .item(let item) = rows[path.row] else { return }
            closeSwipe(); view.endEditing(true); lift([item.id], at: pt, shelf: false)
        case .changed: trackDrag(pt)
        case .ended: trackDrag(pt); finishDrag(at: pt)
        case .cancelled, .failed: returnToRest()
        default: break
        }
    }

    @objc func handleShelfDrag(_ gesture: UIPanGestureRecognizer) {
        let pt = gesture.location(in: view)
        switch gesture.state {
        case .began:
            let delta = gesture.translation(in: shelf)
            let origin = gesture.location(in: shelf)
            guard let ids = shelf.selection(at: CGPoint(x: origin.x - delta.x, y: origin.y - delta.y)) else { return }
            lift(ids, at: pt, shelf: true)
        case .changed: trackDrag(pt)
        case .ended: trackDrag(pt); finishDrag(at: pt)
        case .cancelled, .failed: returnToRest()
        default: break
        }
    }

    func lift(_ ids: Set<String>, at point: CGPoint, shelf fromShelf: Bool) {
        motion.lift(items.filter { ids.contains($0.id) }, at: point)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        let now = CACurrentMediaTime()
        drag = CollectionManagerDrag(ids: ids, fromShelf: fromShelf, start: point, began: now, point: point)
        if pinned.isEmpty { redraw() }
        let clock = CADisplayLink(target: self, selector: #selector(scrollAtEdge(_:)))
        edgeClock = clock; clock.add(to: .main, forMode: .common)
    }

    func trackDrag(_ point: CGPoint) {
        guard var gesture = drag else { return }
        let now = CACurrentMediaTime()
        let travel = hypot(point.x - gesture.start.x, point.y - gesture.start.y)
        // A steadier, longer hold tolerates more thumb drift before it becomes a drag.
        let tolerance = min(16, 8 + CGFloat(now - gesture.began) * 5)
        if travel > tolerance { gesture.moved = true }
        motion.track(point)
        gesture.point = point; drag = gesture
        highlightTarget()
    }

    func finishDrag(at point: CGPoint) {
        guard let gesture = drag else { return }
        let flung = !gesture.fromShelf && gesture.start.y - point.y > 46
            && abs(point.x - gesture.start.x) < (gesture.start.y - point.y) * 0.8
            && hold.hasRecentUpwardThrow
        let shouldPin = !gesture.fromShelf && (!gesture.moved || flung || shelf.frame.contains(point))
        let target = activeGap.flatMap { rows.indices.contains($0) ? rows[$0] : nil }
        stopTracking()
        if shouldPin { pin(gesture.ids) }
        else if case .gap(let before) = target { place(gesture.ids, before: before) }
        else { motion.settle(gesture.ids) { redraw() } }
    }
    private func returnToRest() {
        guard let gesture = drag else { return }
        stopTracking()
        motion.settle(gesture.ids) { redraw() }
    }
    func stopTracking() {
        edgeClock?.invalidate(); edgeClock = nil
        drag = nil; activeGap = nil
    }
    private func highlightTarget() {
        let old = activeGap; activeGap = nil
        if let gesture = drag, (gesture.moved || gesture.fromShelf), table.frame.contains(gesture.point) {
            let y = view.convert(gesture.point, to: table).y
            let gaps = (table.indexPathsForVisibleRows ?? []).filter { path in
                guard path.section == customSection, case .gap(let before) = rows[path.row] else { return false }
                return !gesture.ids.contains(before ?? "")
            }
            if !gaps.isEmpty, table.indexPathForRow(at: CGPoint(x: 12, y: y))?.section == customSection, let path = gaps.min(by: { abs(table.rectForRow(at: $0).midY - y) < abs(table.rectForRow(at: $1).midY - y) }) {
                activeGap = path.row
            }
        }
        guard old != activeGap else { return }
        for i in [old, activeGap].compactMap({ $0 }) {
            let bar = table.cellForRow(at: IndexPath(row: i, section: customSection))?.contentView.viewWithTag(103)
            bar?.backgroundColor = EarthPalette.accent.withAlphaComponent(i == activeGap ? 1 : 0.40)
            bar?.transform = i == activeGap ? CGAffineTransform(scaleX: 1, y: 2) : .identity
        }
    }
    @objc private func scrollAtEdge(_ clock: CADisplayLink) {
        guard var gesture = drag, gesture.moved || gesture.fromShelf else { return }
        let frame = table.frame
        let band = min(88, frame.height * 0.18)
        guard band > 1 else { return }
        let top = max(0, min(1, (frame.minY + band - gesture.point.y) / band))
        let bottom = max(0, min(1, (gesture.point.y - (frame.maxY - band)) / band))
        let travel = abs(gesture.point.y - gesture.start.y)
        let target: CGFloat = travel < 38 ? 0 : (bottom * bottom - top * top) * 470
        let dt = min(1.0 / 20.0, clock.targetTimestamp - clock.timestamp)
        // Brake immediately inside the quiet area and damp the onset/acceleration at either edge.
        gesture.edgeVelocity = target == 0 ? 0 : gesture.edgeVelocity + (target - gesture.edgeVelocity) * (1 - exp(-dt * 6))
        drag = gesture
        guard abs(gesture.edgeVelocity) > 1 else { return }
        let current = table.contentOffset.y
        let customEnd = table.rect(forSection: customSection).maxY - table.bounds.height + table.adjustedContentInset.bottom
        let next = current + gesture.edgeVelocity * dt
        setScrollY(min(next, max(current, customEnd)))
        highlightTarget()
    }
}
