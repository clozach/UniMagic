import Foundation

enum TransformKind: String, Codable, CaseIterable, Sendable {
    case uppercase, lowercase, titlecase, trim, reverseLines, sortLines, collapseSpaces, replace, prefixLines, suffixLines
}

struct TransformStep: Codable, Equatable, Sendable {
    var kind: TransformKind
    var find: String? = nil
    var replacement: String? = nil

    var description: String {
        switch kind {
        case .uppercase: "Make all letters uppercase"
        case .lowercase: "Make all letters lowercase"
        case .titlecase: "Capitalize each word"
        case .trim: "Trim outer spaces and line breaks"
        case .collapseSpaces: "Collapse runs of spaces and tabs"
        case .reverseLines: "Reverse line order"
        case .sortLines: "Sort lines alphabetically"
        case .replace: "Replace \((find ?? "").debugDescription) with \((replacement ?? "").debugDescription)"
        case .prefixLines: "Start each line with \((replacement ?? "").debugDescription)"
        case .suffixLines: "End each line with \((replacement ?? "").debugDescription)"
        }
    }

    var valid: Bool {
        guard (find?.utf8.count ?? 0) <= 128, (replacement?.utf8.count ?? 0) <= 128 else { return false }
        switch kind {
        case .replace: return find?.isEmpty == false && replacement != nil
        case .prefixLines, .suffixLines: return find == nil && replacement?.isEmpty == false
        default: return find == nil && replacement == nil
        }
    }

    func run(_ value: String) throws -> String {
        switch kind {
        case .uppercase: return value.uppercased()
        case .lowercase: return value.lowercased()
        case .titlecase: return value.capitalized
        case .trim: return value.trimmingCharacters(in: .whitespacesAndNewlines)
        case .collapseSpaces: return value.replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression)
        case .replace:
            guard let find, let replacement, !find.isEmpty else { throw TransformError.invalid }
            var result = ""
            var tail = value[...]
            while let match = tail.range(of: find, options: .literal) {
                result += tail[..<match.lowerBound] + replacement
                guard result.utf8.count <= Transformer.limit else { throw TransformError.large }
                tail = tail[match.upperBound...]
            }
            return result + tail
        default:
            var lines = value.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
            let breaks = value.filter(\.isNewline).map(String.init)
            if value.last?.isNewline == true { lines.removeLast() }
            if kind == .reverseLines { lines.reverse() }
            if kind == .sortLines { lines.sort() }
            let prefix = kind == .prefixLines ? replacement ?? "" : ""
            let suffix = kind == .suffixLines ? replacement ?? "" : ""
            var result = ""
            for (index, line) in lines.enumerated() {
                result += prefix + line + suffix + (index < breaks.count ? breaks[index] : "")
                guard result.utf8.count <= Transformer.limit else { throw TransformError.large }
            }
            return result
        }
    }
}

enum TransformError: LocalizedError {
    case invalid, large, duplicate, damaged
    var errorDescription: String? {
        switch self {
        case .invalid: "Unsupported transformer. Try a simpler request."
        case .large: "Text is too large. Select a shorter passage."
        case .duplicate: "Choose a distinct name and icon for this transformer."
        case .damaged: "Cannot read your transformer library. Saved data has been preserved."
        }
    }
}

struct Transformer: Codable, Equatable, Identifiable, Sendable {
    let id: String
    var name: String
    var icon: String
    var summary: String
    var keywords: [String]
    var steps: [TransformStep]
    static let limit = 128 * 1024

    func validated() throws -> Self {
        func label(_ s: String, _ max: Int) -> Bool {
            s.count <= max && !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !s.contains(where: \.isNewline)
        }
        guard label(id, 64), label(name, 48), label(icon, 4), label(summary, 240),
              keywords.count <= 24, keywords.allSatisfy({ label($0, 48) }),
              (1...8).contains(steps.count), steps.allSatisfy(\.valid) else { throw TransformError.invalid }
        return self
    }

    func apply(to text: String) throws -> String {
        _ = try validated()
        var result = text
        for step in steps {
            guard result.utf8.count <= Self.limit else { throw TransformError.large }
            result = try step.run(result)
        }
        guard result.utf8.count <= Self.limit else { throw TransformError.large }
        return result
    }

    static let defaults = [
        Transformer(id: "upcase", name: "Upcase", icon: "a↑A", summary: "Turn selected letters into capitals.",
                    keywords: ["uppercase", "upper case", "caps", "all caps", "shout", "majuscule"],
                    steps: [.init(kind: .uppercase)]),
        Transformer(id: "downcase", name: "Downcase", icon: "A↓a", summary: "Turn selected letters into lowercase.",
                    keywords: ["lower case", "lowercase", "small letters", "quiet", "whisper", "minuscule"],
                    steps: [.init(kind: .lowercase)])
    ]
}
