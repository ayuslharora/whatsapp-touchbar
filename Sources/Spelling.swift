import Foundation

/// Finds words that sound like a badly misspelled one, which macOS often misses ("nolej" for knowledge).
/// Everything happens on this Mac, with the word list inside the app.
final class Spelling {
    static let shared = Spelling(Bundle.main.url(forResource: "words", withExtension: "txt"))

    private struct Entry { let word: String, letters: [UInt8], sound: [UInt8], rarity: Double }
    private let entries: [Entry]
    private let common: Set<String>

    /// The file lists common words first; each "#" line starts a rarer group.
    init(_ file: URL?) {
        guard let file, let text = try? String(contentsOf: file, encoding: .utf8) else { entries = []; common = []; return }
        var group = -1, all: [Entry] = []
        for line in text.split(separator: "\n") {
            if line == "#" { group += 1; continue }
            if line.hasPrefix("#") { continue }
            let letters = Array(line.lowercased().utf8)
            all.append(Entry(word: String(line), letters: letters, sound: Spelling.sound(letters), rarity: Double(group) * 0.35))
        }
        entries = all
        common = Set(all.map { $0.word.lowercased() })
    }

    /// How much the letters count next to the sound.
    private static let look = 0.25

    /// Whether it is one of the words people commonly use.
    func knows(_ word: String) -> Bool { common.contains(word.lowercased()) }

    /// The closest words, best first. Empty if nothing is close.
    func guesses(for typed: String, limit: Int = 3) -> [String] {
        let letters = Array(typed.lowercased().utf8)
        guard (4...18).contains(letters.count), letters.allSatisfy({ $0 >= 97 && $0 <= 122 }) else { return [] }
        let sound = Spelling.sound(letters), most = 0.9 + 0.32 * Double(letters.count)
        var best: [(cost: Double, word: String)] = []
        for e in entries where abs(e.letters.count - letters.count) <= 4 && abs(e.sound.count - sound.count) <= 3 {
            let bar = best.count < limit ? most : best[best.count - 1].cost
            // Sounding exactly alike beats looking alike, which short words need: "fone" is phone, not fine.
            let heard = sound == e.sound || Spelling.isShuffled(letters, e.letters) ? -0.3 : Spelling.distance(sound, e.sound, stopAt: bar - e.rarity)
            guard heard + e.rarity < bar else { continue }
            let cost = heard + e.rarity + Spelling.look * Spelling.distance(letters, e.letters, stopAt: (bar - heard - e.rarity) / Spelling.look)
            guard cost < bar else { continue }
            best.insert((cost, e.word), at: best.firstIndex { $0.cost > cost } ?? best.count)
            if best.count > limit { best.removeLast() }
        }
        return best.map(\.word)
    }

    /// The same letters in another order, with the first and last in place.
    static func isShuffled(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        a.count == b.count && a.count > 4 && a.first == b.first && a.last == b.last && a != b && a.sorted() == b.sorted()
    }

    /// Whether a word is only a slip away from a common one.
    func isNear(_ typed: String) -> Bool {
        guard let best = guesses(for: typed, limit: 1).first else { return false }
        let a = Array(typed.lowercased().utf8), b = Array(best.lowercased().utf8)
        return Spelling.sound(a) == Spelling.sound(b) || Spelling.distance(a, b, stopAt: 9) < 0.18 * Double(a.count)
    }

