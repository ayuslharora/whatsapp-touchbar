import Foundation
import FoundationModels

/// Reply ideas for the newest message you received. Ready-made ones first, else Apple's model on this Mac.
enum Replies {
    /// When there is nothing better to offer.
    static let usual = ["Yes", "No", "I see"]

    private static let ready: [(String, [String])] = [
        (#"^\W*(?!ha+n?\b|yes\b|\w+ (ya )?na\b)(\w+ ){0,3}\w{3,} ya (phir |fir )?(?!na\b|nahi\b|bro\b|bhai\b)\w{3,}( \w+){0,2}\W*$"#, ["Kuch bhi chalega", "Tu bata", "Dono"]),
        (#"^\s*\?+\s*$"#, ["What happened?", "Sorry, was busy", "Tell me"]),
        (#"^\W*(reached|home|got home)( (yet|home|safely))?\W*\?"#, ["Yes", "Almost there", "Not yet"]),
        (#"\bwhere (have|had|did) (you|u) reach|\b(when|what time) (will|are|r|do) (you|u) (reach|com|leav|get)"#, ["Almost there", "Soon", "Will tell you", "On my way", "In a bit"]),
        // One-word messages say too little for the model to sort.
        (#"^\W*(h+m+|oh+|umm*)\W*$"#, ["Hmm", "What happened?", "Okay", "Yeah"]),
        (#"^\W*(yes+|ya+|yea|haa+|no+|nope|nah|not yet|not really|maybe|idk|(i )?don'?t know|no idea|not sure)\W*$"#, ["Okay", "Alright", "I see", "No problem", "Got it"]),
        (#"\b(happy|hapy|hbd)\b.*\b(b'?day|bday|birthday)\b|\bhbd\b|janam ?din|जन्मदिन"#, ["Thank you! 😊", "Thanks ❤️", "Means a lot!", "Thanks a lot!", "Aww thank you", "Thank you so much"]),
        (#"happy (new year|diwali|holi|eid|christmas|navratri|raksha)|merry christmas|eid mubarak|शुभ"#, ["Same to you! 🎉", "Thank you! 😊", "You too ❤️", "Wish you the same", "Same to you", "Thanks!"]),
        (#"\bcongrat|\bcongo\b|badhai|mubarak|बधाई"#, ["Thank you! 😊", "Thanks 🙌", "Means a lot!", "Thanks a lot!", "Thank you so much"]),
        (#"\bgood ?morning\b|\bgm\b|suprabhat"#, ["Good morning! ☀️", "Morning! 😊", "Hey!", "Good morning", "Gm", "Morning"]),
        (#"\bgood ?night\b|\bgn\b|shubh ratri"#, ["Good night! 🌙", "Sleep well 😊", "Night!", "Good night", "Gn", "Sweet dreams"]),
        (#"\b(thank you|thanks|thanku|thnx|thx|tysm|ty|shukriya|dhanyavaad)\b|धन्यवाद"#, ["Welcome 😊", "Anytime 🙌", "No problem", "Welcome", "Anytime", "No worries"]),
        (#"^(?!.*\?).*\b(you|u) (look(ed)?|are|r|were) (so |very |really |too )?(good|great|nice|amazing|beautiful|handsome|pretty|cute|awesome|the best)\b|^\W*(nice|great|cool|lovely|good) (pic|photo|dp|one|work|job)\b"#, ["Thank you!", "Thanks 😊", "Haha thanks"]),
        (#"^\W*(ok(ay)? )?(bye+|cya|see (you|ya|u)|talk later|ttyl)\b(?!.*\?)"#, ["Bye!", "See you", "Okay", "Take care", "Talk later", "Good night"]),
        (#"^\W*(i'?m |i am )?(on my way|omw|reaching|coming)\b(?!.*\?)"#, ["Okay", "Cool", "How long?", "Waiting", "Come soon", "Great"]),
        (#"\b(call|text|message|msg|ping|tell) (you|u) (later|soon|tomorrow|tmrw)\b(?!.*\?)"#, ["Okay", "Sure", "No problem", "Cool", "Take your time", "Alright"]),
        (#"^\W*(hi+|hey+|hello+|hlo|yo|sup|what'?s up)\b\W*(bro|man|dude|there)?\W*$"#, ["Hey!", "Hi", "What's up?", "Hello", "Yo", "Hey, how are you?"]),
        (#"^\W*(ok+|okay|k|kk|cool|fine|done|sure|alright|got it)\W*$"#, ["Okay", "Cool", "👍", "Great", "Done"]),
        (#"^\W*(haha\w*|hehe\w*|lol|lmao|😂|🤣)+\W*$"#, ["Haha", "😂", "Hahaha", "Lol"]),
        (#"\b(did|have|had) (you|u) (eat|eaten)\b|^\W*((did|have) (you|u) )?(had|have|eaten) (your |ur )?(lunch|dinner|breakfast|food)\b\W*(yet)?\W*$"#, ["Yes", "Not yet", "You?", "Just did", "Eating now"]),
        (#"\b(are |r )?(you|u) (free|awake|up|there)\b[^.!]{0,25}\?|^\W*(free|awake)\W*\?"#, ["Yes", "A bit busy", "What's up?", "Yeah", "Not now", "In a bit"]),
        (#"\b(can|could|shall|should) (i|we) (call|talk)\b|^\W*(please |pls )?call me( (now|back|asap|once|please|pls))?\W*$"#, ["Sure", "In a bit", "Everything okay?", "Okay", "Calling", "Can't right now"]),
        (#"^(?!.*\?).*\b(cancel+ed|postponed|called off)\b"#, ["Oh okay", "Why?", "What now?", "Nice", "Okay", "Oh no"]),
        (#"\b(running|be|getting) (a (bit|little) )?late\b(?!.*\?)|\bstuck in (the )?traffic\b"#, ["No worries", "Okay", "How long?", "No problem", "Take your time"]),
        (#"^\W*((ok|okay|hey|bro) )?(wait|hold on|one (sec|min)|1 (sec|min)|give me (a|one|1|2|5) \w+|gimme a \w+|brb)\b(?!.*\?)"#, ["Okay", "No rush", "Take your time", "Sure", "Waiting"]),
        (#"^\W*(i'?m |i am |i |just )*(home|reached( home| safely)?|got home)\W*$"#, ["Great", "Okay", "Rest well", "Good", "👍"]),
        (#"\bif (you|u) need (any|some|help|me)"#, ["Thank you!", "Sure", "Will do", "Thanks a lot!"]),
        (#"\blet me know\b|\bkeep me (posted|updated)\b"#, ["Sure", "Okay", "Will do", "Yes", "👍"]),
        (#"^\W*(i'?ve |i have |i |have |just )*(sent|shared|mailed|emailed|forwarded) (you |u )?(it|the|that|this|them|a|my|on|to|over)\b(?!.*\?)|\bcheck your (mail|email|inbox)\b"#, ["Got it", "Will check", "Thanks!", "Okay", "Checking"]),
        (#"^\W*(never ?mind|nvm|forget it|leave it)\b"#, ["Okay", "You sure?", "Tell me", "Alright"]),
        (#"^\W*(oh |wait )?(really|seriously|for real|fr|sure)\W*\?"#, ["Yes", "Haha yes", "For real", "Yeah", "Not really"]),
        (#"^\W*(hey |bro )?(what happened|what'?s wrong|(are )?(you|u) (ok|okay|alright)|(is )?everything (ok|okay|alright|fine))\W*\??\W*$"#, ["All good", "Nothing much", "Will tell you", "Yes", "Just tired"]),
        (#"^\W*(guess what|you know what|bro listen|listen)\b\W*$"#, ["Tell me", "What?"]),
        (#"^\W*why\W*$"#, ["Nothing", "Just like that", "Will tell you", "No reason"]),
        (#"^\W*(exactly|true|right|same|agreed|i know|ikr|facts|yeah|yep|yup)\W*$"#, ["Yeah", "👍", "Haha", "Right", "Okay"]),
        (#"^\W*((so|ok|okay|bro|no) )?(you|u) (can |should )?(decide|choose|pick|tell|say)\b(?! (me|him|her|them)\b)|\b(up to|upto) (you|u)\b|\byour (choice|call|wish)\b"#, ["Okay", "Anything works", "You pick", "Let me think", "Sure"]),
        (#"\bhow (are|r) (you|u)\b|\bhow'?s it going\b"#, ["I'm good", "Not bad", "You?", "All good", "Doing well", "Fine"]),
        (#"\bwyd\b|\bwhat (are|r) (you|u) (doing|up to)\b"#, ["Nothing much", "Bit busy", "You?", "Nothing", "Working", "Just chilling"]),
        (#"\bwhere (are|r) (you|u)\b"#, ["On my way", "Almost there", "At home", "Outside", "In class", "At work"]),
        (#"^\W*(i'?m |i am )?(so |really |very )?sorry\b|\bmy bad\b"#, ["It's okay", "No worries", "It's fine", "No problem", "Don't worry"]),
        (#"\b(love|miss) (you|u)\b"#, ["Love you too ❤️", "Miss you too", "❤️"]),
        (#"\b(all the best|best of luck|good luck|get well|take care)\b"#, ["Thank you!", "Thanks 😊"]),
        (#"\byou('?re| are)? (so |such a |a |very )*(kid|child|baby|drama queen|lazy|idiot|dumb|stupid|mad|crazy|useless|annoying|slow|late)\b|never compliment"#, ["Haha", "Okay okay", "So mean", "Lol", "Whatever", "Very funny"]),
        (#"^\W*(so |and |hey |bro )?how (was|were|did|is|'?s)\b"#, ["Good", "Not bad", "Not great", "Great", "Okay okay", "It was fun"]),
        (#"\b(i'?m|i am|me|feeling|getting) (so |very |really )?(hungry|tired|sleepy|bored|cold|starving)\b"#, ["Same", "Haha", "Me too", "Oh no", "Same here"]),
    ]
    private static let hindi: Set<String> = Set("""
        hai hain nahi nhi kya kal aaj bhai yaar mein kar karo karna raha rahe rahi aur toh bhi tum mujhe tujhe kab kyu kyun acha accha haan abhi chal \
        bata batao aana jana gaya gya gayi mera meri mere tera teri tu kitne kitna kaha kahan kidhar paise ghar bhej dega degi hu hoon ka ki ke ye wo woh \
        koi kuch arre milte milna chalega chalna chale theek thik baje bahut bohot jaldi liya diya wala matlab sahi pakka khana khaya khaye ruk ruko gussa naraz naraaz soya chalo nahin padhai \
        jhut jhuth jhoot jhooth jhutha jhootha jhoota maine humne usne gaye gyi mila mili jeet diye lagi
        """.split { !$0.isLetter }.map(String.init))

    /// Ready-made Hinglish, as Apple's model can't write it. Worded to suit anyone, whoever is asking.
    private static let hinglish: [(String, [String])] = [
        (#"birthday.*bh(oo|u)l|bh(oo|u)l.*birthday"#, ["Sorry yaar", "Yaad hai", "Party kab?", "Yaad tha"]),
        (#"kharab|\bbura\b|\bfail\b|tension|pareshan"#, ["Koi na yaar", "Ho jaata hai", "Kya hua?", "Sab thik hoga", "Tension mat le", "Arre yaar"]),
        (#"\bkhaya\b|\bkhana (kha li|ho g)"#, ["Haan", "Abhi nahi", "Tune khaya?", "Bas abhi", "Nahi"]),
        (#"^\W*(\w+ )?so (gaya|gya|gayi|gye|rah\w+)\b.*\?|\bjaag r"#, ["Nahi", "Bas abhi", "Bol", "Haan", "Kya hua?"]),
        (#"\bgussa\b|\bnar+a+[jz]\b"#, ["Nahi yaar", "Sorry", "Kya hua?", "Arre nahi", "Thoda sa"]),
        (#"^\W*(\w+ )?kya hua\b(\W+\w+)?\W*$|sab (thik|theek)( hai)?\W*\?"#, ["Kuch nahi", "Sab thik", "Baad mein", "Haan", "Bas aise hi"]),
        (#"kya ch(a)?l r|kya haal|\baur (bata|suna|bhai|kya)"#, ["Kuch nahi", "Bas aise hi", "Tu bata", "Sab badhiya", "Mast"]),
        (#"\b(late|der) (ho|lag)"#, ["Koi na", "Thik hai", "Kitni der?", "Aaram se", "Jaldi aa"]),
        (#"^\W*(\w+ )?(ruk|ruko|rukja|ek min(ute)?|1 min|do min|2 min|wait)\b(?!.*\?)"#, ["Thik hai", "Aaram se", "Koi na", "Haan", "Okay"]),
        (#"\b(bata|bol) ?(de|dena|diyo|dio)\b|\bbatana\b"#, ["Haan", "Thik hai", "Ek min", "Pakka", "Okay"]),
        (#"\bpata (hai|h)\b.*\?|^\W*pata (hai|h)\b"#, ["Haan", "Nahi", "Kya?", "Bata", "Sach mein?"]),
        (#"\b(sach+i?|pakka|sachme)\b.*\?"#, ["Haan", "Pakka", "Nahi", "Haan yaar", "Shayad"]),
        (#"\bpadh(a|ai|li|liya|na|raha|rahi)\b|\bsyllabus\b"#, ["Haan", "Thoda sa", "Abhi nahi", "Nahi yaar", "Kal se"]),
        (#"\bthak|neend|\bthaka"#, ["So ja", "Same yaar", "Kya hua?", "Rest kar", "Aaram kar"]),
        (#"\bbore?\b|\bboring\b"#, ["Same", "Call kar", "Kya kare?", "Same yaar", "Kuch dekh le"]),
        (#"\bpais[ae]\b|udha+r"#, ["Jaldi", "Thoda ruk", "Kitne the?", "Kal pakka", "Thik hai", "Haan"]),
        (#"nah?i? (aa|ho|kar|ja|chal)\w* ?(pa\w*|sak\w*)?|nah?i aa"#, ["Thik hai", "Koi na", "Kya hua?", "Koi baat nahi", "Accha", "Arre yaar"]),
        (#"kitne baje|\bkab\b"#, ["Ek min", "Abhi pata nahi", "Tu bata", "Thodi der mein", "Kal", "Jaldi"]),
        (#"\b(kaha+n?|kidhar) (\w+ )?(mil|chal|ja+n|jay|jaye|khel|bait|kha)\w*"#, ["Tu bata", "Kahi bhi", "Dekhte hai", "Pata nahi"]),
        (#"\bkya (plan|scene|program)\b|\bplan kya\b"#, ["Kuch nahi", "Tu bata", "Dekhte hai", "Kuch khaas nahi"]),
        (#"\bkaha+n?\b|kidhar"#, ["Ghar pe", "Raaste mein", "Tu kaha hai?", "Bahar", "Class mein", "Bas aa gaye"]),
        (#"pah?unch"#, ["Haan", "Abhi nahi", "Thodi der mein", "Bas pahunch gaye", "Nahi"]),
        (#"\bchalte\b|^\W*(\w+ )?chal\b.*\bhai\b|aa rah|aa?yeg|aaeg|chaleg|\bchaln?[ae]\b|\bmilte\b|\bmilna\b|\bmileg"#, ["Haan", "Nahi", "Kab?", "Pakka", "Dekhte hai", "Chalo"]),
        (#"(ho|kar|kha|mil|le) ?(gaya|gya|gayi|liya|li)\b"#, ["Haan", "Abhi nahi", "Thoda baaki", "Ho gaya", "Nahi", "Bas ho gaya"]),
        (#"\bbhej|\bde de\b|\bkar (de|dena|lena|le)\b|\ble aa|\bpick\b"#, ["Haan", "Ek min", "Abhi nahi", "Thik hai", "Thodi der mein", "Ruk"]),
        (#"kya k(a)?r"#, ["Kuch nahi", "Thoda busy", "Tu bata", "Bas aise hi", "Ghar pe", "Padhai"]),
        (#"\bkais[aei]\b"#, ["Badhiya", "Thik hu", "Tu bata", "Mast", "Sab badhiya", "Bas chal raha hai"]),
        (#"\bcall\b|\bphone (kar|kr|karu)"#, ["Haan kar", "Thodi der mein", "Kya hua?", "Ruk", "Abhi busy", "Haan"]),
        (#"\bkyu+n?\b"#, ["Aise hi", "Kuch nahi", "Baad mein", "Pata nahi", "Bas aise hi", "Kya hua?"]),
    ]

    /// Hinglish statements known by their words.
    private static let said: [(String, [String])] = [
        // Called a liar, or names, mostly in fun. Not when it's about someone else.
        (#"^(?!.*\b(wo|woh|usne|uska|uski|vo|maine|mai|main|mujhe|mujhse)\b).*\bjh?(u|oo)th?(h|a|i|e|aa|ha|hi|he)?\b"#, ["Arre sach mein", "Kasam se", "Nahi yaar", "Kya jhooth?", "Haha pakda gaya"]),
        (#"^(?=.*\b(tu|tum|abe|oye)\b|\W*pagal hai)(?!.*(\?|\b(wo|woh|usne|vo|mai|main|mera|meri|sir|teacher)\b)).*\b(pagal|bewakoof|bewkoof|nalayak|gadha|gadhe|ullu|idiot|stupid|kamina|kamine|drame ?baaz|nautanki|besharam|kanjoos|aalsi)\b"#, ["Haha", "Tu bhi", "Accha ji", "Tujhse kam", "Arre"]),
        // Leaves the choice to you, which "Ek min" doesn't answer.
        (#"^(?!\W*(\w+ )?(mai|main|mein|maine|hum|wo|woh|usne)\b)(?!.*\b(bata|bol) ?de\b).*(\b(decide|choose|select|final|finali[sz]e|pick) ?(kar|kr|karo|karle|karlo|karna|kariyo|bata)|\b(tu|tum|aap) (hi |khud )?(bata|decide|choose|pick|dekh le)\b|\b(jo|jaha+n?|jab|jaisa) (tu|tum|tera|tujhe|aap)\b|\b(teri|tumhari) (marzi|choice)\b)"#,
         ["Thik hai", "Tu hi bata", "Kuch bhi chalega", "Soch ke batata hu", "Okay", "Dekhte hai"]),
        (#"^(?!.*\?).*\b(mera|meri|mere) (birthday|bday|b'?day|janam ?din)\b"#, ["Happy birthday!", "Party kab?", "Party chahiye", "Wah"]),
        (#"^(?!.*(\?|\bkya\b)).*\bresults? (aa|a+ya)"#, ["Kaisa raha?", "Kitne aaye?", "Party kab?", "Bata bata"]),
        (#"^(?!.*(\?|\bkya\b)).*\b(kho|toot|tut|chori|gum) ?(ho )?(gay?a|gya|gayi|gyi|gaye)\b"#, bad),
        (#"^(?!.*(\?|\bkya\b)).*\b(bhej|de) ?(diya|diye|di|dia|dii)\b"#, ["Thanks yaar", "Thik hai", "Mil gaya", "Dekhta hu", "Okay"]),
    ]
    private static let good = ["Congrats yaar!", "Mast!", "Party kab?", "Kya baat hai", "Badhiya", "Wah"]
    private static let bad = ["Arre yaar", "Koi na", "Kya hua?", "Ho jaata hai", "Sab thik hoga"]

    static func asksInHindi(_ text: String) -> Bool { has(text, #"\?|\b(kya|kab|kaha+n?|kidhar|kyu+n?|kaun|kitn[aei]|kais[aei])\b"#) }

    /// Tells you something. "Mil gayi" alone may be a question, but not with "mujhe" or "!", or in a longer message.
    static func isTelling(_ text: String) -> Bool {
        if asksInHindi(text) || has(text, #"\b(tu|tum|tune|tumne|aap|aapne|tera|teri)\b|\b(bhej|de|kar|bata|bol|le|la|ruk|sun) ?(de|dena|do|diyo|dio|na|lena|aa)\b|\b(milte|chalte|milna|chalo|chale|chalein)\b|^\W*(\w+ )?chal\b"#) { return false }
        // These have replies of their own that suit a statement.
        if has(text, #"kharab|\bbura\b|tension|pareshan|gussa|nar+a+[jz]|\b(late|der) (ho|lag)|\bthak|neend|\bbor(e|ing)\b|nah?i? aa"#) { return false }
        return text.contains("!") || has(text, #"\b(mujhe|maine|mera|meri|mere|mai|main|mein|hum|humne|hame|hamara|usne|uska|uski|wo|woh|unhone|finally)\b"#) || text.split(whereSeparator: \.isWhitespace).count > 3
    }

    /// Something went wrong, in words the Mac's model often misses.
    static func isTrouble(_ text: String) -> Bool {
        has(text, #"\b(attendance|paise|paisa|balance|time)\b.*\b(short|kam)\b|\b(kho|toot|tut|chhut|chhoot|chut|phas|fas|phat|ruk|atak) ga[yi]\w*|\bbh(u|oo)l ga[yi]\w*|\b(fail|reject|chori)\b|\bback lag|\b(kuch|kuchh) (nahi|nhi|nahin) (padha|aata|hua)\b|\b(problem|dikkat)\b"#)
            && !has(text, #"\b(koi|no) (problem|dikkat)\b|\b(problem|dikkat) (nahi|nhi|nahin|solve)\b"#)
    }

    /// The replies to a Hinglish message of a kind.
    static func inHinglish(_ kind: String?, _ text: String) -> [String] {
        let rule = hinglish.first { has(text, $0.0) }?.1
        if isTrouble(text), kind != "good news", kind != "angry or upset with me", kind != "teasing or joking" { return bad }
        switch kind {
        case "good news": return good
        case "sad or bad news": return bad
        case "angry or upset with me": return ["Sorry yaar", "Arre nahi", "Kya hua?", "Galti ho gayi"]
        case "teasing or joking": return ["Haha", "Accha ji", "Chal chal", "Lol"]
        case "compliment": return has(text, #"\b(tu|tum|tera|teri|tune|aap|you)\b"#) ? ["Thank you yaar", "Haha thanks", "Tu bhi", "Arre"] : told
        case "yes or no question", "question about a time, place or fact", "choice between options", "asks for a favour": return isTelling(text) && has(text, #"!|\b(mujhe|maine|mera|meri|mai|main|usne|wo|woh|nahi|nhi|nahin)\b"#) ? told : rule.map { unlessUnsure($0, text) } ?? answers(text)
        case "invitation or plan": return ["Haan", "Nahi yaar", "Kab?", "Pakka", "Chalo", "Dekhte hai"]
        default: return told
        }
    }

    /// Yes and no only for something that is really asked. The Mac's model often takes a remark for a question.
    static func answers(_ text: String) -> [String] {
        guard asksInHindi(text) else { return told }
        return has(text, #"\b(kab|kaha+n?|kidhar|kyu+n?|kaun|kitn[aei]|kais[aei])\b|\bkya\b(?=.*\b(kar|bol|hua|chahiye|matlab|khaya|laya|lena|dena)\w*)"#) ? facts : asked
    }

    /// "Khatam ho gaya" may be a question or news. Unless it clearly asks you something, one "Haan" is enough.
    static func unlessUnsure(_ replies: [String], _ text: String) -> [String] {
        let yesNo: Set<String> = ["Haan", "Nahi", "Abhi nahi", "Ek min", "Nahi yaar", "Pakka", "Thoda sa", "Ho gaya"]
        guard replies.prefix(3).filter(yesNo.contains).count > 1, !asksInHindi(text),
              !has(text, #"\b(tu|tum|tune|tumne|aap|aapne|tera|teri|tujhe)\b|\b(bhej|de|kar|bata|bol|le|la|ruk|sun|uth|pick) ?(de|dena|do|diyo|dio|na|lena|le|lo|aa|kar)\b|\bbhej\b|\b(milte|chalte|milna|chalo|chale|chalein|khaya)\b|^\W*(\w+ )?chal\b"#) else { return replies }
        return unsureHindi
    }

    private static let unsureHindi = ["Accha", "Haan", "Phir?", "Thik hai", "Hmm"]
    private static let asked = ["Haan", "Nahi", "Pata nahi", "Shayad", "Kyu?"]
    private static let facts = ["Pata nahi", "Dekh ke batata hu", "Tu bata", "Yaad nahi", "Kyu?"]
    /// Nothing cheerful here: these are for when the kind of news isn't clear.
    private static let told = ["Accha", "Thik hai", "Phir?", "Okay", "Hmm", "Haan", "Theek hai ji", "Sahi hai"]
    private static let sadHindi = ["Sorry yaar", "Main hu na", "Kya hua?", "Sab thik hoga", "Call karu?"]
    private static let sadEnglish = ["I'm so sorry", "I'm here", "Want to talk?", "Can I call?", "Stay strong"]

    static func instant(for text: String?) -> [String]? {
        guard let text else { return unsure }          // a photo, sticker or voice message: the app can't see what is in it
        func first(_ table: [(String, [String])]) -> [String]? {
            table.first { text.range(of: $0.0, options: [.regularExpression, .caseInsensitive]) != nil }?.1
        }
        if isAutomatic(text) { return ["Thank you!", "Thanks 😊", "Great!"] }
        // Someone after a code or PIN never gets a helpful suggestion.
        if first([(#"\b(otp|cvv|upi pin|atm pin|verification code)\b|account (is|has been) (blocked|suspended)"#, [""])]) != nil {
            return ["I won't share that", "Who is this?", "No"]
        }
        if isHindi(text) {
            if isSad(text) { return sadHindi }
            if let r = first(ready) ?? first(said) { return r }
            // The rest of the rules answer questions and requests. News goes to the model, which reads Hinglish well.
            return isTelling(text) ? nil : first(hinglish).map { unlessUnsure($0, text) } ?? (asksInHindi(text) ? answers(text) : nil)
        }
        if isSad(text) { return sadEnglish }
        if let r = first(ready) { return r }
        return text.contains("://") ? ["Will check 👍", "Thanks!", "Nice one"] : nil
    }

    /// Coupons, offers, delivery updates and the like. A plain thank-you suits them; the AI treats them as a friend's news.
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

    /// The three to show: the first three of the list, until your favourites overtake them. No two with the
    /// same meaning, and a question last.
    static func pick(_ list: [String], favourites: Habits) -> [String] {
        let first = Array(list.prefix(3)), ranked = favourites.order(list)
        if Array(ranked.prefix(3)) == first { return first }
        let some = varied(ranked)
        return some.count < first.count ? Array(ranked.prefix(3)) : some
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

    private static let readyMade: Set<String> = {
        var all = Set(SmartReplies.list + usual + unsure + aboutYou + plain + remark.replies + asked + facts + told + sadHindi + sadEnglish + ["Sure", "Thank you"])
        for k in kinds { all.formUnion(inHinglish(k.name, "tu")) }
        for r in ready + hinglish + said { all.formUnion(r.1) }
        for k in kinds { all.formUnion(k.replies) }
        for r in shapes { all.formUnion(r.1) }
        return all
    }()

    /// Whether a reply comes from the lists here, so it holds nothing from the chat.
    static func isReadyMade(_ reply: String) -> Bool { readyMade.contains(reply) }

    static func isHindi(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x0900...0x097F).contains($0.value) }
            || text.lowercased().split { !$0.isLetter }.contains { hindi.contains(String($0)) }
    }

    /// Grief and hurt, spotted by their words so that the answer never depends on the model.
    static func isSad(_ text: String) -> Bool {
        text.range(of: #"passed away|\bdied\b|\bdeath\b|funeral|hospital|accident|\bfailed\b|useless|depress|\bcrying\b|heartbr|broke up|breakup|lost my (mom|mum|dad|father|mother|job|dog|cat|grand\w+)|got fired|feel(ing)? (so |very |really )?(sad|low|bad|alone|lonely|down)|guzar ga|expire ho"#,
                   options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func isFormal(_ text: String) -> Bool {
        text.first(where: \.isLetter)?.isUppercase == true && text.range(
            of: #"\b(sir|ma'?am|madam|kindly|regards|dear|please (find|correct|send|share|submit|confirm|review|note|resend)|at your earliest|internship|interview|invoice|deadline|report|schedule[d]?|discuss)\b"#,
            options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// The chat as the model sees it: who said what, oldest first, with long messages cut short.
    static func script(_ chat: [Message]) -> String {
        chat.filter { !$0.deleted }.map { ($0.mine ? "Me: " : "Friend: ") + String(($0.text ?? "(photo or sticker)").prefix(200)).replacingOccurrences(of: "\n", with: " ") }
            .joined(separator: "\n")
    }

    /// Fits nearly any statement, so a message that is hard to place does no harm. The later ones come up once you use them.
    static let plain = ["Okay", "I see", "Why?", "Nice", "No", "Yes", "Idk", "What?", "Good", "Got it", "Cool", "Alright", "Noted", "Haha", "Yeah", "Same", "True", "Right"]

    /// Plain replies that fit the shape of a statement, so that they aren't the same three every time.
    private static let shapes: [(String, [String])] = [
        (#"\b(not|no|never|nothing|nobody|none|can'?t|cant|don'?t|dont|didn'?t|didnt|won'?t|wont|isn'?t|isnt|wasn'?t|haven'?t|havent|hasn'?t|doesn'?t|doesnt|without)\b"#, ["Okay", "Oh", "Why?", "Same", "No problem", "Idk"]),
        (#"^\W*((so|and|but|then|ok|okay|now) )?(you|u|your|ur)\b"#, ["Okay", "No", "What?", "Yes", "Haha", "Why?"]),
        (#"\b(today|tonight|tomorrow|tmrw|morning|evening|soon|later|\d+ ?(am|pm|min\w*|hours?|hrs?|days?|th|st|nd|rd)|\d+:\d+|(at|by) \d+|(mon|tues|wednes|thurs|fri|satur|sun)day)\b"#, ["Okay", "Cool", "Got it", "Noted", "Nice", "Why?"]),
        (#"^\W*((so|and|but|then|ok|okay|now) )?(he|she|they|someone|everyone|this guy|that guy)\b"#, ["I see", "Okay", "Really?", "Why?", "Nice", "Haha"]),
        (#"\b(i|i'?m|i'?ll|i'?ve|we|we'?re|my|me)\b"#, ["Okay", "Nice", "Why?", "Good", "Same", "Haha"]),
    ]
    static func plain(for text: String) -> [String] { shapes.first { has(text, $0.0) }?.1 ?? plain }

    /// The kinds the Mac's model sorts a message into, and the replies written for each.
    static let kinds: [(name: String, replies: [String])] = [
        ("yes or no question", ["Yes", "No", "Not sure", "Yeah", "Nope", "Not yet", "Maybe", "Idk", "Why?"]),
        ("question about a time, place or fact", ["No idea", "Let me check", "Will tell you", "Idk", "Not sure", "Why?"]),
        ("choice between options", ["You pick", "Either is fine", "Anything works", "Up to you"]),
        ("asks for a favour", ["Sure", "Can't, sorry", "When?", "Okay", "Will do", "In a bit"]),
        ("invitation or plan", ["I'm in", "Can't, sorry", "What time?", "Let's do it", "Maybe", "Sounds good"]),
        ("good news", ["Congrats!", "Nice!", "Party?", "Wow", "So happy for you", "Great news"]),
        ("sad or bad news", ["Oh no", "So sorry", "What happened?", "That's sad", "Take care"]),
        ("angry or upset with me", ["Sorry", "My bad", "What happened?", "Didn't mean to", "Won't happen again"]),
        ("teasing or joking", ["Haha", "Okay okay", "So mean", "Lol", "Whatever", "Very funny"]),
        ("compliment", ["Thank you!", "Thanks 😊", "You too", "Haha thanks", "Aww"]),
        ("information or update", plain),
        ("small talk", plain),
    ]
    /// "Good, but only for some people": an opinion about a thing. Spotted by its words, as the model takes "good" for good news.
    static let remark = (name: "remark", replies: ["True", "Yeah", "I see", "Right", "I agree", "Fair"])
    /// For a question about you, where "No idea" would sound odd.
    static let aboutYou = ["Nothing much", "Will tell you", "Why?", "Not sure", "Idk", "Nothing"]
    /// When it isn't clear what the message is.
    static let unsure = ["Okay", "I see"]

    /// Runs on this Mac only. The model names the kind of message, and the replies above answer it. It writes
    /// a reply itself only for facts and choices, and then only in words the chat already holds.
    static func fromMac(_ chat: [Message]) async -> [String] {
        guard #available(macOS 26, *), case .available = SystemLanguageModel.default.availability, let last = chat.last?.text else { return isHindi(chat.last?.text ?? "") ? told : plain }
        let main = gist(of: last)
        if isHindi(last) { return inHinglish(await sort(main), main) }
        var sorted = byGrammar(main)
        if sorted == nil, var kind = await sort(main) {
            if isMisread(kind, main), !isRemark(main) { kind = await sort(main, isStatement: true) ?? unclear }
            sorted = settle(kind, main)
        }
        guard let sorted, let known = (kinds + [remark]).first(where: { $0.name == sorted }) else { return plain }
        let formal = isFormal(last)
        switch sorted {
        case "question about a time, place or fact":
            // Only an answer from earlier in the chat will do.
            let source = chat.dropLast().compactMap(\.text).joined(separator: " ")
            let replies = has(main, #"\b(you|your|u|ur)\b"#) ? aboutYou : known.replies
            return source.isEmpty ? replies : varied(await write(chat, from: source) + replies)
        case "choice between options":
            return varied(await write(chat, from: main) + known.replies)
        case "asks for a favour" where formal, "information or update" where formal: return ["Okay", "Sure", "Thank you"]
        case "invitation or plan" where formal: return ["Yes", "Sorry, I can't", "What time?"]
        case "information or update", "small talk": return plain(for: main)
        default: return known.replies
        }
    }

    private static func has(_ text: String, _ pattern: String) -> Bool { text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil }

    /// Kinds that the shape of the sentence settles, so the model isn't asked.
    static func byGrammar(_ text: String) -> String? {
        if text.count < 90, has(text, #"\w+ or (the |a )?(?!not\b|what\b|something\b)\w+"#) { return "choice between options" }
        if has(text, #"^\W*((hey|bro|dude|man|so|and|but)\W+)?(can|could|will|would) (you|u)\b|^\W*(please|pls|plz)\b|^\W*(send|give|bring|get|lend|show) me\b"#) { return "asks for a favour" }
        if has(text, #"^\W*((hey|bro|dude|man|so|and|but)\W+)?(are|r|is|am|was|were|do|does|did|have|has|had|can|should|shall) (you|u|we|i|it|he|she|they|the|this|that|your|there)\b(?!\W*$)"#) { return "yes or no question" }
        if has(text, #"^\W*(i |we |just |finally )*(bought|got|won) (a|an|the|my|our) (new|first|job|car|bike|phone|promotion|offer)\b"#) { return "good news" }
        if has(text, #"^\W*(?!what|when|where|which|who|why|how)\w+( \w+)?\s*\?+\W*$"#), !isInvite(text) { return "yes or no question" }
        if isInvite(text) { return "invitation or plan" }
        // Too short for the model, which takes "Tonight" or "7 pm" for an invitation.
        if text.split(whereSeparator: \.isWhitespace).count < 4, !asks(text), !isRemark(text), !isNews(text), !has(text, #"\b(you|your|u|ur|sick|ill|sad|hurt|lost|stolen|broke|bad)\b"#) { return "information or update" }
        return nil
    }

    /// Really asks you along. The model calls many messages plans that only mention a time or a place.
    static func isInvite(_ text: String) -> Bool {
        if has(text, #"\b(let'?s|let us)\b(?! (see|say|hope|not|face|just say|be honest))|\bjoin (us|me|in)\b|\b(how about|what about) \w+ing\b|\b(you|u|are you|anyone) (up|down) for\b|^\W*(up|down) for\b|\b(inviting|invited|invite) (you|u)\b|\b(you|u)('?re| are) invited\b"#) { return true }
        if has(text, #"^\W*(lunch|dinner|breakfast|coffee|chai|tea|movie|drinks|party|cricket|football|badminton|gym|walk)\b[^.!?]{0,20}\?"#) { return true }
        if has(text, #"^\W*(i|he|she|they|it|my|his|her)\b"#) { return false }
        return has(text, #"\b(we|you|u) should (all |also |really )?(go|meet|come|hang|play|watch|visit|catch|grab|eat|join)\b|^\W*(\w+ )?(wanna|want to)\b|\b(you|u) (wanna|want to) (go|come|meet|play|watch|grab|eat|join|hang)\b"#)
            || has(text, #"^\W*((hey|bro|dude|so|and|ok|okay|please|just|then|also) )?(come|join)\b(?! (on|back to|to know)\b)|\bcome (over|along|with (us|me)|to my)\b|\bparty at (my|our)\b|^\W*(hey |bro )?meet (me|us|up)\b"#)
    }

    /// Praise for you, not just a sentence with "you" in it.
    static func isPraise(_ text: String) -> Bool {
        has(text, #"\b(you|your|you'?re|u|ur)\b"#) && has(text, #"\b(good|great|nice\w*|amazing\w*|awesome|beautiful\w*|handsome|pretty|cute|best|smart\w*|talented|brilliant|kind|sweet\w*|perfect\w*|lovely|love|well|gorgeous|genius|cool\w*|proud|impress\w*|helpful|funny|legend|incredible|fantastic|stunning)\b"#)
            && !has(text, #"\b(not|never|n't|don'?t|isn'?t|aren'?t|if|should|hope)\b"#)
    }

    private static let unclear = "small talk"
    private static let questions: Set<String> = ["yes or no question", "question about a time, place or fact", "choice between options"]
    private static func asks(_ text: String) -> Bool { has(text, #"\?|\b(what|when|where|which|who|whose|why|how)\b"#) }

    /// The model calls many plain statements questions. Those are sorted again with the questions left out.
    static func isMisread(_ kind: String, _ text: String) -> Bool { questions.contains(kind) && !asks(text) }

    /// Corrects the model where the words rule its answer out.
    static func settle(_ kind: String, _ text: String) -> String {
        let chat = isRemark(text) ? remark.name : unclear
        switch kind {
        case "yes or no question" where has(text, #"^\W*(when|which)\b|\b(what|where|who|why|how)\b"#): return "question about a time, place or fact"
        case "yes or no question" where !text.contains("?") && has(text, #"\b(when|which)\b"#): return "information or update"
        case "question about a time, place or fact", "yes or no question", "choice between options":
            return asks(text) ? (kind == "choice between options" ? "yes or no question" : kind) : chat
        case "compliment": return isPraise(text) ? kind : has(text, #"\b(you|your|you're|u|ur)\b"#) ? "information or update" : remark.name
        case "invitation or plan" where !isInvite(text): return isRemark(text) ? remark.name : "information or update"
        case "angry or upset with me" where !has(text, #"\b(you|your|you're|u|ur)\b"#): return "information or update"
        case "good news" where !isNews(text): return isRemark(text) ? remark.name : "information or update"
        case "small talk": return chat
        case "information or update": return isRemark(text) ? remark.name : kind
        default: return kind
        }
    }

    /// Something good that happened to someone. Without this, "Good idea" would get "Congrats!".
    static func isNews(_ text: String) -> Bool {
        has(text, #"\b(got|won|win|passed|cleared|cracked|topped|selected|placed|hired|promot\w+|engaged|married|marrying|pregnant|baby|graduat\w+|admitted|accepted|approved|bought|finally|born|scored|(new|first) (job|car|bike|house|home|flat|phone|laptop)|offer letter|(good|great|big) news|(completed|finished|submitted) (my|our|his|her|the) (degree|course|project|thesis|training|graduation)|it'?s a (boy|girl))\b"#)
    }

    /// Says what someone thinks of a thing, rather than what happened.
    static func isRemark(_ text: String) -> Bool {
        // "Good, we can start now" and "Okay bro" only begin like an opinion.
        !text.contains("?") && !has(text, #"^\W*(good|great|nice|cool|fine|ok|okay),? (i|i'?m|i'?ll|we|he|she|they|the|bro|bhai|so|then|if|by|now|will|let)\b"#) && (has(text, #"^\W*((it|that|this)('?s| is| was| looks| sounds| seems) |looks |sounds |seems )?(so |very |really |pretty |quite |too |not )?(good|great|nice|cool|awesome|amazing|bad|fine|okay|ok|interesting|useful|helpful|perfect|expensive|costly|cheap|decent|boring)\b"#)
            || (has(text, #"\b(but|although|though|however)\b"#) && has(text, #"\b(good|great|nice|cool|awesome|amazing|bad|fine|well|useful|expensive|costly|cheap|limited|only|works?)\b"#)))
    }

    @available(macOS 26, *)
    private static func sort(_ text: String, isStatement: Bool = false) async -> String? {
        // A statement that looked like a question isn't a request either.
        let names = kinds.map(\.name).filter { !isStatement || !(questions.contains($0) || $0 == "asks for a favour") }
        let list = DynamicGenerationSchema(name: "Kind", anyOf: names)
        guard let schema = try? GenerationSchema(root: .init(name: "Sort", properties: [.init(name: "kind", schema: list)]), dependencies: []) else { return nil }
        let session = LanguageModelSession(model: SystemLanguageModel(guardrails: .permissiveContentTransformations),
                                           instructions: "A friend sent the user a chat message. Decide what kind of message it is.")
        let r = try? await session.respond(to: "Message: \(text)", schema: schema, options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 30))
        return try? r?.content.value(String.self, forProperty: "kind")
    }

    /// Short answers whose every word is in `source`, so nothing can be made up.
    @available(macOS 26, *)
    private static func write(_ chat: [Message], from source: String) async -> [String] {
        let rules = """
            You suggest the next text in a chat between two friends, Me and Friend. Write as Me, answering Friend's last message. \
            The answer is in the chat. Use the same words as the chat.
            """
        let prompt = "\(script(chat))\n\nFriend's last message: \(gist(of: chat.last?.text ?? ""))\nWhat could Me text back?"
        let blank = "What Me would text back, plain and simple, 1 to 4 words"
        guard let lines = await fill(rules, prompt, [blank, "A different simple answer, 1 to 4 words"]) else { return [] }
        return grounded(check(lines, chat: chat), in: source)
    }

    static func grounded(_ ideas: [String], in source: String) -> [String] {
        func words(_ s: String) -> [String] { s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
        let known = Set(words(source)), small: Set<String> = ["the", "a", "at", "in", "on", "by", "to", "it", "s", "is", "around", "am", "pm", "under", "near"]
        return ideas.filter { let w = words($0).filter { !small.contains($0) }; return !w.isEmpty && w.allSatisfy(known.contains) && !$0.contains("?") }
    }

    /// The part of a long message that wants an answer: its last question, else its ending.
    static func gist(of text: String) -> String {
        let flat = text.replacingOccurrences(of: "\n", with: " ")
        guard flat.count > 160 else { return flat }
        let parts = flat.replacingOccurrences(of: #"([.?!,])\s+"#, with: "$1\n", options: .regularExpression).split(separator: "\n").map(String.init)
        return parts.last { $0.contains("?") } ?? String(flat.suffix(160))
    }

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

    /// A form with two blanks. Left to write freely, the model rambles.
    @available(macOS 26, *)
    private static func fill(_ instructions: String, _ prompt: String, _ blanks: [String]) async -> [String]? {
        let word = DynamicGenerationSchema(type: String.self)
        let form = DynamicGenerationSchema(name: "Replies", properties: [
            .init(name: "first", description: blanks[0], schema: word),
            .init(name: "second", description: blanks[1], schema: word)])
        guard let schema = try? GenerationSchema(root: form, dependencies: []) else { return nil }
        let session = LanguageModelSession(model: SystemLanguageModel(guardrails: .permissiveContentTransformations), instructions: instructions)
        guard let r = try? await session.respond(to: prompt, schema: schema, options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 100)) else { return nil }
        return ["first", "second"].compactMap { try? r.content.value(String.self, forProperty: $0) }
    }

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
