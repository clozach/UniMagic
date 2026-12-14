import Foundation

@main struct TransformerGeneratorTests {
    private static let valid = #"{"name":"Reverse lines","icon":"↕","summary":"Turn the lines upside down.","keywords":["invert"],"steps":[{"kind":"reverseLines","find":null,"replacement":null}]}"#

    static func main() async throws {
        let created = try await propose(valid)
        precondition(UUID(uuidString: created.id) != nil && created.icon == "↕")
        let changed = try await propose(valid.replacingOccurrences(of: "Reverse lines", with: "Flip lines"), current: created)
        precondition(changed.id == created.id && changed.name == "Flip lines" && changed.steps == created.steps)

        for invalid in [
            valid.replacingOccurrences(of: "reverseLines", with: "executeShell"),
            valid.replacingOccurrences(of: "reverseLines", with: "replace"),
            valid.replacingOccurrences(of: "↕", with: "oversize"),
            valid.replacingOccurrences(of: #"[{"kind":"reverseLines","find":null,"replacement":null}]"#, with: "[]")
        ] {
            do {
                _ = try await propose(invalid)
                preconditionFailure("Invalid definition accepted")
            } catch { precondition(!error.localizedDescription.isEmpty) }
        }

        for request in ["  ", String(repeating: "a", count: 2049)] {
            do {
                _ = try await TransformerGenerator.generate(request, current: nil, key: "fixture") { _ in
                    preconditionFailure("Invalid input reached the network")
                }
                preconditionFailure("Invalid request accepted")
            } catch { precondition(!error.localizedDescription.isEmpty) }
        }
        print("Passed transformer creation, update, privacy, strict schema, input limits and invalid replies.")
    }

    private static func propose(_ content: String, current: Transformer? = nil) async throws -> Transformer {
        try await TransformerGenerator.generate("Reverse these lines", current: current, key: "fixture") { request in
            let data = request.httpBody!
            let body = try JSONSerialization.jsonObject(with: data) as! [String: Any]
            let format = body["response_format"] as! [String: Any]
            let schema = format["json_schema"] as! [String: Any]
            precondition(schema["name"] as? String == "transformer" && schema["strict"] as? Bool == true)
            let messages = body["messages"] as! [[String: Any]]
            let parts = messages[1]["content"] as! [[String: String]]
            precondition(messages.count == 2 && parts.count == 1 && parts[0]["type"] == "text")
            let input = try JSONSerialization.jsonObject(with: Data(parts[0]["text"]!.utf8)) as! [String: Any]
            precondition(input["request"] as? String == "Reverse these lines")
            if let current {
                let definition = input["current"] as! [String: Any]
                precondition(definition["name"] as? String == current.name)
                precondition(Set(definition.keys) == ["name", "icon", "summary", "keywords", "steps"])
            } else { precondition(input.count == 1) }

            let choice: [String: Any] = ["finish_reason": "stop", "message": ["content": content]]
            let result: [String: Any] = ["choices": [choice], "usage": ["cost": 0]]
            return (try JSONSerialization.data(withJSONObject: result),
                    HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
    }
}
