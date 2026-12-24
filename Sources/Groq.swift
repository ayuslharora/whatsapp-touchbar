import Foundation

/// Asks an open model on Groq, which answers in about half a second. Used only if you have added a Groq key, in the app's window
/// or in ~/.config/groq/key. The file can hold several keys, one per line. They are tried from the top.
enum Groq {
    static let fixer = "openai/gpt-oss-120b"
    private static let file = URL(fileURLWithPath: NSHomeDirectory() + "/.config/groq/key")

    static var saved: [String] { keys(in: (try? String(contentsOf: file, encoding: .utf8)) ?? "") }

    /// The key file with keys added or one taken out. Your own notes in it stay.
    static func edit(_ text: String, add: [String] = [], remove: String? = nil) -> String {
        var lines = text.components(separatedBy: .newlines).filter { $0.trimmingCharacters(in: .whitespaces) != remove }
        while lines.last?.isEmpty == true { lines.removeLast() }
        let have = keys(in: text)
        for k in add where !have.contains(k) && !lines.contains(k) { lines.append(k) }
        return lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
    }

    /// Only you can read the file.
    static func save(add: [String] = [], remove: String? = nil) -> Bool {
        let f = FileManager.default, folder = file.deletingLastPathComponent()
        let text = edit((try? String(contentsOf: file, encoding: .utf8)) ?? "", add: add, remove: remove)
        try? f.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        guard (try? Data(text.utf8).write(to: file, options: .atomic)) != nil else { return false }
        try? f.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        lock.withLock { resting = [:] }
        return true
    }

    /// Whether Groq accepts a key. Nil when it can't be reached. Doesn't use up the limit.
    static func accepts(_ key: String) async -> Bool? {
        var request = URLRequest(url: URL(string: "https://api.groq.com/openai/v1/models")!)
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        guard let (_, response) = try? await session.data(for: request), let status = (response as? HTTPURLResponse)?.statusCode else { return nil }
        return status == 200 ? true : status == 401 || status == 403 ? false : nil
    }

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
    static func ask(_ text: String, rules: String, model: String = fixer, json: Bool = false, before end: Date = .distantFuture) -> String? {
        for key in saved where Date() < end {
            // Each model has its own limit, so a key can be used up for one and fine for another.
            let use = key + " " + model
            if let until = lock.withLock({ resting[use] }), until > Date() { continue }
            let (answer, pause) = send(text, rules: rules, key: key, model: model, json: json, wait: min(8, max(1, end.timeIntervalSinceNow)))
            guard let pause else { return answer }
            lock.withLock { resting[use] = Date().addingTimeInterval(pause) }
        }
        return nil
    }

    private static func send(_ text: String, rules: String, key: String, model: String, json: Bool, wait: TimeInterval) -> (answer: String?, pause: TimeInterval?) {
        var request = URLRequest(url: URL(string: "https://api.groq.com/openai/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = wait
        var body: [String: Any] = ["model": model, "temperature": json ? 0.3 : 0, "reasoning_effort": model.hasPrefix("qwen") ? "none" : "low",
                                   "messages": [["role": "system", "content": rules], ["role": "user", "content": text]]]
        if json { body["response_format"] = ["type": "json_object"]; body["max_completion_tokens"] = 400 }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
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
