import Foundation

struct CollectionGlyph: Identifiable, Equatable, Codable, Sendable {
    let id: String
    let symbol: String
    let name: String

    init(_ glyph: Glyph) {
        id = glyph.id
        symbol = glyph.symbol
        name = glyph.name
    }

    init(id: String, symbol: String, name: String) {
        self.id = id
        self.symbol = symbol
        self.name = name
    }
}

struct GlyphCollection: Identifiable, Equatable, Codable, Sendable {
    let id: String
    var name: String
    let glyphs: [CollectionGlyph]

    init(id: String = UUID().uuidString, name: String, first: CollectionGlyph, remaining: [CollectionGlyph] = []) {
        self.id = id
        self.name = name
        self.glyphs = [first] + remaining
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        glyphs = try values.decode([CollectionGlyph].self, forKey: .glyphs)
        guard !id.isEmpty, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              glyphs.allSatisfy({ !$0.id.isEmpty && !$0.symbol.isEmpty }),
              Set(glyphs.map(\.id)).count == glyphs.count else {
            throw CollectionError.message("The saved collections could not be read. Their file has been preserved.")
        }
        guard !glyphs.isEmpty else { throw CollectionError.emptyLegacyCollection }
    }

    func replacingGlyphs(_ members: [CollectionGlyph]) -> Self? {
        guard let first = members.first else { return nil }
        return Self(id: id, name: name, first: first, remaining: Array(members.dropFirst()))
    }

    static func browseID(_ collectionID: String) -> String { "collection:" + collectionID }
    var browseCategoryID: String { Self.browseID(id) }
    var browseCategory: BrowseCategory {
        BrowseCategory(id: browseCategoryID, title: name, source: .collection(id), defaultEnabled: true,
                       defaultExemplar: .unicode(glyphs[0].symbol), orderKey: [],
                       memberCount: glyphs.count, membership: .explicit)
    }
    func occurrenceID(for member: CollectionGlyph) -> String { browseCategoryID + ":glyph:" + member.id }
    func occurrence(at position: Int, details: Glyph?) -> BrowseOccurrence {
        let member = glyphs[position]
        let value = Glyph(id: member.id, symbol: member.symbol, name: member.name, set: details?.set,
                          skinModifiable: details?.skinModifiable ?? false, entities: details?.entities ?? [],
                          twins: details?.twins ?? [], related: details?.related ?? [], block: details?.block,
                          script: details?.script, age: details?.age, annotations: details?.annotations,
                          genderVariants: details?.genderVariants, textPresentation: details?.textPresentation, colors: details?.colors,
                          skinVariants: details?.skinVariants ?? [])
        return BrowseOccurrence(id: occurrenceID(for: member), categoryID: browseCategoryID, position: position, glyph: value)
    }
}

extension GlyphSearch {
    func collectionPage(_ collection: GlyphCollection, offset: Int, limit: Int = 100) -> BrowsePage {
        let start = max(0, min(offset, collection.glyphs.count))
        let end = min(collection.glyphs.count, start + min(100, max(1, limit)))
        let items = (start..<end).map { position in
            collection.occurrence(at: position, details: glyph(id: collection.glyphs[position].id))
        }
        return BrowsePage(items: items, nextCursor: end < collection.glyphs.count ? .offset(end) : nil,
                          startOffset: start, totalCount: .known(collection.glyphs.count))
    }
}

func movingCollectionItems<Item: Identifiable>(_ items: [Item], ids: Set<Item.ID>, before anchor: Item.ID?) -> [Item] {
    let moving = items.filter { ids.contains($0.id) }
    guard !moving.isEmpty else { return items }
    var remaining = items.filter { !ids.contains($0.id) }
    let insertion: Int
    if let anchor {
        guard let position = remaining.firstIndex(where: { $0.id == anchor }) else { return items }
        insertion = position
    } else {
        insertion = remaining.endIndex
    }
    remaining.insert(contentsOf: moving, at: insertion)
    return remaining
}

enum CollectionError: LocalizedError {
    case emptyLegacyCollection
    case message(String)

    var errorDescription: String? {
        switch self {
        case .message(let message): return message
        case .emptyLegacyCollection: return "Choose a glyph to start the collection."
        }
    }
}
