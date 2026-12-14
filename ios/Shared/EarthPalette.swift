import SwiftUI
import UIKit

enum EarthPalette {
    private static func tone(_ light: UInt32, _ dark: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) }
    }
    static func rgb(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
    static let paper = tone(0xF3EEE5, 0x221C17)
    static let paperRaised = tone(0xE8DFD1, 0x2F2721)
    static let ink = tone(0x3D2F25, 0xEBDDC8)
    static let inkMuted = tone(0x7D6B5C, 0xA8978A)
    static let accent = tone(0xA65A36, 0xD9946A)
    static let ground = tone(0xE9DFCF, 0x2B221B)
    static let sky = tone(0xE7EDEA, 0x1C1A27)
    static let pebble = tone(0xFCF8F1, 0x41362D)
    static let ember = tone(0xC25A3C, 0xE8B25A)
    static let glowCore = tone(0xFFE9B0, 0xF2C169)
    static let marigold = tone(0xE8AE45, 0xE0A54A)
    static let coral = tone(0xDD7462, 0xD0705F)
    static let powder = tone(0x93B4D1, 0x7A9CBD)
    static let moss = tone(0x92C3A4, 0x78AD8D)
    static let rose = tone(0xE3A3A6, 0xC48489)
    static let tileInk = rgb(0x2A1F18)
    static let tesserae = [coral, powder, moss, marigold, rose]
    static let backdrop: [(color: UIColor, at: CGFloat)] = [(sky, 0), (paper, 0.24), (paper, 0.6), (ground, 0.88), (ground, 1)]
    static func backdrop(at fraction: CGFloat) -> UIColor {
        let y = min(1, max(0, fraction))
        guard let upper = backdrop.firstIndex(where: { $0.at >= y }), upper > 0 else { return backdrop[0].color }
        let from = backdrop[upper - 1], to = backdrop[upper]
        return blend(from.color, to.color, (y - from.at) / max(0.0001, to.at - from.at))
    }
    static func blend(_ base: UIColor, _ tint: UIColor, _ amount: CGFloat) -> UIColor {
        UIColor { traits in
            func parts(_ color: UIColor) -> (CGFloat, CGFloat, CGFloat) {
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                color.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
                return (r, g, b)
            }
            let a = parts(base), b = parts(tint)
            return UIColor(red: a.0 + (b.0 - a.0) * amount, green: a.1 + (b.1 - a.1) * amount, blue: a.2 + (b.2 - a.2) * amount, alpha: 1)
        }
    }
}

extension Color {
    static let earthPaper = Color(uiColor: EarthPalette.paper)
    static let earthPaperRaised = Color(uiColor: EarthPalette.paperRaised)
    static let earthInk = Color(uiColor: EarthPalette.ink)
    static let earthInkMuted = Color(uiColor: EarthPalette.inkMuted)
    static let earthAccent = Color(uiColor: EarthPalette.accent)
    static let earthGround = Color(uiColor: EarthPalette.ground)
    static let earthSky = Color(uiColor: EarthPalette.sky)
    static let earthPebble = Color(uiColor: EarthPalette.pebble)
    static let earthEmber = Color(uiColor: EarthPalette.ember)
    static let earthMarigold = Color(uiColor: EarthPalette.marigold)
    static let earthCoral = Color(uiColor: EarthPalette.coral)
    static let earthPowder = Color(uiColor: EarthPalette.powder)
    static let earthMoss = Color(uiColor: EarthPalette.moss)
    static let earthRose = Color(uiColor: EarthPalette.rose)
}

final class GlyphTile: UIControl {
    let face = GlyphFace()
    let icon = UIImageView()
    override init(frame: CGRect) {
        super.init(frame: frame)
        icon.contentMode = .center; icon.tintColor = EarthPalette.ink
        [face, icon].forEach { $0.isUserInteractionEnabled = false; addSubview($0) }
        isAccessibilityElement = true; accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func layoutSubviews() {
        super.layoutSubviews()
        face.frame = bounds; icon.frame = bounds
    }
    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.45 : 1 } }
    override var isEnabled: Bool {
        didSet { alpha = isEnabled ? 1 : 0.4; accessibilityTraits = isEnabled ? .button : [.button, .notEnabled] }
    }
}

struct GlyphTileStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundStyle(Color.earthInk).opacity(configuration.isPressed ? 0.45 : 1)
    }
}
