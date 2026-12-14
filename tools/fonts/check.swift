import Foundation

@main enum FontCheck {
    static func main() throws {
        let arguments = CommandLine.arguments
        let fonts = FallbackFonts(folder: URL(fileURLWithPath: arguments[1]))
        let symbols = try JSONDecoder().decode([String].self, from: Data(contentsOf: URL(fileURLWithPath: arguments[2])))
        var system = 0, bundled = 0, codes: [String] = []
        for symbol in symbols {
            switch fonts.ink(for: symbol) {
            case .system: system += 1
            case .bundled: bundled += 1
            case .code(let code): codes.append(code)
            }
        }
        let result: [String: Any] = ["system": system, "bundled": bundled, "codes": codes]
        FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: result))
    }
}
