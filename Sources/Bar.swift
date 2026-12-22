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
/// In a call: Mute · Camera · Share · Hand · End.
final class Bar: NSObject, NSTouchBarDelegate {
    enum Mode: Equatable { case empty, thinking, writing, styles, fixing, fixed, notice, call }

    private static let green = NSColor(red: 0.07, green: 0.55, blue: 0.33, alpha: 1)
    private static let red = NSColor(red: 0.80, green: 0.18, blue: 0.16, alpha: 1)
    private static let layouts: [Mode: [String]] = [
        .empty: ["delete", "flex", "ideas"],
        .thinking: ["delete", "flex", "thinking"],
        .writing: ["fix", "flex", "words", "flex", "send"],
        .styles: Fixer.styles.map(\.name) + ["flex", "back"],
        .fixed: ["undoFix", "again", "flex", "sendFixed"],
        .fixing: ["magic"],
        .notice: ["notice"],
        .call: ["mute", "camera", "share", "hand", "flex", "end"],
    ]

    private var views: [String: NSView] = [:]
    private let magic = Magic(.fixing, width: 640), pondering = Magic(.thinking, width: 570)
    private var thinking = false                    // the Mac's AI is busy with reply ideas
    private var ideaKeys: [Pill] = [], wordKeys: [Pill] = []
    private let notice = NSTextField(labelWithString: "")
    private var mute: Pill!, camera: Pill!, share: Pill!

    // What is going on. Main thread only.
    private var call: WhatsApp.Call?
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
        mute = menu("Mute", "mic.fill", ["mute_microphone", "unmute_microphone"], "Call", width: 108, fail: gone)
        camera = menu("Camera", "video.fill", ["turn_off_camera", "turn_on_camera"], "Call", width: 112, fail: gone)
        share = menu("Share", "rectangle.on.rectangle", ["start_screen_sharing", "stop_screen_sharing"], "Call", width: 96, fail: gone)
        views["mute"] = mute; views["camera"] = camera; views["share"] = share
        views["hand"] = menu("Hand", "hand.raised.fill", ["raise_hand", "lower_hand"], "Call", width: 92, fail: gone)
        views["end"] = menu("End", "phone.down.fill", ["end_call"], "Call", width: 96, tint: Bar.red, fail: gone)
        for l in [notice] {
            l.font = .systemFont(ofSize: 14, weight: .medium); l.textColor = .white; l.lineBreakMode = .byTruncatingTail
            l.widthAnchor.constraint(lessThanOrEqualToConstant: 640).isActive = true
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
        let now: Mode = noticeWork != nil ? .notice : working ? .fixing : call != nil ? .call
            : draft.isEmpty ? (thinking ? .thinking : .empty) : choosing ? .styles : fixed != nil ? .fixed : .writing
        guard now != mode else { return }
        mode = now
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

    struct Look { var call: WhatsApp.Call?; var draft: String?; var recent: [Message] = []; var atEnd = true }

    func update(_ now: Look) {
        if now.call != call {
            call = now.call
            if let c = now.call {
                mute.show(c.muted ? "Unmute" : "Mute", c.muted ? "mic.slash.fill" : "mic.fill")
                camera.show("Camera", c.cameraOff ? "video.slash.fill" : "video.fill")
                share.show(c.sharing ? "Stop" : "Share", "rectangle.on.rectangle")
            }
        }
        draft = now.draft ?? ""
        if draft.isEmpty { choosing = false }
        if let f = fixed, f.after != draft { fixed = nil }
        suggestWords(atEnd: now.atEnd)
        suggestReplies(now.recent)
        layOut()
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

    func leave() { choosing = false; layOut() }

    // MARK: taps. Each checks again that WhatsApp is in front.

    private func allowed() -> Bool {
        guard WhatsApp.isFront else { return false }
        guard AXIsProcessTrusted() else { say("Allow WhatsAppTouchBar in System Settings › Accessibility"); return false }
        return true
    }

    private func run(_ work: @escaping () -> String?) {
        guard allowed() else { return }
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
        case "fixing": draft = "x"; working = true; magic.start("bro i was thinking we should do the goa trip in january only")
        case "fixed": draft = "x"; fixed = ("", "x")
        case "call": call = .init()
        default: ideas = Replies.instant(for: "happy birthday")!; label(ideaKeys, ideas)
        }
        layOut()
    }
}
