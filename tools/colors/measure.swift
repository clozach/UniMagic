import AppKit
import CoreText
import Foundation

/// Draws every symbol with this Mac's fonts and measures the ink of the ones Apple draws in colour.
/// Reads [[id, symbol], …]; writes the coloured ones as {id: [[share, L, C, h], …]} in OKLCH, largest share first.
struct Swatch { var weight = 0.0, l = 0.0, a = 0.0, b = 0.0 }

let side = 128, size = CGFloat(96)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let font = CTFontCreateUIFontForLanguage(.system, size, nil)!

func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }

func oklab(_ red: Double, _ green: Double, _ blue: Double) -> (Double, Double, Double) {
    let r = linear(red), g = linear(green), b = linear(blue)
    let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
}

func swatches(_ symbol: String) -> [[Double]]? {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: symbol, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true
    ]))
    let runs = CTLineGetGlyphRuns(line) as! [CTRun]
    let coloured = runs.contains { run in
        let attributes = CTRunGetAttributes(run) as! [String: Any]
        let face = attributes[kCTFontAttributeName as String] as! CTFont
        return CTFontGetSymbolicTraits(face).contains(.traitColorGlyphs) && CTRunGetGlyphCount(run) > 0
    }
    guard coloured else { return nil }
    let bounds = CTLineGetImageBounds(line, nil).union(CTLineGetBoundsWithOptions(line, .useGlyphPathBounds))
    let context = CGContext(data: nil, width: side * 2, height: side, bitsPerComponent: 8, bytesPerRow: side * 8,
                            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.textPosition = CGPoint(x: 8 - min(0, bounds.minX), y: 24)
    CTLineDraw(line, context)
    let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
    var bins: [Int: Swatch] = [:], total = 0.0
    for i in 0..<(side * 2 * side) {
        let alpha = Double(bytes[i * 4 + 3]) / 255
        guard alpha > 0.5 else { continue }
        func channel(_ c: Int) -> Double { min(1, Double(bytes[i * 4 + c]) / 255 / alpha) }
        let (l, a, b) = oklab(channel(0), channel(1), channel(2))
        let key = Int(l * 24) * 10_000 + Int((a + 0.5) * 60) * 100 + Int((b + 0.5) * 60)
        var bin = bins[key, default: Swatch()]
        bin.weight += alpha; bin.l += l * alpha; bin.a += a * alpha; bin.b += b * alpha
        bins[key] = bin
        total += alpha
    }
    guard total > 0 else { return [] }
    return bins.values.map { bin in
        let l = bin.l / bin.weight, a = bin.a / bin.weight, b = bin.b / bin.weight
        let hue = atan2(b, a) * 180 / .pi
        return [bin.weight / total, l, (a * a + b * b).squareRoot(), hue < 0 ? hue + 360 : hue]
            .map { ($0 * 10_000).rounded() / 10_000 }
    }.sorted { ($0[0], $0[1], $0[3]) > ($1[0], $1[1], $1[3]) }
}

let input = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [[String]]
var output: [String: [[Double]]] = [:]
for pair in input { if let found = swatches(pair[1]) { output[pair[0]] = found } }
let emoji = CTFontCreateWithName("Apple Color Emoji" as CFString, 12, nil)
let document: [String: Any] = ["font": CTFontCopyName(emoji, kCTFontVersionNameKey)! as String,
                               "system": ProcessInfo.processInfo.operatingSystemVersionString, "glyphs": output]
try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys]).write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
print("\(output.count) of \(input.count) symbols are drawn in colour; \(document["font"]!)")
