import Foundation

@main enum TransformerTests {
    static func main() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        var book = try TransformerLibrary.read(from: url)
        let upper = book.items[0], lower = book.items[1]
        func check(_ actual: String, _ expected: String) {
            precondition(actual.utf8.elementsEqual(expected.utf8), "\(actual) ≠ \(expected)")
        }
        check(try upper.apply(to: "straße\né 🧘🏻‍♀️"), "STRASSE\nÉ 🧘🏻‍♀️")
        check(try lower.apply(to: "JELLY BELLY… É"), "jelly belly… é")
        precondition(book.search("all ca") == [upper])
        precondition(book.search("WHISPER") == [lower])
        book.learning = book.learning.teach(term: "Murmur", hexseq: lower.id)
        var draft = Transformer(id: "echo", name: "Echo", icon: "↶", summary: "Reverse the lines",
                                keywords: ["mirror"], steps: [.init(kind: .reverseLines)])
        check(try draft.apply(to: "a\r\nb\r\n"), "b\r\na\r\n")
        try book.put(draft)
        draft.steps = [.init(kind: .replace, find: "...", replacement: "…"), .init(kind: .lowercase)]
        check(try draft.apply(to: "WOW...\n\n"), "wow…\n\n")
        try book.put(draft)
        try book.save(to: url)
        let saved = try TransformerLibrary.read(from: url)
        precondition(saved == book && saved.items.count == 3 && saved.search("murmur") == [lower])
        draft.steps = [.init(kind: .replace, find: "", replacement: "!")]
        precondition((try? draft.validated()) == nil)
        draft.steps = [.init(kind: .replace, find: "a", replacement: String(repeating: "a", count: 128))]
        precondition((try? draft.apply(to: String(repeating: "a", count: 1025))) == nil)
        let corrupt = Data("invalid".utf8)
        try corrupt.write(to: url)
        do { try book.save(to: url); fatalError("Overwrote unreadable library") } catch {}
        let data = try Data(contentsOf: url)
        precondition(data == corrupt)
        print("Transformer engine and persistence passed")
    }
}
