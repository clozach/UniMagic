import CoreText
import Foundation

@main enum GlyphTable {
static func main() throws {
let arguments = CommandLine.arguments
let folder = URL(fileURLWithPath: arguments[1])
let files = arguments.dropFirst(3)
let scalars = Set(try String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").compactMap { UInt32($0, radix: 16) }).sorted()
let fonts = files.map { file -> CTFont in
    let descriptors = CTFontManagerCreateFontDescriptorsFromURL(folder.appendingPathComponent(file) as CFURL) as! [CTFontDescriptor]
    return CTFontCreateWithFontDescriptor(descriptors[0], 100, nil)
}
func inks(_ font: CTFont, _ scalar: UInt32) -> Bool {
    guard let value = UnicodeScalar(scalar) else { return false }
    let units = Array(String(value).utf16)
    var glyphs = [CGGlyph](repeating: 0, count: units.count)
    guard CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count), glyphs[0] != 0 else { return false }
    guard let path = CTFontCreatePathForGlyph(font, glyphs[0], nil), !path.boundingBox.isEmpty else { return false }
    return FallbackFonts.drawable(String(value), with: font, requiresCarrier: false) != nil
}
var runs: [[UInt32]] = []
for scalar in scalars {
    guard let index = fonts.firstIndex(where: { inks($0, scalar) }) else { continue }
    if let last = runs.last, last[1] + 1 == scalar, last[2] == UInt32(index) { runs[runs.count - 1][1] = scalar }
    else { runs.append([scalar, scalar, UInt32(index)]) }
}
let data = try JSONSerialization.data(withJSONObject: ["fonts": Array(files), "runs": runs], options: [.sortedKeys, .withoutEscapingSlashes])
FileHandle.standardOutput.write(data)
}
}
