import AppKit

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
    let reply = Message("Replying to Asha.\nYour message, see you there, 9:30 PM, Sent to Asha, Read")
    check("own reply", reply.mine, true); check("own reply text", reply.text, "see you there")
    let news = Message("Forwarded.\nPhoto from Ravi Rao, Fest: join us!\n\nEntry is free, 9:30\u{202F}AM, Received in College Group")
    check("caption", news.text, "Fest: join us!\n\nEntry is free"); check("caption not mine", news.mine, false)
    check("reply in group", Message("Replying to Asha.\nMessage from Ravi Rao, hi,\nall, 9:30 PM, Received in Friends 9.\n1 reaction.\nliked").text, "hi,\nall")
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
    // A statement the model calls a question is sorted again, not passed off as small talk.
    for text in ["i have an exam tomorrow", "she didn't reply to me", "traffic is insane today"] { check("misread: \(text)", Replies.isMisread("yes or no question", text), true) }
    for (kind, text) in [("yes or no question", "you coming?"), ("question about a time, place or fact", "tell me when you are free"), ("information or update", "i am outside")] { check("read right: \(text)", Replies.isMisread(kind, text), false) }
    for (text, reply) in [("hmm", "Hmm"), ("Oh", "Hmm"), ("yes", "Okay"), ("No", "Okay"), ("not yet", "Okay"), ("i don't know", "Okay")] { check("one word: \(text)", Replies.instant(for: text)?.first, reply) }
    for text in ["let's go for lunch tomorrow", "come over tonight", "join us for cricket at 6", "party at my place on saturday", "you should come with us", "wanna grab coffee", "lunch?", "how about watching a movie",
                 "want to play later", "meet me at the gate", "we should go to goa"] { check("invite: \(text)", Replies.isInvite(text), true) }
    for text in ["7 pm", "Tonight", "let's see", "he is coming with us", "i will be there by 8", "she wants to go home", "the movie starts at 7", "we are meeting at the cafe", "come on", "I want to go back", "they will announce it",
                 "i don't think i can come tonight"] { check("no invite: \(text)", Replies.isInvite(text), false) }
    check("not a plan", Replies.settle("invitation or plan", "they will announce it"), "information or update")
    check("no praise", Replies.settle("compliment", "you forgot to lock the door"), "information or update")
    check("praise", Replies.settle("compliment", "your talk was amazing"), "compliment")
    check("about someone else", Replies.settle("angry or upset with me", "that guy is so rude"), "information or update")
    for (text, first) in [("Canceled", "Oh okay"), ("Reached?", "Yes"), ("??", "What happened?"), ("when will you reach", "Almost there"), ("Ya", "Okay")] { check(text, Replies.instant(for: text)?.first, first) }
    for (text, kind) in [("Tonight", "information or update"), ("biscuits?", "yes or no question")] { check("no model: \(text)", Replies.byGrammar(text), kind) }
    for text in ["got placed", "feeling sick", "lost it"] { check("ask the model: \(text)", Replies.byGrammar(text), nil) }
    check("starts like an opinion", Replies.isRemark("Good we can start now"), false)
    check("plain, but not all the same", Set(["he left", "i am outside", "you said so", "no food left"].map { Replies.plain(for: $0) }).count, 4)
    for text in ["mujhe finally job mil gayi", "arre job mil gayi!", "maine kaam khatam kar liya", "kal wali class cancel ho gayi"] { check("telling: \(text)", Replies.isTelling(text), true); check("model: \(text)", Replies.instant(for: text), nil) }
    for text in ["job mil gayi?", "job mil gayi kya", "tujhe kab mili", "notes bhej de", "kal milte hai", "khana kha liya"] { check("not telling: \(text)", Replies.isTelling(text), false) }
    check("good news in Hinglish", Replies.inHinglish("good news", "job mil gayi!").first, "Congrats yaar!")
    for text in ["jagah tu decide kar le", "tu hi bata", "jo tujhe thik lage", "time tum choose karo"] { check("yours to choose: \(text)", Replies.instant(for: text)?.first, "Thik hai") }
    for text in ["mai decide kar lunga", "tu bata de sir ko"] { check("not yours to choose: \(text)", Replies.instant(for: text)?.contains("Tu hi bata") ?? false, false) }
    check("you decide", Replies.instant(for: "you decide")?.first, "Okay")
    check("this or that", Replies.instant(for: "chai ya coffee")?.first, "Kuch bhi chalega")
    check("money sent", Replies.instant(for: "paise bhej diye")?.first, "Thanks yaar")
    check("lost", Replies.instant(for: "mera bag kho gaya")?.first, "Arre yaar")
    check("small talk is plain", Replies.kinds.first { $0.name == "small talk" }?.replies.first, "Okay")
    check("likes a thing", Replies.settle("compliment", "i love this song"), "remark")
    check("not a question", Replies.settle("question about a time, place or fact", "traffic is insane today"), "small talk")
    check("how was", Replies.instant(for: "how was the exam")?.first, "Good")
    check("wh", Replies.settle("yes or no question", "what did he say"), "question about a time, place or fact")
    check("note", Message("Messages are end-to-end encrypted.").isNote, true); check("not a note", got.isNote, false)
    check("can't see photos", Replies.instant(for: nil), ["Okay", "I see"])
    check("spoken", Reader.spoken("*Exam* at https://a.co/b 🎉"), "Exam at link ")
    let notice = "Dear students,\nThe lab exam is moved to Friday at 10 am in room 204. Latecomers will not be allowed."
    check("faithful", Summary.isFaithful("Lab exam moved to Friday 10 am", to: notice), true)
    check("wrong day", Summary.isFaithful("Lab exam moved to Monday 10 am", to: notice), false)
    check("wrong time", Summary.isFaithful("Lab exam on Friday 11 am", to: notice), false)
    check("lost not", Summary.isFaithful("Come to college tomorrow", to: "Do not come to college tomorrow"), false)
    check("lost not 2", Summary.isFaithful("Water available in Block B", to: "Water will not be available in Block B"), false)
    check("opening", Summary.opening(notice), "The lab exam is moved to Friday at 10 am in room 204.")
    check("accept", WhatsApp.answer(id: "", name: "Accept call"), .accept)
    check("decline", WhatsApp.answer(id: "CallUI_DeclineButton", name: ""), .decline)
    check("not end & accept", WhatsApp.answer(id: "CallUI_EndAcceptButton", name: "End & accept"), nil)
    check("not a video switch", WhatsApp.answer(id: "CallUI_AVAcceptButton", name: "Accept video switch"), nil)
    check("caller", WhatsApp.caller(from: "\u{200E}Asha Rao - \u{200E}WhatsApp voice call"), "Asha Rao, voice call")
    check("unknown caller", WhatsApp.caller(from: "WhatsApp"), "WhatsApp call")
    var taps = 0, holds = 0
    let send = HoldPill("", symbol: "paperplane.fill", heldSymbol: "clock.fill", tint: .green, width: 64, tap: { taps += 1 }, hold: { holds += 1 })
    func wait(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    send.press(); wait(0.1); send.release(inside: true); wait(0.6)
    check("tap sends once", [taps, holds], [1, 0])
    send.press(); wait(0.7); send.release(inside: true)
    check("hold never sends", [taps, holds], [1, 1])
    send.press(); wait(0.1); send.release(inside: false)
    check("sliding off does nothing", [taps, holds], [1, 1])
    let bar = Bar(), live = WhatsApp.Call(), silent = WhatsApp.Call(muted: true)
    bar.follow(live); bar.expectMic(muted: true)
    check("mute shows at once", bar.isMuted, true)
    bar.follow(live); check("old state ignored after a tap", bar.isMuted, true)
    bar.follow(silent); check("WhatsApp agrees", bar.isMuted, true)
    bar.follow(live); check("unmuted in WhatsApp", bar.isMuted, false)
    bar.expectMic(muted: true, for: -1); bar.follow(live); check("tap that didn't work", bar.isMuted, false)
    check("no rule", Replies.instant(for: "The meeting moved to Friday"), nil)
    check("tidy", Replies.tidy("1. Sure!\n2. \"Not today\"\n- When?"), ["Sure!", "Not today", "When?"])
    check("refusal", Replies.tidy("Sorry, I can't assist with that."), [])
    check("note", Fixer.split("hey cant come // make it polite").note, "make it polite")
    check("link", Fixer.split("see https://a.com/b").text, "see https://a.com/b")
    check("partial", Words.partial("see you tom"), "tom")
    for (typed, word) in [("nolej", "knowledge"), ("avelable", "available"), ("sikology", "psychology"), ("shedjule", "schedule"), ("definatly", "definitely")] {
        check("sounds like \(word)", Spelling.shared.guesses(for: typed).contains(word), true)
    }
    check("common first", Words.merge(["averrable"], ["available"], typed: "avelable"), ["available", "averrable"])
    check("unfinished word", Words.merge(["different", "difference"], ["deaf"], typed: "diffe"), ["different", "difference"])
    // The right letters in the wrong places: the "n" is two away from home, which used to count as two mistakes.
    for (typed, right) in [("prensece", "presence"), ("frequnecy", "frequency"), ("tommrow", "tomorrow")] { check("shuffled: \(typed)", Spelling.shared.guesses(for: typed).first, right) }
    check("shuffled beats close", Words.merge(["princess", "princes"], ["presence", "presses"], typed: "prensece").first, "presence")
    check("short words", ["fone", "nite"].map { Spelling.shared.guesses(for: $0).first }, ["phone", "night"])

    func ways(_ typed: String, after: String = "", mac: [String] = [], yours: [String] = []) -> [String] {
        Words.arrange(typed, after: after, mac: mac, sounds: [], yours: yours, isWord: Hinglish.shared.knows(typed))
    }
    check("hinglish is left alone", ways("yaar", mac: ["year", "your"]), [])
    check("hinglish is finished", ways("paun", after: "bhai mai ", mac: ["paunch"]).first, "paunga")
    check("english stays first", ways("ka", after: "i will ", mac: ["karate"]).first, "karate")
    check("capital kept", ways("Bat", after: "yaar ").first, "Bata")
    check("your words", ways("ko", after: "i live in ", mac: ["koala"], yours: ["Koramangala"]), ["koala", "Koramangala"])

    let habits = Habits(nil)
    for _ in 0..<2 { habits.used(["Koramangala"]) }
    check("not learned yet", habits.finishing("kor"), [])
    habits.used(["Koramangala"])
    check("learned", habits.finishing("kor"), ["Koramangala"])
    for (text, right) in [("i dont know, im sure he cant", "i don't know, i'm sure he can't"), ("Dont. DONT", "Don't. DON'T"), ("its cover, i feel ill", "its cover, i feel ill"),
                          ("see im.com/dont or @thats", "see im.com/dont or @thats"), ("i don't", "i don't")] { check("fix: \(text)", Fixer.apostrophes(in: text), right) }
    func short(_ typed: String, mac: [String] = [], isWord: Bool = false) -> [String] { Words.arrange(typed, after: "i ", mac: mac, sounds: ["done", "dent"], yours: [], isWord: isWord) }
    check("dont", short("dont", mac: ["don’t", "done"]), ["don't", "done", "dent"])
    check("Dont", short("Dont").first, "Don't")
    check("didnt, once learned", short("didnt", isWord: true).first, "didn't")
    for (typed, right) in [("cant", "can't"), ("wont", "won't"), ("im", "i'm"), ("thats", "that's")] { check(typed, short(typed).first, right) }
    check("not learned without its apostrophe", Habits.words(in: "i didnt see, dont wait"), ["see", "wait"])
    check("what is learned", Habits.words(in: "Bro bro, my definatly code is 4821 at https://a.co/b, OK"), ["Bro", "code"])
    for _ in 0..<2 { habits.tapped("No") }
    check("replies stay put", habits.order(["Yes", "No", "Not sure"]), ["Yes", "No", "Not sure"])
    habits.tapped("No")
    check("favourite first", habits.order(["Yes", "No", "Not sure"]), ["No", "Yes", "Not sure"])
    for _ in 0..<5 { habits.tapped("under the mat") }
    let mine = Habits(nil), plan = ["Haan", "Nahi", "Kab?", "Pakka", "Dekhte hai", "Chalo"]
    check("first three until it learns", Replies.pick(plan, favourites: mine), ["Haan", "Nahi", "Kab?"])
    for m in ["pakka", "Pakka!", "PAKKA 👍"] { mine.sent(m) }
    check("typed replies come up", Replies.pick(plan, favourites: mine), ["Pakka", "Haan", "Kab?"])
    for m in ["thik h", "theek hai", "Thik hai"] { mine.sent(m) }
    check("spellings count together", mine.order(["Accha", "Thik hai"]), ["Thik hai", "Accha"])
    let once = Habits(nil)
    for _ in 0..<2 { once.tapped("Pakka"); once.sent("Pakka") }
    check("a tap counts once", once.order(plan).first, "Haan")
    check("own words not matched", ["meet me at the station at 5", "Rahul", "the code is 4821", ""].map(Replies.matching), [nil, nil, nil, nil])
    for (text, first) in [("did you eat?", "Yes"), ("khana khaya?", "Haan"), ("bro are you free tonight?", "Yes"), ("can i call you", "Sure"), ("running late, sorry", "No worries"),
                          ("wait 2 min", "Okay"), ("reached home", "Great"), ("nvm", "Okay"), ("aur bata", "Kuch nahi"), ("ruk bhai", "Thik hai"), ("naraz hai kya?", "Nahi yaar")] {
        check(text, Replies.instant(for: text)?.first, first)
    }
    for text in ["i am free to choose my own hours", "she sent flowers to her mom", "why did the meeting move to Friday", "the late fee is 500 now", "did you have the notes from class?", "why not", "what happened to the project deadline"] { check("not matched: \(text)", Replies.instant(for: text), nil) }
    check("chat replies not kept", habits.order(["Yes", "under the mat"]), ["Yes", "under the mat"])

    let old = Message("Your message, hello, 9:30 PM, Sent to Asha, Read"), new = Message("Your message, see you at 5, 9:31 PM, Sent to Asha, Sent")
    var watcher = SentWatcher()
    check("still writing", watcher.see(draft: "see you at", newest: old), nil)
    check("not in the chat yet", watcher.see(draft: "", newest: old), nil)
    check("sent", watcher.see(draft: "", newest: new), "see you at 5")
    check("only once", watcher.see(draft: "", newest: new), nil)
    _ = watcher.see(draft: "never mind", newest: old)
    check("deleted or another chat", watcher.see(draft: "", newest: new), nil)
    check("instructions", Fixer.rules.hasPrefix("You are a careful editor") && Fixer.rules.hasSuffix("Output only the edited message."), true)
    check("edit", Fixer.isEdit("i won't get time", of: "i will not getting time"), true)
    check("chatty", Fixer.isEdit("Here's a cleaner version:\n\n\"Sorry\"", of: "sorry i could not able to pick your call"), false)
    check("talks about the draft", Fixer.isEdit("The draft is a question, so I'll edit it", of: "what is it about then"), false)
    check("no new semicolons", Fixer.tidy("ok; it’s fine", from: "ok its fine"), "ok, it's fine")
    check("changed words", Magic.view("what do you say", was: "what you say").filter(\.changed).map(\.word), ["do"])
    check("nothing changed", Magic.view("all good", was: "all good").contains(where: \.changed), false)
    check("long message starts near the change", Magic.view(String(repeating: "word ", count: 30) + "went", was: String(repeating: "word ", count: 30) + "goed").map(\.word), ["…", "word", "word", "word", "went"])
    let font: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15)]
    let long = Magic.fit(NSAttributedString(string: String(repeating: "yes 😊 ", count: 60), attributes: font), in: 600)
    check("long line fits", long.size().width <= 600 && long.size().width > 560 && long.string.hasSuffix("…"), true)
    check("short line untouched", Magic.fit(NSAttributedString(string: "hello", attributes: font), in: 600).string, "hello")
    for (text, kind) in [("Good. Although it is for a few people", "remark"), ("Good idea", "remark"), ("i got the job!!", "good news"), ("it's a girl!", "good news"),
                         ("They sent the file", "information or update")] { check("news? \(text)", Replies.settle("good news", text), kind) }
    let friend = Message("message, kal ka plan?, 9:30 PM, Received from Asha")
    check("one-to-one", friend.isPrivate, true)
    for l in ["message from Ravi, hi all, 21:30, Received in Friends", "message, hi, 21:30, Received in Friends", "Your message, hi, 9:30 PM, Sent to Asha, Read", "Messages are encrypted", "Replying to Asha.\nMessage from Ravi Rao, hi, 9:30 PM, Received in Friends 9.",
              "message, he said 9:30 PM, Received from Asha, 21:30, Received in Friends"] { check("not one-to-one: \(l)", Message(l).isPrivate, false) }
    check("suits Groq", SmartReplies.suits(friend), true)
    for t in ["my password is blue42", "the OTP is 4821", "Flat 50% off, shop now"] { check("stays on the Mac: \(t)", SmartReplies.suits(Message("message, \(t), 9:30 PM, Received from Asha")), false) }
    check("veil", SmartReplies.veil("see https://a.co/b or mail me@x.com, call +91 98765 43210, room 204"), "see (link) or mail (address) call (number), room 204")
    check("veil a secret", SmartReplies.veil("my cvv is 123"), "(private)")
    check("no names sent", SmartReplies.script([Message("Your message, hello, 9:30 PM, Sent to Asha, Read"), friend]), "Me: hello\nFriend: kal ka plan?")
    let read = SmartReplies.read(#"{"pick":["tu bata","Not on the list"],"write":["ghar pe milte hai","at 7 pm"]}"#, chat: [friend])
    check("only from the list", read?.picks, ["Tu bata"]); check("no made-up time", read?.own, ["Ghar pe milte hai"])
    check("writes like you", SmartReplies.read(#"{"pick":["Okay"]}"#, chat: [Message("Your message, hello, 9:30 PM, Sent to Asha, Read"), friend])?.picks, ["okay"])
    check("bad answer", SmartReplies.read("sorry", chat: [friend])?.picks, nil)
    check("two of its own, one pick", SmartReplies.mix(["A", "B"], ["C", "D", "E"]).map(\.text), ["C", "D", "A"])
    check("wrote too little", SmartReplies.mix(["A", "B"], ["C"]).map(\.source), [.groq, .list, .list])
    check("said twice", SmartReplies.mix(["Okay", "Hmm"], ["okay!", "sure"]).map(\.text), ["okay!", "sure", "Hmm"])
    check("much the same", SmartReplies.mix(["No"], ["Nope", "Which movie?", "Kab?"]).map(\.text), ["Nope", "Which movie?", "Kab?"])
    check("generic isn't its own", SmartReplies.read(#"{"pick":["Okay"],"write":["arre yaar!","proxy laga de yaar"]}"#, chat: [friend])?.own, ["Proxy laga de yaar"])
    for t in ["attendance short hai meri", "mera charger kho gaya", "assignment submit karna bhul gaya", "kuch nahi padha maine"] { check("trouble: \(t)", Replies.inHinglish("small talk", t).first, "Arre yaar") }
    for t in ["Jhootha hai tu pakka", "jhut mat bol", "tu jhooth bol raha hai"] { check("called a liar: \(t)", Replies.instant(for: t)?.first, "Arre sach mein") }
    check("someone else lied", Replies.instant(for: "wo jhooth bol raha hai")?.first == "Arre sach mein", false)
    check("called names", Replies.instant(for: "pagal hai kya tu")?.first, "Haha")
    for t in ["bada aaya engineer", "tu toh gaya aaj"] { check("not a question: \(t)", Replies.inHinglish("yes or no question", t).contains("Nahi"), false) }
    for t in ["bas khatam ho gaya", "bhai pahunch gaya", "bus aa rahi"] { check("unclear, so not yes or no: \(t)", (Replies.instant(for: t) ?? []).prefix(3).filter { ["Haan", "Nahi", "Abhi nahi", "Ek min"].contains($0) }.count <= 1, true) }
    for t in ["kal aa raha hai?", "khana khaya", "notes bhej de"] { check("clear: \(t)", Replies.instant(for: t)?.first, "Haan") }
    check("someone else is mad", Replies.instant(for: "ye banda pagal hai")?.contains("Tu bhi") ?? false, false)
    check("a real question", Replies.answers("tujhe ye pasand hai kya").first, "Haan"); check("asks for a fact", Replies.answers("ye kaun hai").first, "Pata nahi")
    for t in ["koi problem nahi", "aaj ghar pe hu", "problem solve ho gayi"] { check("no trouble: \(t)", Replies.isTrouble(t), false) }
    check("list is ready-made", SmartReplies.list.allSatisfy(Replies.isReadyMade), true)
    check("add keys", Groq.edit("# mine\none\n", add: ["one", "two"]), "# mine\none\ntwo\n")
    check("remove a key", Groq.edit("# mine\none\ntwo\n", remove: "one"), "# mine\ntwo\n")
    check("pasted keys", Settings.keys(in: "gsk_aaaaaaaaaaaaaaaaaaaa, gsk_bbbbbbbbbbbbbbbbbbbb\nhello"), ["gsk_aaaaaaaaaaaaaaaaaaaa", "gsk_bbbbbbbbbbbbbbbbbbbb"])
    let tally = Habits(nil); tally.count(.listShown, 2); tally.count(.listShown)
    check("tally", tally.counted(.listShown), 3)
    check("several keys", Groq.keys(in: "# mine\n one \n\ntwo\none\n"), ["one", "two"])
    check("key used up", Groq.rest(status: 429, retryAfter: "7"), 7)
    check("server trouble", Groq.rest(status: 500, retryAfter: nil), nil)
    print(bad == 0 ? "all passed" : "\(bad) failed"); exit(bad == 0 ? 0 : 1)
}
