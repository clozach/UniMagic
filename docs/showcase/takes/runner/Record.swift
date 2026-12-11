import Foundation

struct TouchRecord: Encodable {
    let press: Press
    let film: Bool
    let called: Double
    let returned: Double

    private enum Field: String, CodingKey { case name, kind, film, x, y, x2, y2, seconds, answersAt, called, returned }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Field.self)
        try c.encode(press.name, forKey: .name)
        try c.encode(press.gesture.kind, forKey: .kind)
        try c.encode(film, forKey: .film)
        try c.encode(Double(press.point.x), forKey: .x)
        try c.encode(Double(press.point.y), forKey: .y)
        if case let .drag(end, _, _, _) = press.gesture {
            try c.encode(Double(end.x), forKey: .x2)
            try c.encode(Double(end.y), forKey: .y2)
        }
        try c.encode(lasting(press), forKey: .seconds)
        try c.encode(press.answersAt.rawValue, forKey: .answersAt)
        try c.encode(called, forKey: .called)
        try c.encode(returned, forKey: .returned)
    }
}

struct MarkRecord: Encodable {
    let name: String
    let at: Double
}

struct GlyphTile: Encodable {
    let id: String
    let x: Double
    let y: Double
    let width: Double
    let height: Double
}

struct TilesRecord: Encodable {
    let mark: String
    let glyphs: [GlyphTile]
}

struct FrameRecord: Encodable {
    let name: String
    let x: Double
    let y: Double
    let width: Double
    let height: Double
    let at: Double
}

struct AppearanceRecord: Encodable {
    let to: Appearance
    let at: Double
}

struct CheckRecord: Encodable {
    let what: String
    let passed: Bool
    let seen: String
}

struct RunnerRecord: Encodable {
    var id = ""
    var screen = [0.0, 0.0]
    var touches: [TouchRecord] = []
    var marks: [MarkRecord] = []
    var tiles: [TilesRecord] = []
    var frames: [FrameRecord] = []
    var appearance: [AppearanceRecord] = []
    var checks: [CheckRecord] = []
    var finished = false
}

func now() -> Double { Date().timeIntervalSince1970 }

enum RecordError: Error, CustomStringConvertible {
    case unwritable(path: String, reason: String)
    var description: String {
        switch self { case let .unwritable(path, reason): return "cannot write the take record at \(path): \(reason)" }
    }
}

final class RecordFile {
    private let url: URL
    private(set) var record = RunnerRecord()

    init(path: String) { url = URL(fileURLWithPath: path) }

    func update(_ change: (inout RunnerRecord) -> Void) throws {
        change(&record)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try encoder.encode(record).write(to: url, options: .atomic)
        } catch {
            throw RecordError.unwritable(path: url.path, reason: "\(error)")
        }
    }
}
