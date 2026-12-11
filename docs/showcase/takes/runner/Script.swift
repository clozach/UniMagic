import Foundation

struct TakeScript: Decodable {
    let id: String
    let pace: Pace
    let apps: [String: String]
    let offsets: [String: ScreenOffset]
    let unimagicKeys: KeyGrid?
    let setup: [Step]
    let film: [Step]
}

struct Pace: Decodable {
    let tap: Double
    let poll: Double
    let timeout: Double
}

struct ScreenOffset: Decodable {
    let x: Double
    let fromBottom: Double
}

struct KeyGrid: Decodable {
    let rows: [String]
    let keysFromLeft: Double
    let keysSideSpace: Double
    let firstRowFromBottom: Double
    let rowPitch: Double
    let gridFirst: Bool?
}

enum ElementKind: String, Decodable {
    case button, textField, staticText, table, cell, key, image, other, scrollView, collectionView, any
}

enum Appearance: String, Codable {
    case light, dark
}

enum Target: Decodable {
    case element(app: String?, id: String?, label: String?, type: ElementKind?, or: String?)
    case key(String)
    case offset(String)
    case point(x: Double, y: Double)

    private enum Field: String, CodingKey { case app, id, label, type, or, key, offset, x, y }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Field.self)
        if let key = try c.decodeIfPresent(String.self, forKey: .key) { self = .key(key); return }
        if let name = try c.decodeIfPresent(String.self, forKey: .offset) { self = .offset(name); return }
        if let x = try c.decodeIfPresent(Double.self, forKey: .x) {
            self = .point(x: x, y: try c.decode(Double.self, forKey: .y)); return
        }
        let id = try c.decodeIfPresent(String.self, forKey: .id), label = try c.decodeIfPresent(String.self, forKey: .label)
        guard id != nil || label != nil else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "a target needs id, label, key, offset or x and y")
        }
        self = .element(app: try c.decodeIfPresent(String.self, forKey: .app), id: id, label: label,
                        type: try c.decodeIfPresent(ElementKind.self, forKey: .type), or: try c.decodeIfPresent(String.self, forKey: .or))
    }
}

enum Destination: Decodable {
    case target(Target)
    case by(dx: Double, dy: Double)

    private enum Field: String, CodingKey { case dx, dy }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Field.self)
        if let dx = try c.decodeIfPresent(Double.self, forKey: .dx) {
            self = .by(dx: dx, dy: try c.decode(Double.self, forKey: .dy))
        } else {
            self = .target(try Target(from: decoder))
        }
    }
}

enum Answer: String, Decodable { case down, up, none }

struct Touch: Decodable {
    let name: String
    let target: Target
    let seconds: Double?
    let optional: Double?
    let answersAt: Answer?
}

struct Drag: Decodable {
    let name: String
    let target: Target
    let to: Destination
    let hold: Double
    let velocity: Double
    let thenHold: Double?
    let answersAt: Answer?
}

struct Typing: Decodable {
    let text: String
    let gap: Double
    let answersAt: Answer?
}

struct Check: Decodable {
    let what: String
    let target: Target
    let exists: Bool?
    let label: String?
    let value: String?
    let timeout: Double?
}

enum Step: Decodable {
    case launch(app: String, terminate: Bool)
    case terminate(app: String)
    case messages(conversation: String)
    case tap(Touch)
    case hold(Touch)
    case drag(Drag)
    case flick(Drag)
    case type(Typing)
    case typeUnimagic(Typing)
    case searchKey(name: String, answersAt: Answer?)
    case wait(seconds: Double)
    case waitFor(target: Target, timeout: Double?, gone: Bool)
    case settle(target: Target, still: Double, timeout: Double?)
    case appearance(to: Appearance, wait: Double)
    case mark(name: String)
    case tiles(mark: String, within: Target, above: Double?)
    case frame(name: String, target: Target)
    case check(Check)

    private enum Field: String, CodingKey {
        case kind = "do", app, terminate, conversation, name, answersAt, seconds, target, timeout, gone, still, to, wait, mark, within, above
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Field.self)
        let kind = try c.decode(String.self, forKey: .kind)
        switch kind {
        case "launch": self = .launch(app: try c.decode(String.self, forKey: .app),
                                      terminate: try c.decodeIfPresent(Bool.self, forKey: .terminate) ?? false)
        case "terminate": self = .terminate(app: try c.decode(String.self, forKey: .app))
        case "messages": self = .messages(conversation: try c.decode(String.self, forKey: .conversation))
        case "tap": self = .tap(try Touch(from: decoder))
        case "hold": self = .hold(try Touch(from: decoder))
        case "drag": self = .drag(try Drag(from: decoder))
        case "flick": self = .flick(try Drag(from: decoder))
        case "type": self = .type(try Typing(from: decoder))
        case "typeUnimagic": self = .typeUnimagic(try Typing(from: decoder))
        case "searchKey": self = .searchKey(name: try c.decode(String.self, forKey: .name),
                                            answersAt: try c.decodeIfPresent(Answer.self, forKey: .answersAt))
        case "wait": self = .wait(seconds: try c.decode(Double.self, forKey: .seconds))
        case "waitFor": self = .waitFor(target: try c.decode(Target.self, forKey: .target),
                                        timeout: try c.decodeIfPresent(Double.self, forKey: .timeout),
                                        gone: try c.decodeIfPresent(Bool.self, forKey: .gone) ?? false)
        case "settle": self = .settle(target: try c.decode(Target.self, forKey: .target), still: try c.decode(Double.self, forKey: .still),
                                      timeout: try c.decodeIfPresent(Double.self, forKey: .timeout))
        case "appearance": self = .appearance(to: try c.decode(Appearance.self, forKey: .to), wait: try c.decode(Double.self, forKey: .wait))
        case "mark": self = .mark(name: try c.decode(String.self, forKey: .name))
        case "tiles": self = .tiles(mark: try c.decode(String.self, forKey: .mark), within: try c.decode(Target.self, forKey: .within),
                                    above: try c.decodeIfPresent(Double.self, forKey: .above))
        case "frame": self = .frame(name: try c.decode(String.self, forKey: .name), target: try c.decode(Target.self, forKey: .target))
        case "check": self = .check(try Check(from: decoder))
        default: throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "unknown step kind \(kind)")
        }
    }
}
