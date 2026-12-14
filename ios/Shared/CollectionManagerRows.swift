import SwiftUI

final class PinnedRowsController: UIViewController, UITableViewDataSource, UITableViewDelegate, UIGestureRecognizerDelegate {
    enum Row: Equatable { case item(PinnedListItem), gap(before: String?) }
    let table = GlyphIndexTableView(frame: .zero, style: .plain)
    let shelf = CollectionManagerShelf()
    private let emptyMessage = UILabel()
    weak var model: PickerModel?
    let customSection = 1
    var utilities: [BrowseCategory] = []
    var builtIns: [BrowseCategory] = []
    var categoryByID: [String: BrowseCategory] = [:]
    var tints: [String: UIColor] = [:]
    var entryCategoryID: String?
    var enabledIDs: Set<String> = []
    var filter = ""
    var editMembers: (String) -> Void = { _ in }
    var revealCategory: (BrowseCategory) -> Void = { _ in }
    var items: [PinnedListItem] = []
    var rows: [Row] = []
    var indexByID: [String: IndexPath] = [:]
    var itemByID: [String: PinnedListItem] = [:]
    lazy var motion = CollectionRowMotion(self)
    var pinned = Set<String>()
    var openCell: CollectionManagerCell?
    var swipeStart: CGFloat = 0
    var drag: CollectionManagerDrag?
    var edgeClock: CADisplayLink?
    var activeGap: Int?
    let nameField = UITextField()
    var renaming: PinnedListItem?
    lazy var horizontal = UIPanGestureRecognizer(target: self, action: #selector(handleSwipe))
    lazy var hold = CollectionRowHold(target: self, action: #selector(handleHold))
    lazy var shelfDrag = UIPanGestureRecognizer(target: self, action: #selector(handleShelfDrag))

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = EarthPalette.paper; table.backgroundColor = EarthPalette.paper
        shelf.translatesAutoresizingMaskIntoConstraints = false; table.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(shelf); view.addSubview(table)
        NSLayoutConstraint.activate([
            shelf.leadingAnchor.constraint(equalTo: view.leadingAnchor), shelf.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            shelf.topAnchor.constraint(equalTo: view.topAnchor),
            table.topAnchor.constraint(equalTo: shelf.bottomAnchor), table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor), table.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
        ])
        table.register(CollectionManagerCell.self, forCellReuseIdentifier: "row")
        table.register(UITableViewCell.self, forCellReuseIdentifier: "gap")
        table.dataSource = self; table.delegate = self
        table.keyboardDismissMode = .interactive; table.accessibilityIdentifier = "category-header-list"
        table.sectionHeaderTopPadding = 0
        table.separatorStyle = .none
        emptyMessage.text = "No matching categories"
        emptyMessage.font = .preferredFont(forTextStyle: .body)
        emptyMessage.textAlignment = .center
        emptyMessage.textColor = EarthPalette.inkMuted
        table.separatorColor = EarthPalette.paperRaised
        shelf.unpin = { [weak self] id in self?.unpin(id) }
        shelf.addGestureRecognizer(shelfDrag); shelfDrag.delegate = self; shelfDrag.maximumNumberOfTouches = 1
        hold.minimumPressDuration = 0.42; hold.allowableMovement = 11
        hold.delegate = self; horizontal.delegate = self; horizontal.maximumNumberOfTouches = 1
        table.addGestureRecognizer(horizontal); table.addGestureRecognizer(hold)
        table.panGestureRecognizer.require(toFail: horizontal)
        table.panGestureRecognizer.require(toFail: hold)
        configureRenameField()
        redraw()
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        stopTracking()
        motion.reset()
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutRenameField()
        if let id = entryCategoryID, table.bounds.height > 0, !categoryByID.isEmpty {
            entryCategoryID = nil
            guard filter.isEmpty, let category = categoryByID[id] else { return }
            let path: IndexPath?
            if let custom = category.collectionID { path = indexByID[custom] }
            else if let index = utilities.firstIndex(where: { $0.id == id }) { path = IndexPath(row: index, section: 0) }
            else { path = builtIns.firstIndex(where: { $0.id == id }).map { IndexPath(row: $0, section: 2) } }
            if let path { table.scrollToRow(at: path, at: .top, animated: false) }
        }
    }
    func update(categories: [BrowseCategory], enabled: Set<String>, query: String) {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = categories.filter { term.isEmpty || ($0.title + " " + $0.sourceLabel).localizedCaseInsensitiveContains(term) }
        let ordinary = filtered.filter { $0.collectionID == nil && !$0.isUtility }
        let history = filtered.filter(\.isUtility)
        let incoming = categories.compactMap { category in
            category.collectionID.map { PinnedListItem(id: $0, name: category.title) }
        }
        let byID = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
        guard filter != term || ordinary != builtIns || history != utilities || incoming != items || byID != categoryByID || enabled != enabledIDs else { return }
        let changedFilter = filter != term
        categoryByID = byID; builtIns = ordinary; utilities = history
        filter = term; enabledIDs = enabled; items = incoming
        var visibleIndex = 0
        for (index, category) in categories.enumerated() {
            // Keep every visible tile's tint identical to its position in Browse.
            let shown = enabled.contains(category.id)
            tints[category.id] = EarthPalette.tesserae[(shown ? visibleIndex : index) % EarthPalette.tesserae.count]
            if shown { visibleIndex += 1 }
        }
        pinned.formIntersection(incoming.map(\.id))
        if isViewLoaded {
            redraw(animateMovement: !changedFilter)
            if changedFilter { setScrollY(-table.adjustedContentInset.top) }
        }
    }
    func redraw(animateMovement: Bool = false, landing: CollectionRowLanding? = nil) {
        let previous = animateMovement && !UIAccessibility.isReduceMotionEnabled ? currentMotionFrames() : [:]
        let anchor = (table.indexPathsForVisibleRows ?? []).first { path in
            guard path.section == customSection, rows.indices.contains(path.row), case .item(let item) = rows[path.row] else { return false }
            return !pinned.contains(item.id)
        }
        var oldAnchor: (Row, CGFloat)?
        if let anchor { oldAnchor = (rows[anchor.row], table.rectForRow(at: anchor).minY - table.contentOffset.y) }
        let visible = items.filter { item in
            !pinned.contains(item.id) && (filter.isEmpty || (item.name + " Custom collection").localizedCaseInsensitiveContains(filter))
        }
        table.backgroundView = visible.isEmpty && utilities.isEmpty && builtIns.isEmpty && !filter.isEmpty ? emptyMessage : nil
        if !pinned.isEmpty || drag != nil {
            rows = visible.flatMap { [.gap(before: $0.id), .item($0)] }
            rows.append(.gap(before: nil))
        } else { rows = visible.map(Row.item) }
        itemByID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        indexByID = Dictionary(uniqueKeysWithValues: rows.enumerated().compactMap { index, row in
            guard case .item(let item) = row else { return nil }
            return (item.id, IndexPath(row: index, section: customSection))
        })
        openCell = nil
        shelf.show(items.filter { pinned.contains($0.id) }); table.reloadData(); view.layoutIfNeeded()
        if let landing, let offset = scrollOffset(for: landing) {
            setScrollY(offset)
        } else if let (anchorRow, offset) = oldAnchor, let index = rows.firstIndex(of: anchorRow) {
            let rect = table.rectForRow(at: IndexPath(row: index, section: customSection))
            setScrollY(rect.minY - offset)
        }
        table.layoutIfNeeded()
        shelf.layoutIfNeeded()
        refreshMotionOpacity()
        settleNeighbors(from: previous)
    }
    func setScrollY(_ y: CGFloat) {
        let lower = -table.adjustedContentInset.top
        let upper = max(lower, table.contentSize.height - table.bounds.height + table.adjustedContentInset.bottom)
        table.contentOffset.y = min(upper, max(lower, y))
    }
    func pin(_ ids: Set<String>) {
        motion.settle(ids) {
            pinned.formUnion(ids)
            redraw(animateMovement: true)
        }
        UIAccessibility.post(notification: .announcement, argument: "Pinned for moving")
    }
    func unpin(_ id: String) {
        motion.settle([id]) {
            pinned.remove(id)
            redraw(animateMovement: true)
        }
    }
    func place(_ ids: Set<String>, before id: String?) {
        guard !ids.isEmpty else { return }
        let gap = rows.firstIndex(of: .gap(before: id)).map { index in
            table.convert(table.rectForRow(at: IndexPath(row: index, section: customSection)), to: view).midY
        }
        motion.settle(ids) {
            var landing: CollectionRowLanding?
            if id.map({ !ids.contains($0) }) ?? true, model?.moveCollections(ids, before: id) == true {
                items = movingCollectionItems(items, ids: ids, before: id)
                pinned.subtract(ids)
                landing = gap.map { CollectionRowLanding(ids: ids, gapY: $0) }
            }
            redraw(animateMovement: true, landing: landing)
        }
    }
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { closeSwipe() }
    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        if recognizer === shelfDrag {
            let point = shelfDrag.location(in: shelf), delta = shelfDrag.translation(in: shelf)
            let velocity = shelfDrag.velocity(in: shelf)
            let origin = CGPoint(x: point.x - delta.x, y: point.y - delta.y)
            return shelf.canDrag(from: origin, velocity: velocity)
        }
        guard model?.canEditCollections == true else { return false }
        let pt = recognizer.location(in: table)
        guard let path = table.indexPathForRow(at: pt),
              let cell = table.cellForRow(at: path) as? CollectionManagerCell, cell.item != nil, cell.item?.id != renaming?.id else { return false }
        if horizontal === recognizer {
            let velocity = horizontal.velocity(in: table)
            return abs(velocity.x) > abs(velocity.y) * 1.25
        }
        return cell.offset == 0
    }
}
