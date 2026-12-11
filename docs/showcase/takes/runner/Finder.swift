import XCTest

enum Visible {
    static let shareInside = 0.5
    static let glyphPrefix = "glyph-"
}

struct Stage {
    let script: TakeScript
    let screen: CGRect
    let current: XCUIApplication

    func app(_ alias: String?) -> XCUIApplication {
        guard let alias else { return current }
        return XCUIApplication(bundleIdentifier: script.apps[alias] ?? alias)
    }

    func timeout(_ given: Double?) -> Double { given ?? script.pace.timeout }
}

enum FindError: Error, CustomStringConvertible {
    case missing(String)
    var description: String { switch self { case .missing(let what): return "not on screen: \(what)" } }
}

private func elementType(_ kind: ElementKind) -> XCUIElement.ElementType {
    switch kind {
    case .button: return .button
    case .textField: return .textField
    case .staticText: return .staticText
    case .table: return .table
    case .cell: return .cell
    case .key: return .key
    case .image: return .image
    case .other: return .other
    case .scrollView: return .scrollView
    case .collectionView: return .collectionView
    case .any: return .any
    }
}

func element(_ target: Target, on stage: Stage) -> XCUIElement? {
    switch target {
    case let .element(app, id, label, type, _):
        var query = stage.app(app).descendants(matching: elementType(type ?? .any))
        if let id { query = query.matching(identifier: id) }
        if let label { query = query.matching(NSPredicate(format: "label == %@ OR (label == '' AND placeholderValue == %@)", label, label)) }
        return query.firstMatch
    case .key(let name):
        let keyboards = stage.current.keyboards
        let named = NSPredicate(format: "label ==[c] %@", name)
        let key = keyboards.keys.matching(named).firstMatch
        return key.exists ? key : keyboards.buttons.matching(named).firstMatch
    case .offset, .point:
        return nil
    }
}

func offsetPoint(_ name: String, on stage: Stage) throws -> CGPoint {
    guard let offset = stage.script.offsets[name] else { throw FindError.missing("offset \(name) is not in the script") }
    return CGPoint(x: stage.screen.minX + offset.x, y: stage.screen.maxY - offset.fromBottom)
}

func point(_ target: Target, on stage: Stage, timeout: Double? = nil) throws -> CGPoint {
    switch target {
    case .point(let x, let y): return CGPoint(x: x, y: y)
    case .offset(let name): return try offsetPoint(name, on: stage)
    case .element(_, _, _, _, let fallback):
        if let found = element(target, on: stage), found.waitForExistence(timeout: stage.timeout(timeout)), !found.frame.isEmpty {
            return CGPoint(x: found.frame.midX, y: found.frame.midY)
        }
        if let fallback { return try offsetPoint(fallback, on: stage) }
        throw FindError.missing("\(target)")
    case .key:
        let limit = Date().addingTimeInterval(stage.timeout(timeout))
        while Date() < limit {
            if let found = element(target, on: stage), found.exists, !found.frame.isEmpty {
                return CGPoint(x: found.frame.midX, y: found.frame.midY)
            }
            Thread.sleep(forTimeInterval: stage.script.pace.poll)
        }
        throw FindError.missing("\(target)")
    }
}

func glyphTiles(within target: Target, above: Double? = nil, on stage: Stage) throws -> [GlyphTile] {
    guard let container = element(target, on: stage), container.waitForExistence(timeout: stage.timeout(nil)) else {
        throw FindError.missing("\(target)")
    }
    let snapshot = try container.snapshot()
    let shown = above.map { CGRect(x: stage.screen.minX, y: stage.screen.minY, width: stage.screen.width, height: $0 - stage.screen.minY) } ?? stage.screen
    let window = snapshot.frame.intersection(shown)
    func walk(_ node: XCUIElementSnapshot) -> [XCUIElementSnapshot] { [node] + node.children.flatMap(walk) }
    return walk(snapshot)
        .filter { $0.identifier.hasPrefix(Visible.glyphPrefix) && $0.elementType == .button }
        .filter { node in
            let inside = node.frame.intersection(window)
            return !inside.isNull && inside.width * inside.height >= Visible.shareInside * node.frame.width * node.frame.height
        }
        .map { GlyphTile(id: $0.identifier, x: $0.frame.minX, y: $0.frame.minY, width: $0.frame.width, height: $0.frame.height) }
}

func settle(_ target: Target, still: Double, on stage: Stage, timeout: Double?) throws {
    let limit = Date().addingTimeInterval(stage.timeout(timeout))
    var last: [GlyphTile] = [], since = Date()
    while Date() < limit {
        let seen = (try? glyphTiles(within: target, on: stage)) ?? []
        let same = !seen.isEmpty && seen.map(\.id) == last.map(\.id) && zip(seen, last).allSatisfy { $0.x == $1.x && $0.y == $1.y }
        if !same { last = seen; since = Date() }
        if same && Date().timeIntervalSince(since) >= still { return }
        Thread.sleep(forTimeInterval: stage.script.pace.poll)
    }
    throw FindError.missing("tiles in \(target) did not settle")
}
