import SwiftUI
import UIKit
import CoreText

// Behavior and checks: projects/unimagic/glyph-bounds.md
struct GlyphBox {
    let line: CTLine
    let width: CGFloat
    let ascent: CGFloat
    let descent: CGFloat
    var height: CGFloat { ascent + descent }

    static func fit(_ text: String, font: UIFont, within size: CGSize, minimumScale: CGFloat = 0.15) -> GlyphBox {
        let natural = measure(text, font: font)
        guard size.width > 0, size.height > 0, natural.width > 0, natural.height > 0 else { return natural }
        let scale = max(minimumScale, min(size.width / natural.width, (size.height + 1) / natural.height))
        guard scale < 1 else { return natural }
        return measure(text, font: CTFontCreateCopyWithAttributes(font as CTFont, font.pointSize * scale, nil, nil) as UIFont)
    }

    static func measure(_ text: String, font: UIFont) -> GlyphBox {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        return GlyphBox(line: line, width: width, ascent: ascent, descent: descent)
    }
}

final class GlyphFace: UIView {
    private(set) var text = ""
    private var font = UIFont.systemFont(ofSize: 30)
    private var outlined = false
    var inset: CGFloat = 2

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear
        contentMode = .redraw; isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ text: String, font: UIFont, outlined: Bool) {
        guard text != self.text || font != self.font || outlined != self.outlined else { return }
        self.text = text; self.font = font; self.outlined = outlined
        setNeedsDisplay()
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard !text.isEmpty, let context = UIGraphicsGetCurrentContext() else { return }
        let box = GlyphBox.fit(text, font: font, within: CGSize(width: bounds.width - inset * 2, height: bounds.height))
        let pixel = 1 / max(1, traitCollection.displayScale)
        let snap = { (value: CGFloat) in (value / pixel).rounded() * pixel }
        let frame = CGRect(x: snap(bounds.midX - box.width / 2), y: snap(bounds.midY - box.height / 2),
                           width: snap(box.width), height: snap(box.height))
        let ink = EarthPalette.ink.resolvedColor(with: traitCollection)

        if outlined, frame.width > 0, frame.height > 0 {
            context.saveGState()
            context.setStrokeColor(ink.withAlphaComponent(0.45).cgColor)
            context.setLineWidth(pixel)
            context.setLineDash(phase: 0, lengths: [2, 2])
            context.stroke(frame.insetBy(dx: pixel / 2, dy: pixel / 2))
            context.restoreGState()
        }

        context.saveGState()
        context.textMatrix = .identity
        context.translateBy(x: 0, y: bounds.height)
        context.scaleBy(x: 1, y: -1)
        context.setFillColor(ink.cgColor)
        context.textPosition = CGPoint(x: frame.minX, y: bounds.height - (frame.minY + box.ascent))
        CTLineDraw(box.line, context)
        context.restoreGState()
    }
}

struct GlyphFaceView: UIViewRepresentable {
    let text: String
    let font: UIFont
    let outlined: Bool
    func makeUIView(context: Context) -> GlyphFace { GlyphFace() }
    func updateUIView(_ face: GlyphFace, context: Context) { face.show(text, font: font, outlined: outlined) }
}