    /// Roughly how a word is said, one letter per sound: "knowledge" and "nolej" come out alike.
    static func sound(_ w: [UInt8]) -> [UInt8] {
        var b: [UInt8] = [], i = 0
        for (from, to) in starts where w.starts(with: from) { b = to; i = from.count; break }
        scan: while i < w.count {
            for (from, to) in spellings[Int(w[i] & 31)] where w[i...].starts(with: from) { b += to; i += from.count; continue scan }
            b.append(w[i]); i += 1
        }
        var out: [UInt8] = []
        for (i, c) in b.enumerated() {
            let next = i + 1 < b.count ? b[i + 1] : 0, soft = next == e || next == UInt8(ascii: "i") || next == UInt8(ascii: "y")
            var o = c
            switch c {
            case UInt8(ascii: "c"): o = soft ? UInt8(ascii: "s") : k
            case UInt8(ascii: "g") where soft && i > 0: o = UInt8(ascii: "j")
            case UInt8(ascii: "q"): o = k
            case UInt8(ascii: "z"): o = UInt8(ascii: "s")
            case UInt8(ascii: "y"): o = UInt8(ascii: "i")
            case e where next == 0 && out.count > 2: continue       // silent at the end
            default: break
            }
            if o != out.last { out.append(o) }
        }
        return out
    }
    private static let e = UInt8(ascii: "e"), k = UInt8(ascii: "k")
    private static func rules(_ pairs: [(String, String)]) -> [([UInt8], [UInt8])] { pairs.map { (Array($0.utf8), Array($1.utf8)) } }
    private static let starts = rules([("psych", "sik"), ("kn", "n"), ("wr", "r"), ("ps", "s"), ("pn", "n"), ("wh", "w"), ("rh", "r")])
    /// S stands for "sh" and C for "ch". Grouped by first letter, longest first.
    private static let spellings: [[([UInt8], [UInt8])]] = {
        var by = [[([UInt8], [UInt8])]](repeating: [], count: 32)
        for r in rules([("tion", "San"), ("sion", "San"), ("cian", "San"), ("tious", "Sas"), ("cious", "Sas"), ("tial", "Sal"), ("cial", "Sal"),
                        ("nough", "nuf"), ("tough", "tuf"), ("laugh", "laf"), ("ture", "Car"), ("sch", "sk"), ("tch", "C"), ("dge", "j"), ("edu", "eju"),
                        ("dj", "j"), ("ght", "t"), ("wle", "le"), ("ph", "f"), ("sh", "S"), ("ch", "C"), ("ck", "k"), ("x", "ks"),
                        ("ee", "i"), ("ea", "i"), ("ou", "u"), ("oo", "u")]) { by[Int(r.0[0] & 31)].append(r) }
        return by
    }()

    /// Edit distance where vowels are cheap to swap or drop, and swapped neighbours count once.
    static func distance(_ a: [UInt8], _ b: [UInt8], stopAt: Double) -> Double {
        guard stopAt > 0 else { return .infinity }
        let n = b.count
        var before = [Double](repeating: 0, count: n + 1), last = before, row = before
        for j in 0..<n { last[j + 1] = last[j] + gap(b[j]) }
        for i in 0..<a.count {
            row[0] = last[0] + gap(a[i])
            var least = row[0]
            for j in 0..<n {
                var d = min(last[j + 1] + gap(a[i]), row[j] + gap(b[j]), last[j] + swap(a[i], b[j]))
                if i > 0, j > 0, a[i] == b[j - 1], a[i - 1] == b[j] { d = min(d, before[j - 1] + 0.7) }
                row[j + 1] = d
                least = min(least, d)
            }
            if least >= stopAt { return .infinity }
            (before, last, row) = (last, row, before)
        }
        return last[n] + (a.first == b.first ? 0 : 0.4)
    }
    private static func vowel(_ c: UInt8) -> Bool { c == 97 || c == 101 || c == 105 || c == 111 || c == 117 }
    private static func gap(_ c: UInt8) -> Double { vowel(c) ? 0.5 : 1 }
    private static func swap(_ x: UInt8, _ y: UInt8) -> Double { x == y ? 0 : vowel(x) && vowel(y) ? 0.4 : hush(x) && hush(y) ? 0.5 : 1.1 }
    private static func hush(_ c: UInt8) -> Bool { c == UInt8(ascii: "s") || c == UInt8(ascii: "S") || c == UInt8(ascii: "C") }
}
