import UIKit

struct CollectionRowLanding {
    let ids: Set<String>
    let gapY: CGFloat
}

extension PinnedRowsController {
    func scrollOffset(for landing: CollectionRowLanding) -> CGFloat? {
        let paths = landing.ids.compactMap { indexByID[$0] }.sorted()
        guard let first = paths.first, let last = paths.last else { return nil }
        let start = table.rectForRow(at: first).minY
        let height = table.rectForRow(at: last).maxY - start
        let top = table.adjustedContentInset.top + table.rectForHeader(inSection: first.section).height
        let bottom = table.bounds.height - table.adjustedContentInset.bottom
        let preferred = landing.gapY - table.frame.minY
        return start - max(top, min(preferred, bottom - height))
    }

    func motionView(for id: String) -> UIView? {
        if pinned.contains(id) { return shelf.chip(for: id) }
        guard let path = indexByID[id] else { return nil }
        return table.cellForRow(at: path)
    }

    func restingFrame(for item: PinnedListItem) -> CGRect? {
        if pinned.contains(item.id), let chip = shelf.chip(for: item.id) {
            return chip.convert(chip.bounds, to: view)
        }
        guard let path = indexByID[item.id] else { return nil }
        let row = table.convert(table.rectForRow(at: path), to: view)
        let textWidth = (item.name as NSString).size(withAttributes: [.font: UIFont.preferredFont(forTextStyle: .body)]).width
        let width = min(row.width - 108, ceil(textWidth) + 24)
        return CGRect(x: row.minX + 54, y: row.midY - 22, width: width, height: 44)
    }

    func refreshMotionOpacity() {
        for case let cell as CollectionManagerCell in table.visibleCells {
            if let id = cell.item?.id { cell.layer.opacity = motion.opacity(for: id) }
        }
        for id in pinned { shelf.chip(for: id)?.layer.opacity = motion.opacity(for: id) }
    }

    func visibleMotionViews() -> [(String, UIView)] {
        let rows: [(String, UIView)] = table.visibleCells.compactMap { cell in
            guard let row = cell as? CollectionManagerCell, let id = row.item?.id else { return nil }
            return (id, row)
        }
        return rows + pinned.compactMap { id in shelf.chip(for: id).map { (id, $0) } }
    }

    func currentMotionFrames() -> [String: CGRect] {
        var frames: [String: CGRect] = [:]
        for (id, visible) in visibleMotionViews() {
            let layer = visible.layer.presentation() ?? visible.layer
            frames[id] = layer.convert(layer.bounds, to: view.layer.presentation() ?? view.layer)
        }
        return frames
    }

    func settleNeighbors(from frames: [String: CGRect]) {
        guard !frames.isEmpty else { return }
        for (id, visible) in visibleMotionViews() {
            guard motion.opacity(for: id) == 1, let previous = frames[id] else { continue }
            let current = visible.convert(visible.bounds, to: view)
            let dx = previous.midX - current.midX, dy = previous.midY - current.midY
            guard abs(dx) > 0.5 || abs(dy) > 0.5 else { continue }
            let move = CABasicAnimation(keyPath: "transform.translation")
            move.fromValue = NSValue(cgSize: CGSize(width: dx, height: dy))
            move.toValue = NSValue(cgSize: .zero)
            move.duration = 0.28
            move.timingFunction = CAMediaTimingFunction(name: .easeOut)
            visible.layer.add(move, forKey: "collection-settle")
        }
    }
}
