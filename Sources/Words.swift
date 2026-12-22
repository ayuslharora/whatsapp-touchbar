import AppKit

/// Next-word suggestions from macOS, as in ClaudeTouchBar.
enum Words {
    private static let tag = NSSpellChecker.uniqueSpellDocumentTag()

    /// The unfinished word at the end ("" after a space).
    static func partial(_ text: String) -> String { String(text.reversed().prefix { !$0.isWhitespace }.reversed()) }

    static func suggest(for text: String, done: @escaping ([String]) -> Void) {
        let partial = partial(text), recent = String(text.suffix(200))
        guard !recent.isEmpty, partial.allSatisfy({ $0.isLetter || $0 == "'" || $0 == "’" }) else { done([]); return }
        NSSpellChecker.shared.requestCandidates(
            forSelectedRange: NSRange(location: (recent as NSString).length, length: 0), in: recent,
            types: NSTextCheckingAllTypes, options: nil, inSpellDocumentWithTag: tag) { _, results in
                let found = choose(results.compactMap(\.replacementString), partial: partial)
                DispatchQueue.main.async { done(found) }
            }
    }

    static func choose(_ options: [String], partial: String) -> [String] {
        var out: [String] = []
        for o in options.map({ $0.trimmingCharacters(in: .whitespaces) }) {
            guard !o.isEmpty, o != partial, !out.contains(o), o.count <= 18,
                  o.allSatisfy({ $0.isLetter || "'’- ".contains($0) }) else { continue }
            out.append(o)
            if out.count == 3 { break }
        }
        return out
    }
}
