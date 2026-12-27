import Foundation

/// The three replies that are always there, and the checks on those that Groq writes.
enum Replies {
    /// What the bar shows for every new message, until you tap the AI button.
    static let simple = ["Yes", "No", "I see"]
    /// Never offered, but known, so that your own short replies are counted.
    private static let filler = ["Yes", "No", "I see", "Okay", "Why?", "Nice", "Idk", "What?", "Good", "Got it", "Cool", "Alright", "Noted", "Haha", "Yeah", "Same", "True", "Right",
                                 "Accha", "Thik hai", "Phir?", "Hmm", "Haan", "Theek hai ji", "Sahi hai"]

    /// Coupons, offers, delivery updates and the like. They aren't sent to Groq, which treats them as a friend's news.
    static func isAutomatic(_ text: String) -> Bool {
        func has(_ p: String) -> Bool { text.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil }
        let sure = [#"\b(promo|coupon|voucher|discount) ?code\b|\buse code\b|\b\d+ ?% (off|discount|cashback)|\bflat (rs|₹|\d)"#,
                    #"\bt ?& ?c'?s?\b|terms (and conditions )?apply|\bvalid (till|until|for|on)\b|\b(shop|order|buy|book|claim|redeem|download|recharge) now\b"#,
                    #"offer (ends|valid)|limited[- ](time|period)|unsubscribe|reply stop|to opt out"#,
                    #"\b(otp|code|pin)\b[^.?!]{0,40}\bis:? ?\d{4,8}\b|\b\d{4,8} is (your|the)\b"#,
                    #"\byour (order|parcel|package|shipment|booking|payment|appointment|refund|ticket)\b.*\b(shipped|delivered|placed|confirmed|dispatched|successful|received|processed|scheduled|out for delivery)\b"#,
                    #"\b(credited|debited) (to|from|with|by)\b"#]
        if sure.contains(where: has) { return true }
        // These words also turn up between friends, so they need a second sign and no question.
        return !text.contains("?") && has(#"\b(coupons?|vouchers?|cashback|reward points|gift card)\b"#)
            && has(#"\b(you|your|you've|get|won|earned|unlocked|congratulations|congrats|avail|redeem|claim)\b"#) && has(#"₹|\brs\.?\b|\binr\b|rupee|\d"#)
    }

    /// The ready-made reply that says the same as what you typed, whatever the capitals, emoji or spelling.
    static func matching(_ typed: String) -> String? { typed.count > 30 ? nil : bySound[plain(typed)] }

    private static let bySound: [String: String] = {
        var out: [String: String] = [:]
        // A reply without emoji wins, as that is what was typed.
        for r in readyMade.sorted(by: { ($0.count, $0) < ($1.count, $1) }) where !plain(r).isEmpty && out[plain(r)] == nil { out[plain(r)] = r }
        return out
    }()

    private static let spellings = [
        "ok": "okay", "okk": "okay", "okayy": "okay", "k": "okay", "kk": "okay", "haa": "haan", "ha": "haan", "han": "haan", "hn": "haan", "hanji": "haan",
        "nhi": "nahi", "nahin": "nahi", "nai": "nahi", "ni": "nahi", "theek": "thik", "thk": "thik", "tik": "thik", "h": "hai", "he": "hai", "acha": "accha", "achha": "accha", "achaa": "accha",
        "yess": "yes", "ys": "yes", "yea": "yeah", "yep": "yeah", "yup": "yeah", "noo": "no", "thanku": "thank you", "thankyou": "thank you", "thnx": "thanks", "thx": "thanks",
        "kch": "kuch", "u": "you", "minute": "min", "mai": "mein", "me": "mein", "badiya": "badhiya", "hm": "hmm", "hmmm": "hmm", "gud": "good", "nyt": "night",
    ]
    private static func plain(_ s: String) -> String {
        s.lowercased().replacingOccurrences(of: "[’']", with: "", options: .regularExpression).split { !$0.isLetter && !$0.isNumber }
            .map { spellings[String($0)] ?? String($0) }.joined(separator: " ")
    }

    private static let readyMade = Set(SmartReplies.list + filler + simple)

    /// Whether a reply comes from the lists here, so it holds nothing from the chat.
    static func isReadyMade(_ reply: String) -> Bool { readyMade.contains(reply) }

    /// Throws out replies that shout, make up numbers, repeat the chat or hit the wrong tone.
    static func check(_ lines: [String], chat: [Message], keepYaar: Bool = false) -> [String] {
        let said = chat.compactMap(\.text).joined(separator: " ").lowercased()
        func numbers(_ s: String) -> [String] { s.split { !$0.isNumber }.map(String.init) }
        let known = Set(numbers(said)), shouts = chat.contains { $0.mine && ($0.text.map(isShouting) ?? false) }
        var seen = Set<String>(), out: [String] = []
        for line in tidy(lines.map { $0.replacingOccurrences(of: #"^(Me|Friend|likely|other|question): "#, with: "", options: .regularExpression) }.joined(separator: "\n")) {
            var t = line.lowercased() == "y" ? "yes" : line
            if t.range(of: #"^ya+s{2,}\W*$"#, options: [.regularExpression, .caseInsensitive]) != nil { continue }
            // "bro, why?" three times over reads like a robot.
            if !keepYaar { t = t.replacingOccurrences(of: #"^(bro|bhai|yaar|dude|man)\b[\s,]+|[\s,]+(bro|bhai|yaar|dude)(?=\W*$)"#, with: "", options: [.regularExpression, .caseInsensitive]) }
            if t.range(of: #"^(meh|brb|oops|wha|w/u|huh|idk|yas|y)\W*$"#, options: [.regularExpression, .caseInsensitive]) != nil { continue }
            if isShouting(t), !shouts { t = t.prefix(1) + t.dropFirst().lowercased() }
            let bare = t.lowercased().filter { $0.isLetter || $0.isNumber }
            guard !bare.isEmpty, t.count <= 24, t.split(separator: " ").count <= 5, numbers(t).allSatisfy(known.contains), !chat.contains(where: { $0.text?.lowercased() == t.lowercased() }),
                  seen.insert(bare).inserted else { continue }
            out.append(t)
        }
        return varied(out)
    }

    /// Up to three replies that differ: one per meaning, and one question at most, which goes last.
    static func varied(_ ideas: [String]) -> [String] {
        let alike: [Set<String>] = [["yes", "yep", "yeah", "yea", "ya", "yup", "sure", "yes sure", "sure thing", "of course", "yes i will", "will do"],
                                    ["no", "nah", "nope", "no sorry", "sorry no", "no way"], ["okay", "ok", "k", "kay", "alright", "fine"],
                                    ["omg", "yikes", "wow", "oh no", "oh man", "damn", "ugh", "whoa"], ["lol", "lmao", "haha", "hehe"],
                                    ["i'm sorry", "i'm so sorry", "sorry", "so sorry"]]
        var used = Set<Int>(), kept: [String] = [], question: String?
        for idea in ideas {
            let plain = idea.lowercased().replacingOccurrences(of: "’", with: "'").filter { $0.isLetter || $0.isNumber || $0 == " " || $0 == "'" }.trimmingCharacters(in: .whitespaces)
            if idea.contains("?") || plain.range(of: #"^(why|what|when|where|who|how|which)\b"#, options: .regularExpression) != nil {
                if question == nil { question = idea }
                continue
            }
            if let g = alike.firstIndex(where: { $0.contains(plain) }), !used.insert(g).inserted { continue }
            let words = " \(plain) "
            if kept.contains(where: { let k = " \($0.lowercased().filter { $0.isLetter || $0.isNumber || $0 == " " || $0 == "'" }) "; return words.contains(k) || k.contains(words) }) { continue }
            kept.append(idea)
        }
        return question.map { Array(kept.prefix(2)) + [$0] } ?? Array(kept.prefix(3))
    }

    static func isShouting(_ s: String) -> Bool { s.filter(\.isLetter).count > 2 && s == s.uppercased() && s != s.lowercased() }

    static func tidy(_ answer: String) -> [String] {
        if answer.range(of: #"can(no|')t (assist|help)|unable to|as an ai|language model"#, options: [.regularExpression, .caseInsensitive]) != nil { return [] }
        var out: [String] = []
        for line in answer.split(whereSeparator: \.isNewline) {
            let t = line.replacingOccurrences(of: #"^\s*(?:\d+[.)]|[-•*])\s*"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: CharacterSet(charactersIn: " \"“”*"))
            guard !t.isEmpty, t.count <= 32, !t.contains(":"), !out.contains(t) else { continue }
            out.append(t)
            if out.count == 3 { break }
        }
        return out
    }
}
