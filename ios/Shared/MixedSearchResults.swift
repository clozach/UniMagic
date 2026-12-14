import SwiftUI

/// Category hits get the first row and then alternate with rows of glyph hits.
enum MixedSearchRow {
    case collection(BrowseCategory)
    case glyphs(Range<Int>)

    static func matching(_ query: String, in categories: [BrowseCategory]) -> [BrowseCategory] {
        let words = normalized(query).split(separator: " ")
        guard !words.isEmpty else { return [] }
        let phrase = words.joined(separator: " ")
        return categories.enumerated().compactMap { offset, category -> (Int, Int, BrowseCategory)? in
            let title = normalized(category.title)
            let tokens = title.split(separator: " ")
            guard words.allSatisfy({ word in tokens.contains { $0.hasPrefix(word) } }) else { return nil }
            let rank = title == phrase ? 0 : title.hasPrefix(phrase) ? 1 : 2
            return (rank, offset, category)
        }.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map { $0.2 }
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func rows(collections: [BrowseCategory], glyphCount: Int, columns: Int) -> [Self] {
        var result: [Self] = []
        for index in 0..<max(collections.count, (glyphCount + columns - 1) / columns) {
            if collections.indices.contains(index) { result.append(.collection(collections[index])) }
            let start = index * columns
            if start < glyphCount { result.append(.glyphs(start..<min(start + columns, glyphCount))) }
        }
        return result
    }
}

struct SearchCollectionButton: View {
    let category: BrowseCategory
    let choose: () -> Void
    var body: some View {
        Button(action: choose) {
            HStack(spacing: 10) {
                Image(systemName: "rectangle.stack").foregroundStyle(Color.earthAccent)
                Text(category.title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.earthInk)
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.earthInkMuted)
            }.padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 42)
                .background(Color.earthAccent.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(.plain).accessibilityLabel("Open collection, " + category.title)
            .accessibilityIdentifier("search-collection-" + category.id)
    }
}

extension PickerModel {
    func revealSearchCollection(_ category: BrowseCategory) {
        let previousQuery = query
        let previousCategory = selectedCategoryID
        let oldStack = returnLocations
        let oldContext = contextTarget
        selectCategory(id: category.id)
        if !previousQuery.isEmpty {
            returnLocations = oldStack + [ReturnLocation(query: previousQuery, categoryID: previousCategory, anchor: nil,
                                                         rowOffset: nil, context: oldContext, searchGlyphID: nil)]
        }
    }
}
