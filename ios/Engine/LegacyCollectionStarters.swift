import CryptoKit
import Foundation

enum LegacyCollectionStarters {
    // SHA-256 of the ordered UTF-8 id, symbol and name, each followed by NUL, as shipped in 1.0.13.
    private static let fingerprints = [
        "Writing": "9010a0870dcc1bb0c05c661adc43c59d6654aff115cb967e5fa498172eab3501",
        "Numbers": "591919d8938fa40f213aba53828b9f20e9925ce2ca9e8972f52df210d778e146",
        "Stars & bullets": "bb52240c1c0127a5bbeeece3daa7eeb06c441bd2f29b6f980c6c1c1598d86da4",
        "Enclosed numbers": "75133e1e3be145dde072cfab5338a74427d4d603a4f1c804bfaf71f3c5d8d105",
        "Enclosed letters": "b14c30f60f6041e0e45faf6f1716049f0e5b892707b0860d0c511b0dbb1ef7be",
        "Music": "11fc735dd95b3e4c519d950c62bc1d59eab7c2fc7455937136fccc5d7404d768"
    ]

    static func isUntouched(_ collection: GlyphCollection) -> Bool {
        guard collection.id == "legacy:" + collection.name,
              let expected = fingerprints[collection.name] else { return false }
        var bytes = Data()
        for glyph in collection.glyphs {
            for field in [glyph.id, glyph.symbol, glyph.name] {
                bytes.append(contentsOf: field.utf8)
                bytes.append(0)
            }
        }
        return SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() == expected
    }
}
