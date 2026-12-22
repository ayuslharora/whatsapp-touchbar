import AppKit

final class Pill: NSButton {
    private let handler: () -> Void
    init(_ title: String, symbol: String? = nil, tint: NSColor? = nil, width: CGFloat? = nil, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(frame: .zero)
        bezelStyle = .rounded; imageHugsTitle = true
        bezelColor = tint ?? NSColor(white: 0.22, alpha: 1)
        target = self; action = #selector(fire)
        lineBreakMode = .byTruncatingTail
        if let width { widthAnchor.constraint(equalToConstant: width).isActive = true }
        show(title, symbol)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { handler() }

    func show(_ title: String, _ symbol: String?) {
        attributedTitle = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.white])
        image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: title) }?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .medium).applying(.init(paletteColors: [.white])))
        imagePosition = image == nil ? .noImage : title.isEmpty ? .imageOnly : .imageLeading
    }
}

/// Message box empty: delete · three reply ideas.
/// Writing: Fix · three words · Send.   After Fix: the styles.   After a rewrite: Undo · Change it · Send.
/// Where only admins can write: Read aloud · Short version · Mute.
/// When a call comes in, whichever app is in front: Decline · Accept.
/// In a call: Mute · Camera · Share · End.
final class Bar: NSObject, NSTouchBarDelegate {
    enum Mode: Equatable { case readOnly, muting, summing, summary, empty, thinking, writing, styles, fixing, fixed, notice, ringing, call }

