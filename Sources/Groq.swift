import Foundation

/// Asks an open model on Groq, which answers in about half a second. Used only if you have put a Groq key in ~/.config/groq/key.
/// The file can hold several keys, one per line. They are tried from the top.
enum Groq {
    private static let model = "openai/gpt-oss-120b"

    /// One key per line. Empty lines and lines starting with # are skipped.
    static func keys(in text: String) -> [String] {
        var found: [String] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let k = line.trimmingCharacters(in: .whitespaces)
            if !k.isEmpty, !k.hasPrefix("#"), !found.contains(k) { found.append(k) }
        }
        return found
    }

    /// How long to leave a key alone after this answer. Nil means the key isn't the problem, so another wouldn't help.
    static func rest(status: Int, retryAfter: String?) -> TimeInterval? {
        switch status {
        case 429: return min(max(retryAfter.flatMap(TimeInterval.init) ?? 60, 1), 3600)     // over its limit
        case 401, 403: return 3600                                                         // wrong, deleted or blocked
        default: return nil
        }
    }

    private static var resting: [String: Date] = [:]        // in memory only
    private static let lock = NSLock()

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

    /// Blocks until it answers. Nil without a key, offline, with every key over its limit, or cut short.
    static func ask(_ text: String, rules: String) -> String? {
        let file = (try? String(contentsOfFile: NSHomeDirectory() + "/.config/groq/key", encoding: .utf8)) ?? ""
        for key in keys(in: file) {
            if let until = lock.withLock({ resting[key] }), until > Date() { continue }
            let (answer, pause) = send(text, rules: rules, key: key)
            guard let pause else { return answer }
            lock.withLock { resting[key] = Date().addingTimeInterval(pause) }
        }
        return nil
    }

    private static func send(_ text: String, rules: String, key: String) -> (answer: String?, pause: TimeInterval?) {
        var request = URLRequest(url: URL(string: "https://api.groq.com/openai/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "model": model, "temperature": 0, "reasoning_effort": "low",
            "messages": [["role": "system", "content": rules], ["role": "user", "content": text]],
        ] as [String: Any])
        var answer: String?, pause: TimeInterval?
        let done = DispatchSemaphore(value: 0)
        session.dataTask(with: request) { data, response, _ in
            let http = response as? HTTPURLResponse
            pause = http.flatMap { rest(status: $0.statusCode, retryAfter: $0.value(forHTTPHeaderField: "retry-after")) }
            if http?.statusCode == 200, let data,
               let choice = (try? JSONDecoder().decode(Reply.self, from: data))?.choices.first, choice.finish_reason == "stop" {
                answer = choice.message.content
            }
            done.signal()
        }.resume()
        done.wait()
        return (answer, pause)
    }
}
