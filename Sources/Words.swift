import AppKit

/// Next-word suggestions from macOS, with help from Spelling when a word is badly misspelled.
enum Words {
    private static let tag = NSSpellChecker.uniqueSpellDocumentTag()

    /// On a Mac set to English, keeps macOS from taking a short draft for Turkish or Danish. Affects only this app.
    static func stayInEnglish() {
        let c = NSSpellChecker.shared
        guard let first = c.userPreferredLanguages.first, first.hasPrefix("en") else { return }
        c.automaticallyIdentifiesLanguages = false
        c.setLanguage(first)
    }

    /// The unfinished word at the end ("" after a space).
    static func partial(_ text: String) -> String { String(text.reversed().prefix { !$0.isWhitespace }.reversed()) }

    /// Where the cursor is in the draft.
    struct Place: Equatable {
        let before: String, after: String
        init(before: String, after: String) { self.before = before; self.after = after }
        /// `at` counts the way macOS does, in UTF-16.
        init?(_ text: String, at: Int) {
            let t = text as NSString
            guard at >= 0, at <= t.length else { return nil }
            self.init(before: t.substring(to: at), after: t.substring(from: at))
        }

        /// The rest of the word the cursor is in. Just before a word, that word is left alone.
        private var tail: String { partial(before).isEmpty ? "" : String(after.prefix { $0.isLetter || $0 == "'" || $0 == "’" }) }
        /// The draft up to the end of the word at the cursor.
        var text: String { before + tail }

        struct Swap: Equatable { let right: Int, back: Int, type: String }
        /// The keys that put `word` in place of the one at the cursor: go right, delete back, type.
        func swap(for word: String) -> Swap {
            let head = partial(before), next = after.dropFirst(tail.count).first
            let end = next == nil || next!.isLetter || next!.isNumber ? " " : ""
            if tail.isEmpty, word.hasPrefix(head) { return Swap(right: 0, back: 0, type: word.dropFirst(head.count) + end) }
            return Swap(right: tail.count, back: head.count + tail.count, type: word + end)
        }
    }

    static func suggest(for text: String, done: @escaping ([String]) -> Void) {
        let partial = partial(text), recent = String(text.suffix(200))
        guard !recent.isEmpty, partial.allSatisfy({ $0.isLetter || $0 == "'" || $0 == "’" }) else { done([]); return }
        let yours = Habits.shared.finishing(partial), isYours = Habits.shared.knows(partial)
        NSSpellChecker.shared.requestCandidates(
            forSelectedRange: NSRange(location: (recent as NSString).length, length: 0), in: recent,
            types: NSTextCheckingAllTypes, options: nil, inSpellDocumentWithTag: tag) { _, results in
                let mac = choose(results.compactMap(\.replacementString), partial: partial)
                let isWord = isYours || Hinglish.shared.knows(partial)
                let sounds = !isWord && misspelled(partial) ? Spelling.shared.guesses(for: partial) : []
                let found = arrange(partial, after: String(recent.dropLast(partial.count)), mac: mac, sounds: sounds, yours: yours, isWord: isWord)
                DispatchQueue.main.async { done(found) }
            }
    }

    /// Puts the sources together. `isWord` means what is typed is fine as it is: Hinglish, or a word of yours.
    static func arrange(_ partial: String, after before: String, mac: [String], sounds: [String], yours: [String], isWord: Bool,
                        hinglish: Hinglish = .shared, english: (String) -> Bool = Spelling.shared.knows) -> [String] {
        guard !partial.isEmpty else { return mac }
        let typed = partial.lowercased(), inHinglish = hinglish.isWritten(in: before)
        var out: [String]
        if isWord, inHinglish || (typed.count > 2 && !english(typed)) {
            // Offer only ways to go on, never a correction.
            out = yours + hinglish.finishing(typed) + mac.filter { $0.lowercased().hasPrefix(typed) && english($0) }
        } else if inHinglish {
            out = yours + hinglish.finishing(typed) + merge(mac, sounds, typed: partial, knows: english)
        } else {
            let usual = merge(mac, sounds, typed: partial, knows: english)
            out = usual.prefix(1) + yours + usual.dropFirst() + (typed.count > 2 ? hinglish.finishing(typed) : [])
        }
        if partial.first!.isUppercase { out = out.map { $0.prefix(1).uppercased() + $0.dropFirst() } }
        var seen: Set<String> = [typed]
        return Array(out.filter { seen.insert($0.lowercased()).inserted }.prefix(3))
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
