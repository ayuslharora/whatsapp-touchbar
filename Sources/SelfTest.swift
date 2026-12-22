import Foundation

func selfTest() -> Never {
    var bad = 0
    func check<T: Equatable>(_ name: String, _ a: T, _ b: T) { if a != b { bad += 1; print("FAIL \(name): \(a) ≠ \(b)") } }
    let sent = Message("Your message, ok, see you at 5, bye, 9:30\u{202F}PM, Sent to Asha, Read")
    check("sent text", sent.text, "ok, see you at 5, bye"); check("mine", sent.mine, true)
    let got = Message("message, Happy birthday!, 9:30\u{202F}PM, Received from Asha")
    check("received text", got.text, "Happy birthday!"); check("not mine", got.mine, false)
    check("group", Message("message from Ravi, hi all, 21:30, Received in Friends").text, "hi all")
    check("older", Message("message, see you, bye, 21 December at 9:30\u{202F}PM, Received from Asha").text, "see you, bye")
    check("time in text", Message("message, ok, call me at 9:30 PM, 9:31 PM, Received from Asha").text, "ok, call me at 9:30 PM")
    check("older photo", Message("Your photo, 21 December at 9:30 PM, Sent to Asha").text, nil)
    check("photo", Message("Your photo, 9:30 PM, Sent to Asha").text, nil)
    check("lines", Message("message, one\ntwo, 9:30 PM, Received from Asha").text, "one\ntwo")
    check("grounded", Replies.grounded(["Under the mat", "Under rug", "204", "at 9"], in: "keys under the mat, room 204"), ["Under the mat", "204"])
    check("sad", Replies.instant(for: "i failed the test again")?.first, "I'm so sorry")
    check("birthday", Replies.instant(for: "Happy birthday bro 🎂")?.first, "Thank you! 😊")
    check("hinglish", Replies.instant(for: "bhai kal aa raha hai?")?.first, "Haan")
    check("usual", Replies.usual, ["Yes", "No", "I see"])
    let asked = [Message("message, when are you leaving?, 9:30 PM, Received from Asha")]
    check("made-up time", Replies.check(["in 15 mins", "soon", "YES", "yes"], chat: asked), ["soon", "Yes"])
    check("long", Replies.gist(of: String(repeating: "blah blah, ", count: 20) + "can you come with me?"), "can you come with me?")
    check("scam", Replies.instant(for: "Share the OTP you received")?.first, "I won't share that")
    check("failed, Hinglish", Replies.instant(for: "yaar exam bahut kharab gaya")?.first, "Koi na yaar")
    check("English stays English", Replies.isHindi("Are you coming to the party tonight? Bring me the file"), false)
    check("phone off", Replies.instant(for: "tera phone kyu band tha")?.first, "Aise hi")
    check("yass", Replies.check(["Yass!", "y", "nah", "nope"], chat: asked), ["yes", "nah"])
    for ad in ["You have got a 30 rupees coupon!", "Congratulations! You've won a ₹30 coupon on your next payment", "Flat 50% off on all shoes. Shop now", "Your order has been delivered",
               "482913 is your login code. Do not share it.", "Your OTP is 482913", "Rs 500 debited from your account"] { check("ad: \(ad)", Replies.instant(for: ad)?.first, "Thank you!") }
    for real in ["i have a coupon for dominos, want to go?", "bro use my coupon", "did your order come?", "Are you coming to the party tonight?", "I passed all my exams", "can you lend me 2000 till friday",
                 "the discount at that shop was crazy", "i got your package from the office"] { check("friend: \(real)", Replies.isAutomatic(real), false) }
    check("too long", Replies.check(["okay", "I would really love to come along"], chat: asked), ["okay"])
    check("question last", Replies.varied(["when?", "yep", "sure", "No", "Let me check"]), ["yep", "No", "when?"])
    check("same fact", Replies.varied(["204", "room 204", "Okay", "Hmm"]), ["204", "Okay", "Hmm"])
    for (text, first) in [("you looked good today", "Thank you!"), ("nice pic", "Thank you!"), ("ok bye", "Bye!"), ("im on my way", "Okay"), ("call you later", "Okay")] {
        check(text, Replies.instant(for: text)?.first, first)
    }
    for text in ["are you good at maths?", "are you coming?", "nobody came to my party"] { check(text, Replies.instant(for: text), nil) }
    check("teasing", Replies.instant(for: "You never compliment me")?.first, "Haha")
    for (text, kind) in [("are you free on sunday", "yes or no question"), ("can we push it to 7 instead of 6", "yes or no question"), ("can you drop me home", "asks for a favour"),
                         ("pizza or burger", "choice between options"), ("i bought a new phone", "good news")] { check(text, Replies.byGrammar(text), kind) }
    check("are you coming or not", Replies.byGrammar("are you coming or not"), "yes or no question")
    check("not a question", Replies.settle("question about a time, place or fact", "traffic is insane today"), "small talk")
    check("how was", Replies.instant(for: "how was the exam")?.first, "Good")
    check("wh", Replies.settle("yes or no question", "what did he say"), "question about a time, place or fact")
    check("note", Message("Messages are end-to-end encrypted.").isNote, true); check("not a note", got.isNote, false)
    check("can't see photos", Replies.instant(for: nil), ["Okay", "I see"])
    check("no rule", Replies.instant(for: "The meeting moved to Friday"), nil)
    check("tidy", Replies.tidy("1. Sure!\n2. \"Not today\"\n- When?"), ["Sure!", "Not today", "When?"])
    check("refusal", Replies.tidy("Sorry, I can't assist with that."), [])
    check("note", Fixer.split("hey cant come // make it polite").note, "make it polite")
    check("link", Fixer.split("see https://a.com/b").text, "see https://a.com/b")
    check("partial", Words.partial("see you tom"), "tom")
    check("instructions", Fixer.rules.hasPrefix("You are a careful editor") && Fixer.rules.hasSuffix("Output only the edited message."), true)
    check("edit", Fixer.isEdit("i won't get time", of: "i will not getting time"), true)
    check("chatty", Fixer.isEdit("Here's a cleaner version:\n\n\"Sorry\"", of: "sorry i could not able to pick your call"), false)
    print(bad == 0 ? "all passed" : "\(bad) failed"); exit(bad == 0 ? 0 : 1)
}
