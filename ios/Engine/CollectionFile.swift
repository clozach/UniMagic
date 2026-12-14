import Foundation

struct CollectionFile {
    struct Document: Codable {
        var schemaVersion = 1
        var revision = UUID()
        private var retiredStockStarters = true
        var collections: [GlyphCollection]

        init(collections: [GlyphCollection]) { self.collections = collections }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            schemaVersion = try values.decode(Int.self, forKey: .schemaVersion)
            guard schemaVersion == 1 else {
                throw CollectionError.message("This collection library needs a newer version of UniMagic.")
            }
            revision = try values.decode(UUID.self, forKey: .revision)
            var rows = try values.nestedUnkeyedContainer(forKey: .collections)
            var restored: [GlyphCollection] = []
            while !rows.isAtEnd {
                let row = try rows.superDecoder()
                do { restored.append(try GlyphCollection(from: row)) }
                catch CollectionError.emptyLegacyCollection { continue }
            }
            guard Set(restored.map(\.id)).count == restored.count else {
                throw CollectionError.message("The saved collections contain duplicate IDs. Their file has been preserved.")
            }
            let migrated = try values.decodeIfPresent(Bool.self, forKey: .retiredStockStarters) ?? false
            collections = migrated ? restored : restored.filter { !LegacyCollectionStarters.isUntouched($0) }
        }
    }

    static func location(directory: URL, host: HistoryHost, access: NativeVisibilityAccess) -> Self? {
        let root: URL
        switch access {
        case .appPublisher(let url), .keyboardReader(let url): root = url.deletingLastPathComponent()
        case .local:
            guard Bundle.main.object(forInfoDictionaryKey: "UniMagicVisibilityAppGroup") == nil else { return nil }
            root = directory
        }
        return Self(url: root.appendingPathComponent("glyph-collections-v1.json"), writable: host == .nativeApp && !access.isReader)
    }

    let url: URL
    let writable: Bool

    func read() throws -> Document? {
        let data: Data
        do { data = try Data(contentsOf: url) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return nil }
        do {
            return try JSONDecoder().decode(Document.self, from: data)
        } catch is DecodingError {
            throw CollectionError.message("The saved collections could not be read. Their file has been preserved.")
        }
    }

    @MainActor
    func write(_ collections: [GlyphCollection], expected: UUID?) throws -> Document {
        guard writable else { throw CollectionError.message("Use the UniMagic app to edit collections.") }
        guard try read()?.revision == expected else {
            throw CollectionError.message("The collections changed in another window. Open the list again and retry.")
        }
        let document = Document(collections: collections)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(document).write(to: url, options: .atomic)
        return document
    }
}
