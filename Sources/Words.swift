import AppKit

/// Next-word suggestions from macOS, with help from Spelling when a word is badly misspelled.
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
                let sounds = misspelled(partial) ? Spelling.shared.guesses(for: partial) : []
                DispatchQueue.main.async { done(merge(found, sounds, typed: partial)) }
            }
    }

    private static func misspelled(_ word: String) -> Bool {
        word.count > 3 && NSSpellChecker.shared.checkSpelling(of: word, startingAt: 0).length > 0
    }

    /// Words both lists agree on come first. Rare words from macOS ("averrable") go behind common ones.
    static func merge(_ mac: [String], _ sounds: [String], typed: String, knows: (String) -> Bool = Spelling.shared.knows) -> [String] {
        // A short word that macOS can finish is probably just not typed out yet.
        let unfinished = typed.count < 6 && mac.first.map { $0.lowercased().hasPrefix(typed.lowercased()) && knows($0) } == true
        guard !sounds.isEmpty, !unfinished else { return mac }
        var scores: [(word: String, score: Double)] = []
        for (i, w) in mac.enumerated() { scores.append((w, (knows(w) ? 1.1 : 0.35) / Double(i + 1))) }
        for (i, w) in sounds.enumerated() {
            let more = 1 / Double(i + 1)
            if let at = scores.firstIndex(where: { $0.word.lowercased() == w.lowercased() }) { scores[at].score += more } else { scores.append((w, more)) }
        }
        return scores.enumerated().sorted { ($1.element.score, $0.offset) < ($0.element.score, $1.offset) }.prefix(3).map(\.element.word)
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
