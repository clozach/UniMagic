import Foundation

/// One paid OpenRouter request that answers in a strict JSON shape. No retries: each request is the person's choice.
enum ModelRequest {
    typealias Load = (URLRequest) async throws -> (Data, URLResponse)

    private struct Reply: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String? }
            let message: Message?
            let finish_reason: String?
        }
        let choices: [Choice]?
    }

    static func send<T: Decodable>(instruction: String, words: String, key: String, format: [String: Any],
                                   load: Load) async throws -> T {
        try Task.checkCancellation()
        let request = try makeRequest(instruction: instruction, words: words, key: key, format: format)
        let answer: (Data, URLResponse)
        do { answer = try await load(request) } catch {
            try Task.checkCancellation()
            if let error = error as? URLError, error.code == .notConnectedToInternet { throw error }
            throw failure(nil)
        }
        let status = (answer.1 as? HTTPURLResponse)?.statusCode
        guard status == 200, let choice = (try? JSONDecoder().decode(Reply.self, from: answer.0))?.choices?.first,
              choice.finish_reason == "stop", let content = choice.message?.content,
              let result = try? JSONDecoder().decode(T.self, from: Data(content.utf8)) else { throw failure(status) }
        return result
    }

    static func format(name: String, fields: [String: Any]) -> [String: Any] {
        ["type": "json_schema", "json_schema": ["name": name, "strict": true,
                "schema": ["type": "object", "properties": fields, "required": fields.keys.sorted(), "additionalProperties": false]]]
    }

    private static func makeRequest(instruction: String, words: String, key: String, format: [String: Any]) throws -> URLRequest {
        let args: [String: Any] = [
            "model": "google/gemini-2.5-flash-lite",
            "stream": false, "temperature": 0, "response_format": format, "max_tokens": 2048,
            "provider": ["allow_fallbacks": true, "require_parameters": true,
                         "max_price": ["prompt": 0.4, "completion": 1.6, "request": 0]],
            "messages": [["role": "system", "content": instruction],
                         ["role": "user", "content": [["type": "text", "text": words]]]]
        ]
        var request = URLRequest(url: URL(string: "https://openrouter.ai/api/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 90
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: args)
        return request
    }

    private static func failure(_ status: Int?) -> CollectionError {
        switch status {
        case 401, 403: return .message("OpenRouter declined the key. Check it in key settings.")
        case 402: return .message("Your OpenRouter account needs credit.")
        case 429: return .message("OpenRouter is busy. Your request is still here.")
        case 404: return .message("No model is available within the price limit.")
        case 200: return .message("OpenRouter returned an incomplete answer. Your request is still here.")
        default: return .message("OpenRouter could not finish the request. Your request is still here.")
        }
    }
}
