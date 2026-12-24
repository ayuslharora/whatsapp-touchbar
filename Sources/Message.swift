import Foundation

/// One message, from the label WhatsApp gives VoiceOver:
/// "Your message, hello, 9:30 PM, Sent to Asha, Read", with a date before the time on older ones, or "message, hello, 9:30 PM, Received from Asha".
struct Message: Equatable {
    let label: String
    let mine: Bool
    /// The words, or a photo's caption. Nil for plain photos, stickers, calls and so on.
    let text: String?
    var deleted: Bool { label.range(of: "deleted this message", options: .caseInsensitive) != nil }

    /// Something WhatsApp itself says in the chat, such as the encryption notice: it has no time or sender.
    var isNote: Bool { label.range(of: #"\d{1,2}:\d{2}"#, options: .regularExpression) == nil }

    /// From a one-to-one chat. In a group WhatsApp says "Received in" instead. When unsure, it isn't.
    var isPrivate: Bool {
        label.range(of: #"\d{1,2}:\d{2}(?:[\s\u{202F}]?[AaPp]\.?[Mm]\.?)?, Received from [^\n]+"#, options: .regularExpression) != nil
            && label.range(of: #"(?i)^(?:[^\n]{1,200}\.\n){0,3}(?:message|photo) from "#, options: .regularExpression) == nil
            && label.range(of: #"\d{1,2}:\d{2}(?:[\s\u{202F}]?[AaPp]\.?[Mm]\.?)?, Received in "#, options: .regularExpression) == nil
    }

    init(_ label: String) {
        self.label = label
        // Replies and forwards have lines of their own first: "Replying to Asha." or "Forwarded."
        let before = #"^(?:[^\n]{1,200}\.\n){0,3}"#
        mine = label.range(of: before + "Your ", options: [.regularExpression, .caseInsensitive]) != nil
        let end = #"(?s), (?:[^,\n]{1,30}\s)?\d{1,2}:\d{2}(?:[\s\u{202F}]?[AaPp]\.?[Mm]\.?)?, (?:Sent to|Received|Read|Delivered).*$"#
        guard let start = label.range(of: before + #"(?:Your )?(?:message|photo)(?: from [^,\n]+)?, "#, options: [.regularExpression, .caseInsensitive]),
              let tail = label.range(of: end, options: .regularExpression), start.upperBound <= tail.lowerBound else { text = nil; return }
        text = String(label[start.upperBound..<tail.lowerBound])
    }
}
