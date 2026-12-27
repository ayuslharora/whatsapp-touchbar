import AppKit

/// The app's one window: your Groq keys, the switch for the AI button, and how the two kinds of reply are doing.
final class Settings: NSObject, NSWindowDelegate {
    var onClose: () -> Void = {}
    private var window: NSWindow?
    private let rows = NSStackView(), field = NSSecureTextField(), note = NSTextField(wrappingLabelWithString: "")
    private let toggle = NSSwitch(), score = NSTextField(wrappingLabelWithString: "")
    private var state: [String: String] = [:]

    /// Keys in whatever was pasted: one or several, split by spaces, commas or lines.
    static func keys(in text: String) -> [String] {
        text.components(separatedBy: CharacterSet.whitespacesAndNewlines.union(.init(charactersIn: ",;\"'"))).filter { $0.hasPrefix("gsk_") && $0.count >= 20 }
    }

    func show() {
        if window == nil { build() }
        refresh()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        for k in Groq.saved { test(k) }
    }

    private func build() {
        Settings.addEditMenu()
        func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight = .regular, dim: Bool = false) -> NSTextField {
            let t = NSTextField(wrappingLabelWithString: s)
            t.font = .systemFont(ofSize: size, weight: weight)
            if dim { t.textColor = .secondaryLabelColor }
            t.widthAnchor.constraint(equalToConstant: 440).isActive = true
            return t
        }
        for t in [note, score] { t.font = .systemFont(ofSize: 12); t.textColor = .secondaryLabelColor; t.widthAnchor.constraint(equalToConstant: 440).isActive = true }
        toggle.target = self; toggle.action = #selector(flip)
        toggle.setAccessibilityLabel("AI for replies and Short version")
        let title = NSTextField(labelWithString: "AI for replies and Short version"); title.font = .systemFont(ofSize: 14, weight: .semibold)
        let head = NSStackView(views: [title, NSView(), toggle]); head.widthAnchor.constraint(equalToConstant: 440).isActive = true

        rows.orientation = .vertical; rows.alignment = .leading; rows.spacing = 6
        field.placeholderString = "Paste one or more keys"
        field.target = self; field.action = #selector(add)
        field.widthAnchor.constraint(equalToConstant: 285).isActive = true
        let adder = NSButton(title: "Add", target: self, action: #selector(add)), get = NSButton(title: "Get a key", target: self, action: #selector(getKey))
        let entry = NSStackView(views: [field, adder, get])

        let all = NSStackView(views: [
            head,
            text("This adds an AI button beside Yes, No and I see in one-to-one chats. Only when you tap it, the last 6 messages go to Groq, without the sender's name. In groups where only admins can write, tapping Short version sends that one announcement. Links, long numbers and messages about passwords are left out.", 12, dim: true),
            text("Groq keys", 14, .semibold), rows, entry, note,
            text("Tried from the top. If one reaches its limit, the next is used. Groq sets its limits per account, so extra keys from the same account may not add more. Fix uses these keys too.", 12, dim: true),
            text("Which AI replies you choose", 14, .semibold), score])
        all.orientation = .vertical; all.alignment = .leading; all.spacing = 10
        all.setCustomSpacing(22, after: all.arrangedSubviews[1]); all.setCustomSpacing(22, after: all.arrangedSubviews[6])
        all.edgeInsets = NSEdgeInsets(top: 20, left: 24, bottom: 22, right: 24)
        let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "WhatsApp Touch Bar"; w.contentView = all; w.isReleasedWhenClosed = false; w.delegate = self
        w.setContentSize(all.fittingSize); w.center()
        window = w
    }

    private func refresh() {
        let keys = Groq.saved
        toggle.state = SmartReplies.isOn && !keys.isEmpty ? .on : .off
        toggle.isEnabled = !keys.isEmpty
        rows.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (i, k) in keys.enumerated() {
            let name = NSTextField(labelWithString: "\(i + 1).  ••••\(k.suffix(4))"); name.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
            name.widthAnchor.constraint(equalToConstant: 120).isActive = true
            let how = NSTextField(labelWithString: state[k] ?? "Checking"); how.textColor = .secondaryLabelColor; how.font = .systemFont(ofSize: 12)
            how.widthAnchor.constraint(equalToConstant: 232).isActive = true
            let gone = NSButton(title: "Remove", target: self, action: #selector(remove)); gone.tag = i; gone.controlSize = .small
            gone.setAccessibilityLabel("Remove key \(i + 1)")
            rows.addArrangedSubview(NSStackView(views: [name, how, gone]))
        }
        if keys.isEmpty { rows.addArrangedSubview(NSTextField(labelWithString: "No keys yet")) }
        note.isHidden = note.stringValue.isEmpty
        let h = Habits.shared
        func line(_ name: String, _ taken: Habits.Choice, _ shown: Habits.Choice) -> String {
            let s = h.counted(shown), t = h.counted(taken)
            return "\(name): \(t) chosen of \(s) shown" + (s > 0 ? " (\(t * 100 / s)%)" : "")
        }
        score.stringValue = [line("From the list", .listTaken, .listShown), line("Written by Groq", .groqTaken, .groqShown), "You wrote your own: \(h.counted(.own))"].joined(separator: "\n")
        if let w = window, let v = w.contentView { v.layoutSubtreeIfNeeded(); w.setContentSize(v.fittingSize) }
    }

    private func test(_ key: String) {
        Task { @MainActor [weak self] in
            let ok = await Groq.accepts(key)
            self?.state[key] = ok == true ? "Works" : ok == false ? "Not accepted by Groq" : "Couldn't check right now"
            self?.refresh()
        }
    }

    @objc private func flip() { SmartReplies.isOn = toggle.state == .on }
    @objc private func getKey() { NSWorkspace.shared.open(URL(string: "https://console.groq.com/keys")!) }

    @objc private func add() {
        let new = Settings.keys(in: field.stringValue)
        guard !field.stringValue.isEmpty else { return }
        guard !new.isEmpty else { note.stringValue = "That isn't a Groq key. They start with gsk_"; refresh(); return }
        note.stringValue = Groq.save(add: new) ? "" : "Couldn't save the key"
        field.stringValue = ""
        refresh(); new.forEach(test)
    }

    @objc private func remove(_ b: NSButton) {
        let keys = Groq.saved
        guard keys.indices.contains(b.tag) else { return }
        note.stringValue = Groq.save(remove: keys[b.tag]) ? "" : "Couldn't remove the key"
        if Groq.saved.isEmpty { SmartReplies.isOn = false }
        refresh()
    }

    func windowWillClose(_ n: Notification) { field.stringValue = ""; onClose() }

    /// Without a menu, Command-V does nothing in an app like this one.
    private static func addEditMenu() {
        let main = NSMenu(), item = NSMenuItem(), edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        item.submenu = edit; main.addItem(item)
        NSApp.mainMenu = main
    }
}
