import AppKit

final class Pill: NSButton {
    private let handler: () -> Void
    private let tint: NSColor, ink: NSColor
    /// `quiet` is for buttons you rarely need: darker, with a grey sign.
    init(_ title: String, symbol: String? = nil, tint: NSColor? = nil, ink: NSColor? = nil, quiet: Bool = false, width: CGFloat? = nil, handler: @escaping () -> Void) {
        self.handler = handler
        self.tint = tint ?? NSColor(white: quiet ? 0.13 : 0.22, alpha: 1)
        self.ink = ink ?? (quiet ? NSColor(white: 0.68, alpha: 1) : .white)
        super.init(frame: .zero)
        bezelStyle = .rounded; imageHugsTitle = true
        target = self; action = #selector(fire)
        lineBreakMode = .byTruncatingTail
        if let width { widthAnchor.constraint(equalToConstant: width).isActive = true }
        show(title, symbol)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { handler() }

    /// `on` turns the button light, for something that is switched on right now: muted, sharing, reading.
    func show(_ title: String, _ symbol: String?, on: Bool = false) {
        let ink = on ? NSColor.black : self.ink
        bezelColor = on ? NSColor(white: 0.92, alpha: 1) : tint
        attributedTitle = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: ink])
        image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: title) }?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .medium).applying(.init(paletteColors: [ink])))
        imagePosition = image == nil ? .noImage : title.isEmpty ? .imageOnly : .imageLeading
    }
}

/// Message box empty: delete · three reply ideas · AI, if switched on.
/// Writing: Fix · three words · Send.   After Fix: the styles.   After a rewrite: Undo · Change it · Send.
/// Where only admins can write: Read aloud · Short version · Mute.
/// While WhatsApp asks who to delete a message for: For me · For everyone · Cancel.
/// When a call comes in, whichever app is in front: Decline · Accept.
/// In a call: Mute · Camera · Share · End.
final class Bar: NSObject, NSTouchBarDelegate {
    enum Mode: Equatable { case readOnly, muting, summing, summary, empty, thinking, writing, styles, fixing, fixed, notice, ringing, deleting, deletingMine, call }

    private static let green = NSColor(red: 0.07, green: 0.55, blue: 0.33, alpha: 1)
    private static let redText = NSColor(red: 1.0, green: 0.36, blue: 0.33, alpha: 1)
    private static let red = NSColor(red: 0.80, green: 0.18, blue: 0.16, alpha: 1)
    private static let layouts: [Mode: [String]] = [
        .readOnly: ["read", "short", "flex", "quiet"],
        .muting: ["muteFor", "quiet8", "quietWeek", "quietAlways", "flex", "quietBack"],
        .summing: ["summing"],
        .summary: ["summary", "flex", "summaryBack"],
        .empty: ["delete", "flex", "ideas"],
        .thinking: ["delete", "flex", "thinking"],
        .writing: ["fix", "flex", "words", "flex", "send"],
        .styles: Fixer.styles.map(\.name) + ["flex", "back"],
        .fixed: ["undoFix", "again", "flex", "sendFixed"],
        .fixing: ["magic"],
        .notice: ["notice"],
        .deleting: ["deleteWhat", "flex", "deleteMe", "deleteAll", "deleteNot"],
        .deletingMine: ["deleteWhat", "flex", "deleteMe", "deleteNot"],
        .ringing: ["bell", "incoming", "flex", "decline", "answer"],
        .call: ["mute", "camera", "share", "flex", "end"],
    ]

    private var views: [String: NSView] = [:]
    private let magic = Magic(.fixing, width: 640), pondering = Magic(.thinking, width: 570)
    private let summing = Magic(.thinking, width: 640), summary = NSTextField(labelWithString: "")
    private let reader = Reader()
    private var read: Pill!
    private enum Panel { case none, muting, summing, summary }
    private var readOnly = false, panel = Panel.none, announcement: Message?
    private var thinking = false                    // the Mac's AI is busy with reply ideas
    private var ideaKeys: [Pill] = [], wordKeys: [Pill] = []
    private let notice = NSTextField(labelWithString: "")
    private var mute: Pill!, camera: Pill!, share: Pill!

