import CoreText
import Foundation

struct GlyphFontTable: Codable, Sendable {
    let fonts: [String]
    let runs: [[UInt32]]

    func font(for scalar: UInt32) -> Int? {
        var low = 0, high = runs.count - 1
        while low <= high {
            let middle = (low + high) / 2, run = runs[middle]
            if scalar < run[0] { high = middle - 1 } else if scalar > run[1] { low = middle + 1 } else { return Int(run[2]) }
        }
        return nil
    }
}

enum GlyphInk: Equatable {
    case system(String)
    case bundled(String, file: String)
    case code(String)

    var text: String {
        switch self {
        case .system(let text), .bundled(let text, _), .code(let text): return text
        }
    }
}

final class FallbackFonts {
    private let folder: URL
    private let table: GlyphFontTable?
    private var descriptors: [String: CTFontDescriptor] = [:]
    private var inks: [String: GlyphInk] = [:]
    private lazy var systemFont = CTFontCreateUIFontForLanguage(.system, 30, nil)!

    static var bundledFolder: URL { Bundle.main.resourceURL!.appendingPathComponent("Fonts", isDirectory: true) }

    init(folder: URL = FallbackFonts.bundledFolder) {
        self.folder = folder
        table = (try? Data(contentsOf: folder.appendingPathComponent("glyph-fonts.json")))
            .flatMap { try? JSONDecoder().decode(GlyphFontTable.self, from: $0) }
    }

    func ink(for symbol: String) -> GlyphInk {
        if let known = inks[symbol] { return known }
        let ink = resolve(symbol)
        inks[symbol] = ink
        return ink
    }

    func font(file: String, size: CGFloat) -> CTFont? {
        if let descriptor = descriptors[file] { return CTFontCreateWithFontDescriptor(descriptor, size, nil) }
        let url = folder.appendingPathComponent(file)
        guard let descriptor = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first else { return nil }
        descriptors[file] = descriptor
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    func lettering(for symbol: String, size: CGFloat) -> (text: String, font: CTFont)? {
        switch ink(for: symbol) {
        case .system(let text): return (text, CTFontCreateCopyWithAttributes(systemFont, size, nil, nil))
        case .bundled(let text, let file): return font(file: file, size: size).map { (text, $0) }
        case .code: return nil
        }
    }

    private func resolve(_ symbol: String) -> GlyphInk {
        if let shown = Self.drawable(symbol, with: systemFont, requiresCarrier: true) { return .system(shown) }
        let scalars = symbol.unicodeScalars.filter { !$0.properties.isVariationSelector }
        if let table, scalars.count == 1, let index = table.font(for: scalars[scalars.startIndex].value),
           let font = font(file: table.fonts[index], size: 30),
           let shown = Self.drawable(symbol, with: font, requiresCarrier: false) {
            return .bundled(shown, file: table.fonts[index])
        }
        return .code(Self.codepoints(symbol))
    }

    static func drawable(_ symbol: String, with font: CTFont, requiresCarrier: Bool) -> String? {
        guard isMark(symbol) else { return draws(symbol, with: font) ? symbol : nil }
        if draws("◌" + symbol, with: font) { return "◌" + symbol }
        return !requiresCarrier && draws(symbol, with: font) ? symbol : nil
    }

    static func isMark(_ symbol: String) -> Bool {
        switch symbol.unicodeScalars.first?.properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark: return true
        default: return false
        }
    }

    static func codepoints(_ symbol: String) -> String {
        symbol.unicodeScalars.map { "U+" + String(format: "%04X", $0.value) }.joined(separator: " ")
    }

    static func draws(_ text: String, with font: CTFont) -> Bool {
        let key = NSAttributedString.Key(kCTFontAttributeName as String)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [key: font]))
        let runs = CTLineGetGlyphRuns(line) as? [CTRun] ?? []
        return !runs.isEmpty && runs.allSatisfy { run in
            let attributes = CTRunGetAttributes(run) as NSDictionary
            if let used = attributes[kCTFontAttributeName],
               (CTFontCopyPostScriptName(used as! CTFont) as String).localizedCaseInsensitiveContains("LastResort") { return false }
            var glyphs = [CGGlyph](repeating: 0, count: CTRunGetGlyphCount(run))
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            return !glyphs.contains(0)
        }
    }
}
