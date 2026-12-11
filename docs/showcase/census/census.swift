import AppKit
import CoreText
import Foundation

struct Record: Decodable {
  let symbol: String
  let hexseq: String
}

struct Corpus: Decodable {
  let build: String
  let records: [Record]
}

enum Kind: String, Encodable {
  case outline, colour, blank, missing
}

struct Row: Encodable {
  let hexseq: String
  let symbol: String
  let kind: Kind
  let font: String?
}

struct Summary: Encodable {
  let build: String
  let records: Int
  let kinds: [String: Int]
  let fonts: [String: Int]
  let rows: [Row]
}

private enum Probe {
  static let face = "HelveticaNeue"
  static let pointSize: CGFloat = 100
  static let missingFont = "LastResort"
  static let colourFont = "AppleColorEmoji"
  static let notdef: CGGlyph = 0
  static let usage = "usage: census <corpus.json> <out.json>"
  static let failure: Int32 = 2
}

struct Reading {
  let kind: Kind
  let fonts: [String]
}

func read(_ symbol: String, base: CTFont) -> Reading {
  let attributed = NSAttributedString(string: symbol, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): base])
  let runs = CTLineGetGlyphRuns(CTLineCreateWithAttributedString(attributed)) as! [CTRun]
  let measured = runs.map { run -> (name: String, glyphs: [CGGlyph], outlined: Bool) in
    let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
    let count = CTRunGetGlyphCount(run)
    var glyphs = [CGGlyph](repeating: 0, count: count)
    CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
    let outlined = glyphs.contains { glyph in CTFontCreatePathForGlyph(font, glyph, nil).map { !$0.isEmpty } ?? false }
    return (CTFontCopyPostScriptName(font) as String, glyphs, outlined)
  }
  let fonts = measured.map(\.name)
  let glyphCount = measured.reduce(0) { $0 + $1.glyphs.count }
  let missing = glyphCount == 0 || fonts.contains(Probe.missingFont) || measured.contains { $0.glyphs.contains(Probe.notdef) }
  let kind: Kind = missing ? .missing : fonts.contains(Probe.colourFont) ? .colour : measured.contains(where: \.outlined) ? .outline : .blank
  return Reading(kind: kind, fonts: fonts)
}

func census(_ corpus: Corpus) -> Summary {
  let base = CTFontCreateWithName(Probe.face as CFString, Probe.pointSize, nil)
  let readings = corpus.records.map { ($0, read($0.symbol, base: base)) }
  let rows = readings.map { record, reading in Row(hexseq: record.hexseq, symbol: record.symbol, kind: reading.kind, font: reading.kind == .missing ? nil : reading.fonts.first) }
  let kinds = Dictionary(grouping: rows, by: \.kind.rawValue).mapValues(\.count)
  let fonts = readings.filter { $0.1.kind != .missing }.flatMap { Set($0.1.fonts) }.reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
  return Summary(build: corpus.build, records: corpus.records.count, kinds: kinds, fonts: fonts, rows: rows)
}

func fail(_ message: String) -> Never {
  FileHandle.standardError.write(Data((message + "\n").utf8))
  exit(Probe.failure)
}

func readCorpus(_ path: String) -> Corpus {
  let data: Data
  do { data = try Data(contentsOf: URL(fileURLWithPath: path)) } catch {
    fail("cannot read the corpus at \(path): \(error.localizedDescription). Make it with `pnpm gen` at the top of the source")
  }
  do { return try JSONDecoder().decode(Corpus.self, from: data) } catch {
    fail("the corpus at \(path) is not a UniMagic corpus (build and records of symbol and hexseq): \(error)")
  }
}

func write(_ summary: Summary, to path: String) {
  do { try JSONEncoder().encode(summary).write(to: URL(fileURLWithPath: path)) } catch {
    fail("cannot write the census to \(path): \(error.localizedDescription)")
  }
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count == 2 else { fail(Probe.usage) }
let corpus = readCorpus(arguments[0])
guard !corpus.records.isEmpty else { fail("the corpus at \(arguments[0]) holds no records") }
let summary = census(corpus)
write(summary, to: arguments[1])
print("records", summary.records, "kinds", summary.kinds.sorted { $0.key < $1.key })
print("fonts", summary.fonts.count)