    // What is going on. Main thread only.
    private var call: WhatsApp.Call?
    private var ringingSince: Date?
    private var question: WhatsApp.DeleteQuestion?, askedAt = Date()
    var lookAgain: () -> Void = {}
    private let deleteWhat = NSTextField(labelWithString: "Delete this message?")
    private var micTap: (muted: Bool, until: Date)?     // what the last tap asked for, until WhatsApp shows it
    private let incoming = NSTextField(labelWithString: ""), muteFor = NSTextField(labelWithString: "Mute for")
    private let bell = Magic(.ringing, width: 26)
    private var draft = ""
    private var choosing = false
    private var sent = SentWatcher()
    private var fixed: (before: String, after: String)?
    private var working = false                     // Claude is busy
    private var noticeWork: DispatchWorkItem?
    private var ideas: [String] = [], ideasFor: String?
    private var sources: [SmartReplies.Source] = [], chose = false      // empty unless you asked for AI replies
    private var ask: Pill!, chat: [Message] = []
    private var words: [String] = [], wordsFor = ""
    private var mode = Mode.empty

    override init() {
        super.init()
        func menu(_ title: String, _ symbol: String, _ ids: [String], _ place: String, width: CGFloat, tint: NSColor? = nil, fail: String) -> Pill {
            let p = Pill(title, symbol: symbol, tint: tint, width: width) { [unowned self] in choose(ids, in: place, fail: fail) }
            return p
        }
        /// Tap to send, hold to schedule, as in WhatsApp.
        func sender(_ title: String, width: CGFloat) -> HoldPill {
            HoldPill(title, symbol: "paperplane.fill", heldSymbol: "clock.fill", tint: Bar.green, width: width,
                     tap: { [unowned self] in send() }, hold: { [unowned self] in run { WhatsApp.openSchedule() } })
        }
        func row(_ keys: [Pill], width: CGFloat) -> NSStackView {
            let r = NSStackView(views: keys)
            r.spacing = 8; r.distribution = .fillEqually
            r.widthAnchor.constraint(equalToConstant: width).isActive = true
            return r
        }
        ideaKeys = (0..<3).map { i in Pill("") { [unowned self] in if ideas.indices.contains(i) { take(i) } } }
        wordKeys = (0..<3).map { i in Pill("") { [unowned self] in if words.indices.contains(i) { accept(words[i]) } } }
        ask = Pill("AI", symbol: "cloud.fill", width: 68) { [unowned self] in askGroq() }
        ask.setAccessibilityLabel("AI replies from Groq")
        ask.isHidden = true
        let three = NSStackView(views: ideaKeys); three.spacing = 8; three.distribution = .fillEqually
        let ideasRow = NSStackView(views: [three, ask]); ideasRow.spacing = 8; ideasRow.distribution = .fill
        ideasRow.widthAnchor.constraint(equalToConstant: 570).isActive = true
        views["ideas"] = ideasRow
        views["words"] = row(wordKeys, width: 430)

        views["delete"] = Pill("", symbol: "trash.fill", quiet: true, width: 44) { [unowned self] in
            run { [weak self] in
                let problem = WhatsApp.openDeleteChoice()
                for wait in [0.15, 0.5] { DispatchQueue.main.asyncAfter(deadline: .now() + wait) { self?.lookAgain() } }
                return problem
            }
        }
        views["deleteWhat"] = deleteWhat
        views["deleteMe"] = Pill("For me", ink: Bar.redText, width: 120) { [unowned self] in answerDelete("delete for me") }
        views["deleteAll"] = Pill("For everyone", ink: Bar.redText, width: 140) { [unowned self] in answerDelete("delete for everyone") }
        views["deleteNot"] = Pill("", symbol: "xmark", quiet: true, width: 48) { [unowned self] in answerDelete("cancel") }

        views["fix"] = Pill("Fix", symbol: "sparkles", width: 84) { [unowned self] in tapFix() }
        views["send"] = sender("", width: 64)
        views["sendFixed"] = sender("Send", width: 100)
        for s in Fixer.styles { views[s.name] = Pill(s.name, symbol: s.note.isEmpty ? "sparkles" : nil, width: 98) { [unowned self] in fix(note: s.note) } }
        views["back"] = Pill("", symbol: "xmark", quiet: true, width: 48) { [unowned self] in choosing = false; layOut() }
        views["undoFix"] = Pill("Undo", symbol: "arrow.uturn.backward", width: 110) { [unowned self] in undoFix() }
        views["again"] = Pill("Change it", symbol: "sparkles", width: 124) { [unowned self] in fixed = nil; choosing = true; layOut() }

        let gone = "Not available right now"
        mute = Pill("Mute", symbol: "mic.fill", width: 108) { [unowned self] in tapMic() }
        camera = Pill("Camera on", symbol: "video.fill", width: 134) { [unowned self] in run { WhatsApp.toggleCamera() ? nil : gone } }
        views["incoming"] = incoming; views["muteFor"] = muteFor; views["bell"] = bell
        views["decline"] = Pill("Decline", symbol: "phone.down.fill", tint: Bar.red, width: 150) { [unowned self] in answer(.decline) }
        views["answer"] = Pill("Accept", symbol: "phone.fill", tint: Bar.green, width: 150) { [unowned self] in answer(.accept) }
        share = menu("Share", "rectangle.on.rectangle", ["start_screen_sharing", "stop_screen_sharing"], "Call", width: 96, fail: gone)
        views["mute"] = mute; views["camera"] = camera; views["share"] = share
        views["end"] = menu("End", "phone.down.fill", ["end_call"], "Call", width: 96, tint: Bar.red, fail: gone)
        read = Pill("Read aloud", symbol: "speaker.wave.2.fill", width: 140) { [unowned self] in toggleReading() }
        reader.onEnd = { [unowned self] in read.show("Read aloud", "speaker.wave.2.fill") }
        views["read"] = read
        views["short"] = Pill("Short version", symbol: "text.alignleft", width: 150) { [unowned self] in shorten() }
        views["quiet"] = Pill("Mute", symbol: "bell.slash.fill", width: 100) { [unowned self] in panel = .muting; layOut() }
        for (name, title, id) in [("quiet8", "8 hours", "8_hours"), ("quietWeek", "1 week", "1_week"), ("quietAlways", "Always", "always")] {
            views[name] = Pill(title, width: 110) { [unowned self] in silence(id, title) }
        }
        for name in ["quietBack", "summaryBack"] { views[name] = Pill("", symbol: "xmark", quiet: true, width: 48) { [unowned self] in panel = .none; layOut() } }
        views["summing"] = summing; views["summary"] = summary
        for l in [notice, summary, incoming, muteFor, deleteWhat] {
            l.font = .systemFont(ofSize: 14, weight: .medium); l.textColor = .white; l.lineBreakMode = .byTruncatingTail
            l.widthAnchor.constraint(lessThanOrEqualToConstant: l === summary ? 590 : l === incoming ? 290 : 640).isActive = true
        }
        muteFor.textColor = NSColor(white: 0.68, alpha: 1)
        views["magic"] = magic; views["thinking"] = pondering; views["notice"] = notice
        let blank = NSView(); blank.widthAnchor.constraint(equalToConstant: 1).isActive = true
        views["blank"] = blank
        let gap = NSView(); gap.widthAnchor.constraint(equalToConstant: 14).isActive = true
        views["gap"] = gap
        label(ideaKeys, ideas)
    }

