import Foundation

/// Asks an open model on Groq, which answers in about half a second. Used only if you have put a Groq key in ~/.config/groq/key.
enum Groq {
    private static let model = "openai/gpt-oss-120b"

    static var key: String? {
        let text = try? String(contentsOfFile: NSHomeDirectory() + "/.config/groq/key", encoding: .utf8)
        return text.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
    }

    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral       // keeps nothing on disk
        c.timeoutIntervalForRequest = 8
        c.timeoutIntervalForResource = 12
        return URLSession(configuration: c)
    }()

    private struct Reply: Decodable {
        struct Choice: Decodable { struct Message: Decodable { let content: String? }; let message: Message; let finish_reason: String? }
        let choices: [Choice]
    }

    /// Blocks until it answers. Nil without a key, offline, over the free limit, or cut short.
    static func ask(_ text: String, rules: String) -> String? {
        guard let key else { return nil }
        var request = URLRequest(url: URL(string: "https://api.groq.com/openai/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "model": model, "temperature": 0, "reasoning_effort": "low",
            "messages": [["role": "system", "content": rules], ["role": "user", "content": text]],
        ] as [String: Any])
        var answer: String?
        let done = DispatchSemaphore(value: 0)
        session.dataTask(with: request) { data, response, _ in
            if (response as? HTTPURLResponse)?.statusCode == 200, let data,
               let choice = (try? JSONDecoder().decode(Reply.self, from: data))?.choices.first, choice.finish_reason == "stop" {
                answer = choice.message.content
            }
            done.signal()
        }.resume()
        done.wait()
        return answer
    }
}
