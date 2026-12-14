import UIKit
import CoreText

@MainActor enum GlyphDisplay {
    private static let fonts = FallbackFonts()

    static func label(_ glyph: Glyph) -> String { label(symbol: glyph.symbol) }
    static func label(symbol: String) -> String { invisibleLabel(symbol) ?? fonts.ink(for: symbol).text }

    static func font(for symbol: String, size: CGFloat) -> UIFont {
        guard invisibleLabel(symbol) == nil, case .bundled(_, let file) = fonts.ink(for: symbol),
              let font = fonts.font(file: file, size: size) else { return .systemFont(ofSize: size) }
        return font as UIFont
    }

    static func showsShape(_ symbol: String) -> Bool {
        guard invisibleLabel(symbol) == nil else { return false }
        if case .code = fonts.ink(for: symbol) { return false }
        return true
    }

    private static func invisibleLabel(_ symbol: String) -> String? {
        let scalars = symbol.unicodeScalars
        guard scalars.allSatisfy({ CharacterSet.whitespacesAndNewlines.contains($0) || CharacterSet.controlCharacters.contains($0) }) else { return nil }
        switch scalars.first?.value {
        case 0x20: return "SP"
        case 0xA0: return "NBSP"
        case 0x202F: return "NNBSP"
        case 0x200B: return "ZWSP"
        default: return FallbackFonts.codepoints(symbol)
        }
    }
}
