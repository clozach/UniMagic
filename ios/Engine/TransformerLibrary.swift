import Foundation

struct TransformerLibrary: Codable, Equatable {
    private var version = 1
    var items = Transformer.defaults
    var learning = LearningStore()

    func aliases(_ id: String) -> [String] {
        learning.learned.filter { $0.hexseq == id }.map(\.term)
    }

    func search(_ query: String) -> [Transformer] {
        let raw = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return items }
        let tokens = searchWords(raw)
        return items.filter { item in
            let labels = [item.name, item.summary] + item.keywords + aliases(item.id)
            let words = labels.flatMap(searchWords)
            return item.icon.contains(raw) || labels.contains(where: { $0.localizedCaseInsensitiveContains(raw) })
                || (!tokens.isEmpty && tokens.allSatisfy { token in words.contains { $0.hasPrefix(token) } })
        }
    }

    mutating func put(_ item: Transformer) throws {
        _ = try item.validated()
        guard !items.contains(where: { $0.id != item.id &&
            (normalizedSearchText($0.name) == normalizedSearchText(item.name) || $0.icon == item.icon) })
        else { throw TransformError.duplicate }
        if let i = items.firstIndex(where: { $0.id == item.id }) { items[i] = item }
        else { items.append(item) }
    }

    static func location(keyboard: Bool) throws -> URL {
        let file = "transformers-v1.json"
        switch NativeVisibilityAccess.production(for: keyboard ? .nativeKeyboard : .nativeApp) {
        case .appPublisher(let url), .keyboardReader(let url):
            return url.deletingLastPathComponent().appendingPathComponent(file)
        case .local:
            return try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: !keyboard).appendingPathComponent(file)
        }
    }

    static func load(keyboard: Bool) throws -> Self { try read(from: location(keyboard: keyboard)) }

    static func read(from file: URL) throws -> Self {
        guard FileManager.default.fileExists(atPath: file.path) else { return Self() }
        guard let result = try? JSONDecoder().decode(Self.self, from: Data(contentsOf: file)),
              result.version == 1, result.learning.version == 1,
              Set(result.items.map(\.id)).count == result.items.count else { throw TransformError.damaged }
        for item in result.items { _ = try item.validated() }
        return result
    }

    func save(to file: URL) throws {
        _ = try Self.read(from: file)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: file, options: .atomic)
    }
}