    private static let green = NSColor(red: 0.07, green: 0.55, blue: 0.33, alpha: 1)
    private static let red = NSColor(red: 0.80, green: 0.18, blue: 0.16, alpha: 1)
    private static let layouts: [Mode: [String]] = [
        .readOnly: ["read", "short", "flex", "quiet"],
        .muting: ["quiet8", "quietWeek", "quietAlways", "flex", "quietBack"],
        .summing: ["summing"],
        .summary: ["summary", "flex", "summaryBack"],
        .empty: ["delete", "flex", "ideas"],
        .thinking: ["delete", "flex", "thinking"],
        .writing: ["fix", "flex", "words", "flex", "send"],
        .styles: Fixer.styles.map(\.name) + ["flex", "back"],
        .fixed: ["undoFix", "again", "flex", "sendFixed"],
        .fixing: ["magic"],
        .notice: ["notice"],
        .ringing: ["incoming", "flex", "decline", "answer"],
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
    private let incoming = NSTextField(labelWithString: "WhatsApp call")
    private var draft = ""
    private var choosing = false
    private var fixed: (before: String, after: String)?
    private var working = false                     // Claude is busy
    private var noticeWork: DispatchWorkItem?
    private var ideas: [String] = Bar.usual, ideasFor: String?
    private var words: [String] = [], wordsFor = ""
    private var mode = Mode.empty
    static let usual = Replies.usual

    override init() {
        super.init()
        func menu(_ title: String, _ symbol: String, _ ids: [String], _ place: String, width: CGFloat, tint: NSColor? = nil, fail: String) -> Pill {
            let p = Pill(title, symbol: symbol, tint: tint, width: width) { [unowned self] in choose(ids, in: place, fail: fail) }
            return p
        }
        func row(_ keys: [Pill], width: CGFloat) -> NSStackView {
            let r = NSStackView(views: keys)
            r.spacing = 8; r.distribution = .fillEqually
            r.widthAnchor.constraint(equalToConstant: width).isActive = true
            return r
        }
        ideaKeys = (0..<3).map { i in Pill("") { [unowned self] in if ideas.indices.contains(i) { put(ideas[i]) } } }
        wordKeys = (0..<3).map { i in Pill("") { [unowned self] in if words.indices.contains(i) { accept(words[i]) } } }
        views["ideas"] = row(ideaKeys, width: 570)
        views["words"] = row(wordKeys, width: 430)

        views["delete"] = Pill("", symbol: "trash.fill", width: 44) { [unowned self] in run { WhatsApp.openDeleteChoice() } }

        views["fix"] = Pill("Fix", symbol: "sparkles", width: 84) { [unowned self] in tapFix() }
        views["send"] = Pill("", symbol: "paperplane.fill", tint: Bar.green, width: 64) { [unowned self] in send() }
        views["sendFixed"] = Pill("Send", symbol: "paperplane.fill", tint: Bar.green, width: 100) { [unowned self] in send() }
        for s in Fixer.styles { views[s.name] = Pill(s.name, tint: s.note.isEmpty ? Bar.green : nil, width: 98) { [unowned self] in fix(note: s.note) } }
        views["back"] = Pill("", symbol: "xmark", width: 48) { [unowned self] in choosing = false; layOut() }
        views["undoFix"] = Pill("Undo", symbol: "arrow.uturn.backward", width: 110) { [unowned self] in undoFix() }
        views["again"] = Pill("Change it", symbol: "sparkles", width: 124) { [unowned self] in fixed = nil; choosing = true; layOut() }

        let gone = "Not available right now"
        mute = Pill("Mute", symbol: "mic.fill", width: 108) { [unowned self] in run { WhatsApp.toggleMic() ? nil : gone } }
        camera = Pill("Camera on", symbol: "video.fill", width: 134) { [unowned self] in run { WhatsApp.toggleCamera() ? nil : gone } }
        views["incoming"] = incoming
        views["decline"] = Pill("Decline", symbol: "phone.down.fill", tint: Bar.red, width: 150) { [unowned self] in answer(.decline) }
        views["answer"] = Pill("Accept", symbol: "phone.fill", tint: Bar.green, width: 150) { [unowned self] in answer(.accept) }
        share = menu("Share", "rectangle.on.rectangle", ["start_screen_sharing", "stop_screen_sharing"], "Call", width: 96, fail: gone)
        views["mute"] = mute; views["camera"] = camera; views["share"] = share
        views["end"] = menu("End", "phone.down.fill", ["end_call"], "Call", width: 96, tint: Bar.red, fail: gone)
        read = Pill("Read aloud", symbol: "speaker.wave.2.fill", tint: Bar.green, width: 140) { [unowned self] in toggleReading() }
        reader.onEnd = { [unowned self] in read.show("Read aloud", "speaker.wave.2.fill") }
        views["read"] = read
        views["short"] = Pill("Short version", symbol: "text.alignleft", width: 150) { [unowned self] in shorten() }
        views["quiet"] = Pill("Mute", symbol: "bell.slash.fill", width: 100) { [unowned self] in panel = .muting; layOut() }
        for (name, title, id) in [("quiet8", "8 hours", "8_hours"), ("quietWeek", "1 week", "1_week"), ("quietAlways", "Always", "always")] {
            views[name] = Pill(title, width: 110) { [unowned self] in silence(id, title) }
        }
        for name in ["quietBack", "summaryBack"] { views[name] = Pill("", symbol: "xmark", width: 48) { [unowned self] in panel = .none; layOut() } }
        views["summing"] = summing; views["summary"] = summary
        for l in [notice, summary, incoming] {
            l.font = .systemFont(ofSize: 14, weight: .medium); l.textColor = .white; l.lineBreakMode = .byTruncatingTail
            l.widthAnchor.constraint(lessThanOrEqualToConstant: l === summary ? 590 : 640).isActive = true
        }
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
        let now: Mode = noticeWork != nil ? .notice : ringingSince != nil ? .ringing : working ? .fixing : call != nil ? .call
            : readOnly ? [.none: .readOnly, .muting: .muting, .summing: .summing, .summary: .summary][panel]!
            : draft.isEmpty ? (thinking ? .thinking : .empty) : choosing ? .styles : fixed != nil ? .fixed : .writing
        guard now != mode else { return }
        mode = now
        if now == .summing { summing.start("Finding the main point") } else { summing.stop() }
        if now == .thinking { pondering.start("Thinking of a reply") } else { pondering.stop() }
        touchBar.defaultItemIdentifiers = Bar.ids(Bar.layouts[now]!)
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

    struct Look { var call: WhatsApp.Call?; var draft: String?; var recent: [Message] = []; var atEnd = true; var readOnly = false }

    func update(_ now: Look) {
        if now.call != call {
            call = now.call
            if let c = now.call {
                mute.show(c.muted ? "Unmute" : "Mute", c.muted ? "mic.slash.fill" : "mic.fill")
                camera.show(c.cameraOff ? "Camera on" : "Camera off", c.cameraOff ? "video.fill" : "video.slash.fill")
                share.show(c.sharing ? "Stop" : "Share", "rectangle.on.rectangle")
            }
        }
        // The newest message with words in it. A new one closes what was open for the old one.
        let newest = now.recent.last { $0.text != nil && !$0.isNote }
        if now.readOnly != readOnly || newest != announcement {
            readOnly = now.readOnly; announcement = newest; panel = .none; reader.stop()
        }
        if readOnly { draft = ""; fixed = nil; choosing = false; thinking = false; ideasFor = nil; layOut(); return }
        draft = now.draft ?? ""
        if draft.isEmpty { choosing = false }
        if let f = fixed, f.after != draft { fixed = nil }
        suggestWords(atEnd: now.atEnd)
        suggestReplies(now.recent)
        layOut()
    }

    /// A call is ringing, or has stopped ringing.
    func ring(_ on: Bool) {
        guard on != (ringingSince != nil) else { return }
        ringingSince = on ? Date() : nil
        layOut()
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
        guard key != ideasFor else { return }
        ideasFor = key
        thinking = false
        func show(_ r: [String]) { ideas = r; label(ideaKeys, r) }
        guard let last, !last.mine, !last.deleted, !last.isNote else { show(Bar.usual); return }
        if let r = Replies.instant(for: last.text) { show(r); return }
        show([])
        thinking = true         // say so, rather than show a guess that then changes
        Task { @MainActor [weak self] in
            let r = await Replies.fromMac(recent)
            guard let self, self.ideasFor == key else { return }
            self.thinking = false
            self.ideas = r; self.label(self.ideaKeys, r)
            self.layOut()
        }
    }

    func leave() { choosing = false; panel = .none; reader.stop(); layOut() }

    // MARK: taps. Each checks again that WhatsApp is in front.

    /// Everything but answering a call needs WhatsApp in front, so nothing is typed or pressed behind your back.
    private func allowed(behind: Bool = false) -> Bool {
        guard behind || WhatsApp.isFront else { return false }
        guard AXIsProcessTrusted() else { say("Allow WhatsAppTouchBar in System Settings › Accessibility"); return false }
        return true
    }

    private func run(behind: Bool = false, _ work: @escaping () -> String?) {
        guard allowed(behind: behind) else { return }
        WhatsApp.queue.async { [weak self] in
            if let problem = work() { DispatchQueue.main.async { self?.say(problem) } }
        }
    }

    private func choose(_ ids: [String], in menu: String, fail: String) { run { WhatsApp.choose(ids, in: menu) ? nil : fail } }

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
        read.show("Stop", "stop.fill")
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
                        self.working = false; self.magic.stop()
                        if let problem { self.say(problem, for: 3) } else { self.fixed = (before, after!); self.draft = after!; self.layOut() }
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
        case "readonly": readOnly = true
        case "muting": readOnly = true; panel = .muting
        case "summary": readOnly = true; panel = .summary; summary.stringValue = "Lab exam moved to Friday 10 am, room 204. Bring your record book"
        case "fixing": draft = "x"; working = true; magic.start("bro i was thinking we should do the goa trip in january only")
        case "fixed": draft = "x"; fixed = ("", "x")
        case "call": call = .init(cameraOff: true)
        case "ringing": ringingSince = Date()
        default: ideas = Replies.instant(for: "happy birthday")!; label(ideaKeys, ideas)
        }
        layOut()
    }
}
