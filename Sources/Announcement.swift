import Foundation
import FoundationModels

/// Speaks a message with a voice on this Mac: the `speak` command if it is installed, else the Mac's own `say`.
final class Reader {
    private var process: Process?
    var onEnd: (() -> Void)?
    var isReading: Bool { process != nil }

    func start(_ message: String) {
        stop()
        let own = NSHomeDirectory() + "/.local/bin/speak", p = Process(), input = Pipe()
        let hasOwn = FileManager.default.isExecutableFile(atPath: own)
        p.executableURL = URL(fileURLWithPath: hasOwn ? own : "/usr/bin/say")
        p.arguments = hasOwn ? [] : ["-f", "-"]
        p.standardInput = input; p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        p.terminationHandler = { [weak self] ended in
            DispatchQueue.main.async {
                guard let self, self.process === ended else { return }
                self.process = nil; self.onEnd?()
            }
        }
        guard (try? p.run()) != nil else { onEnd?(); return }
        process = p
        let text = Data(Reader.spoken(message).utf8)
        DispatchQueue.global().async { try? input.fileHandleForWriting.write(contentsOf: text); try? input.fileHandleForWriting.close() }
    }

    func stop() {
        guard let p = process else { return }
        process = nil
        p.terminate()
        onEnd?()
    }

    /// Links, emoji and *bold* marks sound awful out loud.
    static func spoken(_ text: String) -> String {
        let plain = text.replacingOccurrences(of: #"(https?://|www\.)\S+"#, with: "link", options: .regularExpression)
            .replacingOccurrences(of: #"[*_~`]+"#, with: "", options: .regularExpression)
        return String(plain.filter { c in !c.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value == 0xFE0F } })
    }
}

/// The main point of an announcement in one line, made on this Mac.
enum Summary {
    static let longest = 80

    static func make(_ text: String) async -> String {
        let clean = Reader.spoken(text).trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.count <= longest { return clean.replacingOccurrences(of: "\n", with: " ") }
        guard #available(macOS 26, *), case .available = SystemLanguageModel.default.availability else { return opening(clean) }
        let word = DynamicGenerationSchema(name: "Short", properties: [
            .init(name: "line", description: "The main point with its day and time, at most 9 words", schema: DynamicGenerationSchema(type: String.self))])
        guard let schema = try? GenerationSchema(root: word, dependencies: []) else { return opening(clean) }
        let session = LanguageModelSession(model: SystemLanguageModel(guardrails: .permissiveContentTransformations), instructions: """
            You shorten group announcements to one line. Say what is happening or what people must do, and when. \
            Use only facts and words from the announcement. Keep words like not, closed and cancelled. No greeting.
            """)
        let r = try? await session.respond(to: "Announcement:\n\(clean.prefix(3000))", schema: schema, options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 60))
        guard let line = try? r?.content.value(String.self, forProperty: "line"), isFaithful(line, to: clean) else { return opening(clean) }
        return line.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Every number, day and month must be in the announcement, and nothing it says no to may turn into a yes.
    static func isFaithful(_ line: String, to text: String) -> Bool {
        func words(_ s: String) -> [String] { s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
        func numbers(_ s: String) -> Set<String> { Set(s.split { !$0.isNumber }.map(String.init)) }
        let calendar = Set("monday tuesday wednesday thursday friday saturday sunday today tomorrow tonight january february march april may june july august september october november december".split(separator: " ").map(String.init))
        let nots: Set<String> = ["not", "no", "cancelled", "canceled", "cancel", "postponed", "don", "never", "without", "nahi", "unavailable", "closed"]
        let said = Set(words(text)), new = words(line)
        guard !new.isEmpty, line.count <= longest, !line.contains("\n"), numbers(line).isSubset(of: numbers(text)) else { return false }
        guard new.allSatisfy({ !calendar.contains($0) || said.contains($0) }) else { return false }
        guard Set(new).isDisjoint(with: nots) else { return true }
        // "will not be available": then "available" needs its "not" in the short version too.
        let all = words(text), filler: Set<String> = ["be", "the", "a", "an", "to", "is", "any", "t", "have"]
        for (i, w) in all.enumerated() where nots.contains(w) {
            if all[(i + 1)...].filter({ !filler.contains($0) }).prefix(2).contains(where: new.contains) { return false }
            if w.hasPrefix("cancel") || w == "postponed" || w == "closed" { return false }
        }
        return true
    }

    /// The announcement's own words: its first sentence with a number, day or month, else its first real line.
    static func opening(_ text: String) -> String {
        let lead = #"^(this is to inform (you |all )?(that )?|please note (that )?|kindly note (that )?)"#
        let lines = text.replacingOccurrences(of: #"([.!?])\s+"#, with: "$1\n", options: .regularExpression).split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: lead, with: "", options: [.regularExpression, .caseInsensitive]) }
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
        let greeting = #"^(dear|hello|hi|hey|good (morning|afternoon|evening)|greetings|attention|important|notice|respected)\b[^.!?]{0,30}[,.!:]*$"#
        let real = lines.filter { !$0.isEmpty && $0.range(of: greeting, options: [.regularExpression, .caseInsensitive]) == nil }
        let line = real.first { $0.range(of: #"\d|day\b|tomorrow|\bkal\b"#, options: [.regularExpression, .caseInsensitive]) != nil } ?? real.first ?? lines.first ?? ""
        guard line.count > longest else { return line }
        return line.prefix(longest - 1).split(separator: " ").dropLast().joined(separator: " ") + "…"
    }
}
