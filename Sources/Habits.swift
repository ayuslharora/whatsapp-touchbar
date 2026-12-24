import AppKit

/// The words and ready-made replies you use most. Kept in one file on this Mac: single words in alphabetical
/// order with how often you used them, never a message, a chat or a time.
final class Habits {
    static let shared = Habits(FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
        .appendingPathComponent("WhatsAppTouchBar/habits.json"))

    struct Word: Codable { var shown: String, count: Int }
    private struct Saved: Codable { var words: [String: Word] = [:], replies: [String: Int] = [:], choices: [String: Int]? }
    private var saved = Saved()
    private var justTapped: String?
    private let file: URL?
    private static let most = 2000

    /// Without a file it remembers only until it quits.
    init(_ file: URL?) {
        self.file = file
        if let file, let data = try? Data(contentsOf: file), let s = try? JSONDecoder().decode(Saved.self, from: data) { saved = s }
    }

    // MARK: words. Main thread only.

    /// The words in a message worth remembering, each once. Slow for unknown words, so not for the main thread.
    static func words(in message: String) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for piece in message.split(whereSeparator: \.isWhitespace) {
            let w = piece.trimmingCharacters(in: .punctuationCharacters)
            guard (3...18).contains(w.count), w.allSatisfy(\.isLetter), !Replies.isShouting(w), seen.insert(w.lowercased()).inserted, Fixer.lost[w.lowercased()] == nil else { continue }
            if isPlain(w) { out.append(w.lowercased()) } else if !isMistake(w) { out.append(w) }
        }
        return out
    }

    private static func isPlain(_ w: String) -> Bool { Spelling.shared.knows(w) || Hinglish.shared.knows(w) }

    /// Probably a slip rather than a name or slang, so it must not come back as a suggestion.
    static func isMistake(_ w: String) -> Bool {
        let c = NSSpellChecker.shared, whole = NSRange(location: 0, length: (w as NSString).length)
        guard c.checkSpelling(of: w, startingAt: 0).length > 0 else { return false }
        return c.correction(forWordRange: whole, in: w, language: c.language(), inSpellDocumentWithTag: 0) != nil || Spelling.shared.isNear(w)
    }

    func used(_ words: [String]) {
        guard !words.isEmpty else { return }
        for w in words {
            var known = saved.words[w.lowercased()] ?? Word(shown: w, count: 0)
            known.count += 1
            if w == w.lowercased() { known.shown = w }          // the capital was only from starting a sentence
            saved.words[w.lowercased()] = known
        }
        // When it gets long, every count halves, and words used once drop out.
        if saved.words.count > Habits.most { saved.words = saved.words.compactMapValues { $0.count > 1 ? Word(shown: $0.shown, count: $0.count / 2) : nil } }
        save()
    }

    /// Your own words that begin with what is typed. A word counts from the third use.
    func finishing(_ typed: String, limit: Int = 2) -> [String] {
        let t = typed.lowercased()
        guard !t.isEmpty else { return [] }
        return saved.words.filter { $0.value.count > 2 && Fixer.lost[$0.key] == nil && $0.key.count > t.count && $0.key.hasPrefix(t) }
            .sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }.prefix(limit).map(\.value.shown)
    }

    func knows(_ word: String) -> Bool { (saved.words[word.lowercased()]?.count ?? 0) > 2 }

    // MARK: replies

    /// Only ready-made replies are counted. One written for a chat may hold something from it.
    func tapped(_ reply: String) {
        guard Replies.isReadyMade(reply) else { return }
        saved.replies[reply, default: 0] += 1
        // Halved now and then, so that a new favourite can overtake an old one.
        if saved.replies[reply, default: 0] > 60 { saved.replies = saved.replies.compactMapValues { $0 > 1 ? $0 / 2 : nil } }
        justTapped = reply
        save()
    }

    /// A message you sent. When it says the same as a ready-made reply, that reply is counted; anything else is
    /// forgotten here. A reply you tapped was already counted.
    func sent(_ message: String) {
        defer { justTapped = nil }
        guard let reply = Replies.matching(message), justTapped.flatMap(Replies.matching) != reply else { return }
        tapped(reply)
    }

    // MARK: the list against Groq. Only counts, never a message or a reply.

    enum Choice: String { case listShown, listTaken, groqShown, groqTaken, own }
    func count(_ c: Choice, _ n: Int = 1) {
        guard n > 0 else { return }
        saved.choices = (saved.choices ?? [:]).merging([c.rawValue: n], uniquingKeysWith: +)
        save()
    }
    func counted(_ c: Choice) -> Int { saved.choices?[c.rawValue] ?? 0 }

    /// The same replies, your favourites first. One must lead by 3 taps to move, so the buttons don't jump about.
    func order(_ replies: [String]) -> [String] {
        var out = replies
        for i in out.indices.dropFirst() {
            var j = i
            while j > 0, saved.replies[out[j], default: 0] >= saved.replies[out[j - 1], default: 0] + 3 { out.swapAt(j, j - 1); j -= 1 }
        }
        return out
    }

    private func save() {
        guard let file else { return }
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys, .prettyPrinted]
        guard let data = try? e.encode(saved) else { return }
        let f = FileManager.default
        try? f.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? data.write(to: file, options: .atomic)
        try? f.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}

/// Notices that a draft was sent: the box empties and the same words show up as your newest message.
struct SentWatcher {
    private var draft = "", before: String?, waiting: (text: String, until: Date)?

    /// The message, once, when it has gone out.
    mutating func see(draft now: String, newest: Message?, at time: Date = Date()) -> String? {
        let mine = newest.flatMap { $0.mine ? $0 : nil }
        if !now.isEmpty { draft = now; before = mine?.label; waiting = nil; return nil }
        if !draft.isEmpty { waiting = (draft, time.addingTimeInterval(4)); draft = "" }
        guard let w = waiting else { return nil }
        guard time < w.until else { waiting = nil; return nil }
        // The last letter or two may have been typed after the last look.
        guard let mine, mine.label != before, let text = mine.text, text.hasPrefix(w.text.trimmingCharacters(in: .whitespacesAndNewlines).dropLast(2)) else { return nil }
        waiting = nil
        return text
    }
}