    // MARK: layout

    /// Every layout ends in a small gap, so nothing touches the arrow of the Control Strip.
    private static func ids(_ names: [String]) -> [NSTouchBarItem.Identifier] {
        (names + ["gap"]).map { $0 == "flex" ? .flexibleSpace : .init("wtb." + $0) }
    }

    lazy var touchBar: NSTouchBar = {
        let b = NSTouchBar()
        b.delegate = self
        b.defaultItemIdentifiers = Bar.ids(Bar.layouts[mode]!)
        b.escapeKeyReplacementItemIdentifier = .init("wtb.blank")
        return b
    }()

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard let v = views[String(identifier.rawValue.dropFirst(4))] else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = v
        return item
    }

    private func label(_ keys: [Pill], _ texts: [String]) {
        for (i, k) in keys.enumerated() {
            let t = i < texts.count ? texts[i] : ""
            if k.title != t { k.show(t, nil) }
            k.isHidden = t.isEmpty
        }
    }

    private func layOut() {
        let now: Mode = noticeWork != nil ? .notice : ringingSince != nil ? .ringing : question.map { $0.forEveryone ? .deleting : .deletingMine } ?? (working ? .fixing : call != nil ? .call
            : readOnly ? [.none: .readOnly, .muting: .muting, .summing: .summing, .summary: .summary][panel]!
            : draft.isEmpty ? (thinking ? .thinking : .empty) : choosing ? .styles : fixed != nil ? .fixed : .writing)
        guard now != mode else { return }
        let arriving = mode == .thinking && now == .empty
        let before = Set(Bar.layouts[mode]!)
        mode = now
        if now == .ringing { bell.start("") } else { bell.stop() }
        if now == .summing { summing.start("Finding the main point") } else { summing.stop() }
        if now == .thinking { pondering.start("Thinking of a reply") } else { pondering.stop() }
        touchBar.defaultItemIdentifiers = Bar.ids(Bar.layouts[now]!)
        if arriving { slideIn(ideaKeys) } else { fadeIn(Bar.layouts[now]!.filter { !before.contains($0) }.compactMap { views[$0] }) }
    }

    /// Reply ideas arrive one after another. They can be tapped from the start.
    private func slideIn(_ keys: [NSView]) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        for (i, k) in keys.enumerated() {
            k.wantsLayer = true
            let slide = CABasicAnimation(keyPath: "transform.translation.x"); slide.fromValue = 36; slide.toValue = 0
            let glow = CABasicAnimation(keyPath: "opacity"); glow.fromValue = 0; glow.toValue = 1
            for a in [slide, glow] {
                a.duration = 0.32; a.beginTime = CACurrentMediaTime() + Double(i) * 0.08; a.fillMode = .backwards
                a.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
                k.layer?.add(a, forKey: a.keyPath)
            }
        }
    }

    /// Eases new things in, so a change of layout doesn't flicker. They can be tapped from the start.
    private func fadeIn(_ new: [NSView]) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        new.forEach { $0.alphaValue = 0.15 }
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.18
            new.forEach { $0.animator().alphaValue = 1 }
        }
    }

    func say(_ text: String, for seconds: Double = 2) {
        notice.stringValue = text
        noticeWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.noticeWork = nil; self?.layOut() }
        noticeWork = w
        layOut()
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: w)
    }

    // MARK: following WhatsApp

    /// Showing something that shouldn't be cut off.
    var busy: Bool { working || noticeWork != nil }

    struct Look { var call: WhatsApp.Call?; var draft: String?; var recent: [Message] = []; var atEnd = true; var readOnly = false; var question: WhatsApp.DeleteQuestion? = nil }

    func update(_ now: Look) {
        if now.question != question {
            if question == nil { askedAt = Date() }
            question = now.question
        }
        follow(now.call)
        // The newest message with words in it. A new one closes what was open for the old one.
        let newest = now.recent.last { $0.text != nil && !$0.isNote }
        if now.readOnly != readOnly || newest != announcement {
            readOnly = now.readOnly; announcement = newest; panel = .none; reader.stop()
        }
        if readOnly { draft = ""; fixed = nil; choosing = false; thinking = false; ideasFor = nil; layOut(); return }
        draft = now.draft ?? ""
        if now.draft != nil, let text = sent.see(draft: draft, newest: now.recent.last) {
            Habits.shared.sent(text)
            if !sources.isEmpty, !chose { chose = true; Habits.shared.count(.own) }
            DispatchQueue.global(qos: .utility).async {
                let words = Habits.words(in: text)
                DispatchQueue.main.async { Habits.shared.used(words) }
            }
        }
        if draft.isEmpty { choosing = false }
        if let f = fixed, f.after != draft { fixed = nil }
        suggestWords(atEnd: now.atEnd)
        suggestReplies(now.recent)
        layOut()
    }

    var isMuted: Bool { call?.muted ?? false }

    /// Shows how the call stands. Just after a tap WhatsApp still reports the old state, so the tap wins for a moment.
    func follow(_ seen: WhatsApp.Call?) {
        var now = seen
        if let tap = micTap {
            if now == nil || now!.muted == tap.muted || Date() > tap.until { micTap = nil } else { now!.muted = tap.muted }
        }
        guard now != call else { return }
        call = now
        if let c = now {
            mute.show(c.muted ? "Unmute" : "Mute", c.muted ? "mic.slash.fill" : "mic.fill", on: c.muted)
            camera.show(c.cameraOff ? "Camera on" : "Camera off", c.cameraOff ? "video.fill" : "video.slash.fill")
            share.show(c.sharing ? "Stop" : "Share", "rectangle.on.rectangle", on: c.sharing)
        }
        layOut()
    }

    /// The button changes at once; if WhatsApp then disagrees, it goes back to what WhatsApp says.
    func expectMic(muted: Bool, for seconds: Double = 1.5) {
        guard var c = call else { return }
        c.muted = muted
        micTap = nil
        follow(c)
        micTap = (muted, Date().addingTimeInterval(seconds))
    }

    private func tapMic() {
        guard call != nil, allowed() else { return }
        expectMic(muted: !isMuted)
        run { [weak self] in
            if WhatsApp.toggleMic() { return nil }
            DispatchQueue.main.async { self?.micTap = nil }
            return "Not available right now"
        }
    }

    /// A call is ringing, or has stopped ringing.
    func ring(_ who: String?) {
        if let who, incoming.stringValue != who { incoming.stringValue = who }
        guard (who != nil) != (ringingSince != nil) else { return }
        ringingSince = who == nil ? nil : Date()
        layOut()
    }

    private func answerDelete(_ choice: String) {
        guard question != nil, Date().timeIntervalSince(askedAt) > 0.5 else { return }      // not a leftover tap
        run { [weak self] in
            let ok = WhatsApp.answerDelete(choice)
            DispatchQueue.main.async { self?.lookAgain() }
            return ok ? nil : "Couldn't do that. Please choose in WhatsApp"
        }
    }

    private func answer(_ a: WhatsApp.Answer) {
        // The buttons appear by surprise: a tap meant for what was there before must not answer the call.
        guard let since = ringingSince, Date().timeIntervalSince(since) > 0.7 else { return }
        say(a == .accept ? "Answering" : "Declining", for: 1.5)
        run(behind: true) { WhatsApp.answer(a) ? nil : a == .accept ? "Couldn't answer" : "Couldn't decline" }
    }

    private func suggestWords(atEnd: Bool) {
        let text = atEnd ? draft : ""
        guard text != wordsFor else { return }
        wordsFor = text
        Words.suggest(for: text) { [weak self] found in
            guard let self, self.wordsFor == text else { return }       // something newer was typed
            self.words = found
            self.label(self.wordKeys, found)
        }
    }

    private func suggestReplies(_ recent: [Message]) {
        let last = recent.last
        let key = last.map { $0.mine ? "" : $0.label } ?? ""
        // The button for AI replies is there only if you switched it on, and only where they may be asked for.
        let may = SmartReplies.isOn && (last.map(SmartReplies.suits) ?? false)
        defer { ask.isHidden = !may || !sources.isEmpty; chat = recent }
        guard key != ideasFor else { return }
        ideasFor = key; sources = []; chose = false
        thinking = false
        func show(_ r: [String]) { ideas = Replies.pick(r, favourites: .shared); label(ideaKeys, ideas) }
        guard let last, !last.mine, !last.deleted, !last.isNote else { show([]); return }
        if let r = Replies.instant(for: last.text) { show(r); return }
        show([])
        thinking = true         // say so, rather than show a guess that then changes
        Task { @MainActor [weak self] in
            let r = await Replies.fromMac(recent)
            guard let self, self.ideasFor == key else { return }
            self.thinking = false
            show(r)
            self.layOut()
        }
    }

    /// The AI button. This is the only place that sends messages from a chat to Groq.
    private func askGroq() {
        guard allowed(), !thinking, let key = ideasFor, SmartReplies.isOn, let last = chat.last, last.label == key, SmartReplies.suits(last) else { return }
        let recent = chat
        thinking = true
        layOut()
        Task { @MainActor [weak self] in
            let found = await SmartReplies.make(recent)
            guard let self, self.ideasFor == key else { return }       // a newer message came
            self.thinking = false
            guard let found else { self.say(Groq.saved.isEmpty ? "Add a Groq key first: open WhatsApp Touch Bar" : "Groq didn't answer. Try again later"); return }
            self.ideas = found.map(\.text); self.sources = found.map(\.source)
            self.label(self.ideaKeys, self.ideas)
            self.ask.isHidden = true
            Habits.shared.count(.listShown, found.filter { $0.source == .list }.count)
            Habits.shared.count(.groqShown, found.filter { $0.source == .groq }.count)
            self.layOut()
        }
    }

    func leave() { choosing = false; panel = .none; reader.stop(); layOut() }

    // MARK: taps. Each checks again that WhatsApp is in front.

    /// Everything but answering a call needs WhatsApp in front, so nothing is typed or pressed behind your back.
    private func allowed(behind: Bool = false) -> Bool {
        guard behind || WhatsApp.isFront else { return false }
        guard AXIsProcessTrusted() else { say("Allow WhatsApp Touch Bar in System Settings › Accessibility"); return false }
        return true
    }

    private func run(behind: Bool = false, _ work: @escaping () -> String?) {
        guard allowed(behind: behind) else { return }
        WhatsApp.queue.async { [weak self] in
            if let problem = work() { DispatchQueue.main.async { self?.say(problem) } }
        }
    }

    private func choose(_ ids: [String], in menu: String, fail: String) { run { WhatsApp.choose(ids, in: menu) ? nil : fail } }

    private func take(_ i: Int) {
        let reply = ideas[i]
        put(reply)
        guard sources.indices.contains(i) else { Habits.shared.tapped(reply); return }
        if sources[i] == .list { Habits.shared.tapped(Replies.matching(reply) ?? reply) }
        if !chose { chose = true; Habits.shared.count(sources[i] == .list ? .listTaken : .groqTaken) }
    }

    /// A reply idea goes in the message box, for you to send or change.
    private func put(_ text: String) { run { WhatsApp.replaceDraft(with: text) ? nil : "Open a chat first" } }

    private func accept(_ word: String) {
        let seen = draft
        run {
            guard WhatsApp.focusComposer(), WhatsApp.draft() == seen, WhatsApp.cursorAtEnd() else { return nil }     // you typed on
            let partial = Words.partial(seen)
            if word.hasPrefix(partial) { WhatsApp.type(word.dropFirst(partial.count) + " ") } else {
                for _ in partial { WhatsApp.key(51) }
                WhatsApp.type(word + " ")
            }
            return nil
        }
    }

    private func send() { run { WhatsApp.send() ? nil : "Couldn't send" } }

    // MARK: where you can only read

    private func toggleReading() {
        if reader.isReading { reader.stop(); return }
        guard let text = announcement?.text else { say("No written message in view"); return }
        read.show("Stop", "stop.fill", on: true)
        reader.start(text)
    }

    private func shorten() {
        guard let message = announcement, let text = message.text else { say("No written message in view"); return }
        panel = .summing
        layOut()
        Task { @MainActor [weak self] in
            let line = await Summary.make(text)
            guard let self, self.announcement == message, self.panel == .summing else { return }
            self.summary.stringValue = line
            self.panel = .summary
            self.layOut()
        }
    }

    private func silence(_ id: String, _ title: String) {
        panel = .none
        guard allowed() else { return }
        WhatsApp.queue.async { [weak self] in
            let ok = WhatsApp.choose([id], in: "Chat")
            DispatchQueue.main.async { self?.say(ok ? "Muted: \(title.lowercased())" : "Couldn't mute. It may be muted already") }
        }
    }

    // MARK: fixing the draft

    /// With a // note in the draft there is nothing to choose.
    private func tapFix() {
        if Fixer.split(draft).note.isEmpty { choosing = true; layOut() } else { fix(note: "") }
    }

    private func fix(note: String) {
        guard allowed(), !working else { return }
        choosing = false; working = true
        magic.start(Fixer.split(draft).text)
        layOut()
        WhatsApp.queue.async { [weak self] in
            let before = WhatsApp.draft() ?? ""
            let (text, own) = Fixer.split(before)
            DispatchQueue.global(qos: .userInitiated).async {
                let after = text.isEmpty ? nil : Fixer.rewrite(text, note: [note, own].filter { !$0.isEmpty }.joined(separator: " "))
                WhatsApp.queue.async {
                    var problem: String?
                    if after == nil { problem = "Claude didn't answer. Your draft is unchanged" }
                    else if !WhatsApp.isFront || WhatsApp.draft() != before { problem = "Your draft changed, so I left it alone" }
                    else if !WhatsApp.replaceDraft(with: after!) { problem = "Couldn't change the draft" }
                    DispatchQueue.main.async {
                        guard let self else { return }
                        func done() { self.working = false; self.magic.stop() }
                        if let problem { done(); self.say(problem, for: 3); return }
                        self.fixed = (before, after!); self.draft = after!
                        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { done(); self.layOut(); return }
                        self.magic.finish(after!, was: text)
                        DispatchQueue.main.asyncAfter(deadline: .now() + Magic.ending) { done(); self.layOut() }
                    }
                }
            }
        }
    }

    private func undoFix() {
        guard let f = fixed else { return }
        run { WhatsApp.draft() == f.after && WhatsApp.replaceDraft(with: f.before) ? nil : "Couldn't undo" }
    }

    // MARK: trying the look

    func preview(_ name: String) {
        switch name {
        case "writing": draft = "x"; label(wordKeys, ["tomorrow", "today", "tonight"])
        case "styles": draft = "x"; choosing = true
        case "thinking": thinking = true
        case "replies":
            thinking = true; label(ideaKeys, [])
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [self] in
                thinking = false; ideas = Array(Replies.instant(for: "happy birthday")!.prefix(3)); label(ideaKeys, ideas); layOut()
            }
        case "ask": ask.isHidden = false; ideas = ["Thik hai", "Tu hi bata", "Kuch bhi chalega"]; label(ideaKeys, ideas)
        case "askonly": ask.isHidden = false; label(ideaKeys, [])
        case "readonly": readOnly = true
        case "muting": readOnly = true; panel = .muting
        case "summary": readOnly = true; panel = .summary; summary.stringValue = "Lab exam moved to Friday 10 am, room 204. Bring your record book"
        case "fixing": draft = "x"; working = true; magic.start("bro i was thinking we should do the goa trip in january only")
        case "finish", "finishlong":
            let more = name == "finish" ? "" : " and please tell to everyone in the group also because they are asking me since morning about the hotel and the train tickets"
            let old = "bro i was thinking that we should go to goa in january only, what you say" + more
            let new = "bro i was thinking we should go to goa in january only, what do you say" + more.replacingOccurrences(of: "tell to", with: "tell")
            draft = "x"; working = true
            magic.start(old)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [self] in
                magic.finish(new, was: old)
                DispatchQueue.main.asyncAfter(deadline: .now() + Magic.ending) { [self] in working = false; magic.stop(); fixed = ("", "x"); layOut() }
            }
        case "fixed": draft = "x"; fixed = ("", "x")
        case "call": call = .init(cameraOff: true)
        case "muted": update(Look(call: .init(muted: true, cameraOff: true)))
        case "reading": readOnly = true; read.show("Stop", "stop.fill", on: true)
        case "deleting": question = .init(forEveryone: true)
        case "ringing": ring("Asha Rao, voice call")
        default: ideas = Array(Replies.instant(for: "happy birthday")!.prefix(3)); label(ideaKeys, ideas)
        }
        layOut()
    }
}
