import Foundation

/// Hindi written in English letters. A word on the list is never treated as a misspelled English one.
final class Hinglish {
    static let shared = Hinglish(Bundle.main.url(forResource: "hinglish", withExtension: "txt"))

    private let entries: [[String]]         // each word, then its other spellings
    private let all: Set<String>
    /// The words that can't be English, so they show the draft is in Hinglish. "main" and "the" don't.
    private let telling: Set<String>

    init(_ file: URL?, isEnglish: (String) -> Bool = Spelling.shared.knows) {
        let text = file.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        entries = text.split(separator: "\n").filter { !$0.hasPrefix("#") }.map { $0.split(separator: " ").map(String.init) }
        all = Set(entries.joined())
        telling = all.filter { $0.count > 2 && !isEnglish($0) }
    }

    func knows(_ word: String) -> Bool { all.contains(word.lowercased()) }

    /// Whether the last few words are Hinglish.
    func isWritten(in text: String) -> Bool {
        text.lowercased().split { !$0.isLetter }.suffix(6).contains { telling.contains(String($0)) }
    }

    /// Words that begin with what is typed, the most used first.
    func finishing(_ typed: String, limit: Int = 3) -> [String] {
        let t = typed.lowercased()
        guard t.count > 1 else { return [] }
        return Array(entries.lazy.compactMap { e in e.contains(t) ? nil : e.first { $0.hasPrefix(t) } }.prefix(limit))
    }
}
