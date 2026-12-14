import CoreText
import Foundation

@main enum GlyphCoverage {
    static func main() throws {
        let arguments = CommandLine.arguments
        switch arguments.dropFirst().first {
        case "scan" where arguments.count == 5: try scan(glyphs: arguments[2], fonts: folder(arguments[3]), output: arguments[4])
        case "picture" where arguments.count > 3: try picture(arguments.dropFirst(3), fonts: folder(arguments[2]))
        default:
            FileHandle.standardError.write(Data("usage: unimagic-coverage scan <glyphs.tsv> <fonts> <coverage.json> | picture <fonts> <glyph>…\n".utf8))
            exit(64)
        }
    }

    private static func folder(_ path: String) -> FallbackFonts { FallbackFonts(folder: URL(fileURLWithPath: path, isDirectory: true)) }

    private static func scan(glyphs: String, fonts: FallbackFonts, output: String) throws {
        var build = "", bundled: [String: [String]] = [:], bare: [String] = [], codes: [String] = []
        for row in try String(contentsOfFile: glyphs, encoding: .utf8).split(separator: "\n") {
            let fields = row.split(separator: "\t", maxSplits: 1).map(String.init)
            guard fields.count == 2 else { continue }
            if fields[0] == "#build" { build = fields[1]; continue }
            switch fonts.ink(for: fields[1]) {
            case .system: break
            case .bundled(let text, let file):
                bundled[file, default: []].append(fields[0])
                if FallbackFonts.isMark(fields[1]), text == fields[1] { bare.append(fields[0]) }
            case .code: codes.append(fields[0])
            }
        }
        let key = "\(build) | \(ProcessInfo.processInfo.operatingSystemVersionString)"
        let result: [String: Any] = ["key": key, "bundled": bundled, "bare": bare, "codes": codes]
        try JSONSerialization.data(withJSONObject: result, options: .sortedKeys).write(to: URL(fileURLWithPath: output), options: .atomic)
    }

    private static func picture(_ symbols: ArraySlice<String>, fonts: FallbackFonts) throws {
        let pictures = Dictionary(symbols.compactMap { symbol in svg(symbol, fonts: fonts).map { (symbol, $0) } }, uniquingKeysWith: { first, _ in first })
        FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: pictures))
    }

    private static func svg(_ symbol: String, fonts: FallbackFonts) -> String? {
        guard let lettering = fonts.lettering(for: symbol, size: 100) else { return nil }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: lettering.text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): lettering.font,
        ]))
        var ascent: CGFloat = 0, descent: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, nil)), shape = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run), font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: count), positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            for (glyph, position) in zip(glyphs, positions) {
                guard let path = CTFontCreatePathForGlyph(font, glyph, nil) else { continue }
                shape.addPath(path, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: position.x, ty: ascent - position.y))
            }
        }
        guard !shape.isEmpty else { return nil }
        let frame = CGRect(x: 0, y: 0, width: width, height: ascent + descent).union(shape.boundingBoxOfPath)
        let box = [frame.minX, frame.minY, frame.width, frame.height].map(number).joined(separator: " ")
        return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(number(frame.width))\" height=\"\(number(frame.height))\" viewBox=\"\(box)\"><path fill=\"raycast-primary-text\" d=\"\(commands(shape))\"/></svg>"
    }

    private static func number(_ value: CGFloat) -> String { String(format: "%.1f", Double(value)) }

    private static func commands(_ path: CGPath) -> String {
        var result = ""
        path.applyWithBlock { element in
            let points = element.pointee.points
            func at(_ count: Int) -> String { (0..<count).map { number(points[$0].x) + " " + number(points[$0].y) }.joined(separator: " ") }
            switch element.pointee.type {
            case .moveToPoint: result += "M" + at(1)
            case .addLineToPoint: result += "L" + at(1)
            case .addQuadCurveToPoint: result += "Q" + at(2)
            case .addCurveToPoint: result += "C" + at(3)
            case .closeSubpath: result += "Z"
            @unknown default: break
            }
        }
        return result
    }
}
