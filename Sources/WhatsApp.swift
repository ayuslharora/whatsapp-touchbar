import AppKit

/// Works WhatsApp through its menus and window. Message text stays in memory and is never saved or logged.
/// Every call may block for a moment, so use `queue`, not the main thread.
enum WhatsApp {
    static let id = "net.whatsapp.WhatsApp"
    static let queue = DispatchQueue(label: "whatsapp")

    static var app: NSRunningApplication? { NSRunningApplication.runningApplications(withBundleIdentifier: id).first { !$0.isTerminated } }
    static var isFront: Bool { NSWorkspace.shared.frontmostApplication?.bundleIdentifier == id }

    struct Command { let id: String; let enabled: Bool; let element: AXUIElement }

    private static func get(_ e: AXUIElement, _ name: String) -> AnyObject? {
        var v: AnyObject?
        return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
    }
    private static func children(_ e: AXUIElement) -> [AXUIElement] { get(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
    /// WhatsApp puts invisible direction marks in its menu names.
    private static func clean(_ s: Any?) -> String { (s as? String ?? "").replacingOccurrences(of: "\u{200E}", with: "") }

    private static func root() -> AXUIElement? {
        guard let pid = app?.processIdentifier else { return nil }
        let e = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(e, 1)
        return e
    }

    /// The commands in one menu ("Chat", "Call", "View").
    static func commands(in menu: String) -> [Command] {
        guard let root = root(), let bar = get(root, kAXMenuBarAttribute) else { return [] }
        guard let item = children(bar as! AXUIElement).first(where: { clean(get($0, kAXTitleAttribute)) == menu }),
              let list = children(item).first else { return [] }
        return children(list).map {
            Command(id: clean(get($0, kAXIdentifierAttribute)), enabled: get($0, kAXEnabledAttribute) as? Bool ?? false, element: $0)
        }
    }

    /// Chooses the first enabled command with one of these ids.
    static func choose(_ ids: [String], in menu: String) -> Bool {
        guard let c = commands(in: menu).first(where: { ids.contains($0.id) && $0.enabled }) else { return false }
        return AXUIElementPerformAction(c.element, kAXPressAction as CFString) == .success
    }

    // MARK: the window

    static func text(_ e: AXUIElement, _ name: String) -> String { clean(get(e, name)) }
    static func press(_ e: AXUIElement) -> Bool { AXUIElementPerformAction(e, kAXPressAction as CFString) == .success }

    /// Everything on screen, top down, leaving out the list of chats.
    static func search(_ e: AXUIElement? = nil, depth: Int = 0, where match: (AXUIElement) -> Bool) -> AXUIElement? {
        guard depth < 30, let e = e ?? root() else { return nil }
        if depth > 0, match(e) { return e }
        let role = text(e, kAXRoleAttribute)
        if role == kAXMenuBarRole || ["ChatListView_TableView", "WAMessageBubbleTableViewCell"].contains(text(e, kAXIdentifierAttribute)) { return nil }
        for c in children(e) { if let hit = search(c, depth: depth + 1, where: match) { return hit } }
        return nil
    }

    private static var cache: [String: AXUIElement] = [:]       // only touched on `queue`

    private static func find(_ id: String) -> AXUIElement? {
        if let e = cache[id], text(e, kAXIdentifierAttribute) == id, isOnScreen(e) { return e }
        cache[id] = search { text($0, kAXIdentifierAttribute) == id }
        return cache[id]
    }

    /// An element kept from the last chat still answers after WhatsApp has removed it, so follow it up to its
    /// window and check that every parent still counts it as a child.
    static func isOnScreen(_ e: AXUIElement) -> Bool {
        var child = e
        for _ in 0..<30 {
            guard let up = get(child, kAXParentAttribute) else { return false }
            let parent = up as! AXUIElement
            guard children(parent).contains(where: { CFEqual($0, child) }) else { return false }
            if text(parent, kAXRoleAttribute) == kAXWindowRole { return true }
            child = parent
        }
        return false
    }

    private static var composer: AXUIElement? {
        find("ChatBar_ComposerTextView").flatMap { get($0, kAXEnabledAttribute) as? Bool == false ? nil : $0 }
    }

    struct Bubble { let message: Message; let element: AXUIElement }

    /// The messages on screen in the open chat, oldest first.
    static func bubbles() -> [Bubble] {
        guard let table = find("ChatMessagesTableView") else { return [] }
        return children(table).filter { text($0, kAXIdentifierAttribute) == "WAMessageBubbleTableViewCell" }
            .map { Bubble(message: Message(text($0, kAXDescriptionAttribute)), element: $0) }
    }

    /// A chat is open but has no message box: only admins can write there. Picking messages to delete also
    /// hides the box, so that doesn't count.
    static func isReadOnly() -> Bool {
        composer == nil && !bubbles().isEmpty && find("Toolbar_SelectedMessageCount") == nil
    }

    /// What is in the message box. Nil when no chat is open.
    static func draft() -> String? { composer.map { get($0, kAXValueAttribute) as? String ?? "" } }

    private static func selection(_ e: AXUIElement) -> CFRange? {
        guard let v = get(e, kAXSelectedTextRangeAttribute) else { return nil }
        var r = CFRange(); return AXValueGetValue(v as! AXValue, .cfRange, &r) ? r : nil
    }

    /// Where the cursor is in the draft. Nil while text is selected.
    static func cursor() -> Words.Place? {
        guard let e = composer else { return nil }
        let text = get(e, kAXValueAttribute) as? String ?? ""
        guard let r = selection(e) else { return Words.Place(before: text, after: "") }
        return r.length == 0 ? Words.Place(text, at: r.location) : nil
    }

    /// Puts the cursor in the message box. False if it can't be sure that keys will land there.
    static func focusComposer() -> Bool {
        guard isFront, let e = composer else { return false }
        func focused() -> Bool { get(e, kAXFocusedAttribute) as? Bool ?? false }
        if !focused() {
            AXUIElementSetAttributeValue(e, kAXFocusedAttribute as CFString, kCFBooleanTrue)
            usleep(120_000)
            if !focused() { _ = press(e); usleep(150_000) }
        }
        return focused() && isFront
    }

    /// Swaps the whole draft. True once the message box really holds the new text.
    static func replaceDraft(with new: String) -> Bool {
        guard focusComposer(), let e = composer, let old = draft() else { return false }
        let all = (old as NSString).length
        if all > 0 {
            var r = CFRange(location: 0, length: all)
            AXUIElementSetAttributeValue(e, kAXSelectedTextRangeAttribute as CFString, AXValueCreate(.cfRange, &r)!)
            usleep(80_000)
            if selection(e)?.length != all { key(0, flags: .maskCommand); usleep(120_000) }     // Command-A
            guard selection(e)?.length == all, isFront else { return false }
        }
        type(new)
        for _ in 0..<15 { usleep(100_000); if draft() == new { return true } }
        return false
    }

    struct Call: Equatable { var muted = false, cameraOff = false, sharing = false }

    /// Windows other than the one with your chats: a call has its own.
    private static func callWindows() -> [AXUIElement] {
        guard let root = root() else { return [] }
        let all = get(root, kAXWindowsAttribute) as? [AXUIElement] ?? []
        chatWindows.removeAll { old in !all.contains { CFEqual($0, old) } }
        return all.filter { w in
            if chatWindows.contains(where: { CFEqual($0, w) }) { return false }
            guard search(w, where: { text($0, kAXIdentifierAttribute).hasPrefix("SidebarButton_") }) != nil else { return true }
            chatWindows.append(w)
            return false
        }
    }
    private static var chatWindows: [AXUIElement] = []          // only touched on `queue`

    /// A button in the call window, by the names it can have.
    private static func callButton(_ names: Set<String>) -> AXUIElement? {
        for w in callWindows() {
            if let b = search(w, where: { text($0, kAXRoleAttribute) == kAXButtonRole && names.contains(name(of: $0)) }) { return b }
        }
        return nil
    }
    private static func name(of e: AXUIElement) -> String {
        let label = text(e, kAXDescriptionAttribute)
        return (label.isEmpty ? text(e, kAXTitleAttribute) : label).lowercased()
    }

    /// WhatsApp's menu only ever says "Turn Off Camera", so the camera is worked from the call window.
    /// In a voice call its button is called "video call".
    static let cameraOff: Set<String> = ["video call", "camera off", "turn on camera"], cameraOn: Set<String> = ["camera on", "turn off camera"]
    static let micOff: Set<String> = ["mute on", "turn on mic"], micOn: Set<String> = ["mute off", "turn off mic"]

    static func toggleCamera() -> Bool {
        if let b = callButton(cameraOff.union(cameraOn)) { return press(b) }
        return choose(["turn_off_camera", "turn_on_camera"], in: "Call")
    }
    static func toggleMic() -> Bool {
        if let b = callButton(micOff.union(micOn)) { return press(b) }
        return choose(["mute_microphone", "unmute_microphone"], in: "Call")
    }

    // MARK: who to delete a message for

    struct DeleteQuestion: Equatable { var forEveryone: Bool }

    /// The buttons of WhatsApp's "delete for me / for everyone" question that are on screen now.
    private static func deleteButtons() -> [String: AXUIElement] {
        var found: [String: AXUIElement] = [:]
        _ = search { e in
            let n = name(of: e)
            guard ["delete for me", "delete for everyone", "cancel"].contains(n) else { return false }
            // The question lies on top, so it comes last; a real button beats a plain label.
            if found[n] == nil || text(e, kAXRoleAttribute) == kAXButtonRole { found[n] = e }
            return false
        }
        return found
    }

    static func deleteQuestion() -> DeleteQuestion? {
        let b = deleteButtons()
        return b["delete for me"] == nil ? nil : DeleteQuestion(forEveryone: b["delete for everyone"] != nil)
    }

    /// Only ever called from For me, For everyone and Cancel. True when the question has gone away.
    static func answerDelete(_ choice: String) -> Bool {
        guard isFront, let me = deleteButtons()["delete for me"] else { return false }
        // The question is a popover without a Cancel of its own; pressing beside it closes it.
        let button = choice == "cancel" ? find("PopoverDismissRegion") : choice == "delete for me" ? me : deleteButtons()[choice]
        guard let button else { return false }
        _ = press(button)
        func isGone() -> Bool {
            for _ in 0..<10 { usleep(80_000); if deleteQuestion() == nil { return true } }
            return false
        }
        var gone = isGone()
        if !gone, choice == "cancel" { key(53); gone = isGone() }
        // After that the message is still ticked: leave that too, once WhatsApp shows its own Cancel again.
        if gone, choice == "cancel" {
            for _ in 0..<10 {
                if composer != nil { break }
                if find("Toolbar_DeleteButton") != nil, let c = deleteButtons()["cancel"] { _ = press(c) }
                usleep(150_000)
            }
        }
        return gone
    }

    // MARK: a call coming in

    enum Answer { case accept, decline }

    /// What a button on the ringing screen does. "End & accept" and "Accept video switch" are left alone on purpose.
    static func answer(id: String, name: String) -> Answer? {
        if ["CallUI_AcceptButton", "CallUI_JoinButton", "AcceptVoiceCallButton", "AcceptVideoCallButton"].contains(id) { return .accept }
        if ["CallUI_DeclineButton", "CallUI_IgnoreButton", "CallUI_Decline", "CallUI_Ignore"].contains(id) { return .decline }
        switch name.lowercased() {
        case "accept", "accept call", "answer", "answer call", "join", "join call": return .accept
        case "decline", "decline call", "ignore", "ignore call": return .decline
        default: return nil
        }
    }

    /// The two buttons of a ringing call, in WhatsApp's call window or on its notification. Nil unless both are there.
    private static func ringingButtons() -> (who: String, accept: () -> Bool, decline: () -> Bool)? {
        for w in callWindows() {
            var yes: AXUIElement?, no: AXUIElement?
            _ = search(w) { e in
                guard text(e, kAXRoleAttribute) == kAXButtonRole else { return false }
                switch answer(id: text(e, kAXIdentifierAttribute), name: name(of: e)) {
                case .accept?: yes = yes ?? e
                case .decline?: no = no ?? e
                case nil: break
                }
                return yes != nil && no != nil
            }
            if let yes, let no { return (caller(from: text(w, kAXTitleAttribute)), { press(yes) }, { press(no) }) }
        }
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui").first?.processIdentifier else { return nil }
        let center = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(center, 1)
        var found: (who: String, accept: () -> Bool, decline: () -> Bool)?
        for w in get(center, kAXWindowsAttribute) as? [AXUIElement] ?? [] {
            _ = search(w) { e in
                guard text(e, kAXSubroleAttribute).hasPrefix("AXNotificationCenter"), text(e, kAXDescriptionAttribute).hasPrefix("WhatsApp") else { return false }
                var list: CFArray?
                AXUIElementCopyActionNames(e, &list)
                // Looks like "Name:Accept\nTarget:0x0\nSelector:(null)".
                func action(_ kind: Answer) -> String? {
                    (list as? [String] ?? []).first { a in
                        guard a.hasPrefix("Name:"), let line = a.dropFirst(5).split(separator: "\n").first else { return false }
                        return answer(id: "", name: clean(String(line))) == kind
                    }
                }
                guard let yes = action(.accept), let no = action(.decline) else { return false }
                found = ("WhatsApp call", { AXUIElementPerformAction(e, yes as CFString) == .success }, { AXUIElementPerformAction(e, no as CFString) == .success })
                return true
            }
            if found != nil { return found }
        }
        return nil
    }

    /// Who is calling, or nil when nothing rings.
    static func ringing() -> String? { ringingButtons()?.who }

    /// The window is called "Asha Rao - WhatsApp voice call".
    static func caller(from title: String) -> String {
        let plain = title.filter { !$0.unicodeScalars.allSatisfy { $0.properties.generalCategory == .format } }
        for kind in ["voice", "video"] {
            for (end, says) in [(" - WhatsApp \(kind) call", "\(kind) call"), (" - group \(kind) call", "group \(kind) call")] where plain.hasSuffix(end) {
                let name = plain.dropLast(end.count).trimmingCharacters(in: .whitespaces)
                if !name.isEmpty { return "\(name), \(says)" }
            }
        }
        return "WhatsApp call"
    }

    /// Only ever called from the Accept and Decline buttons.
    static func answer(_ a: Answer) -> Bool {
        // Judge by whether it stops ringing: a press can report an error and still work, or the other way round.
        for attempt in 0..<2 {
            guard let b = ringingButtons() else { return attempt > 0 }
            if attempt == 1 { app?.activate(); usleep(400_000) }
            _ = a == .accept ? b.accept() : b.decline()
            for _ in 0..<8 { usleep(150_000); if ringing() == nil { return true } }
        }
        return false
    }

    /// The call you are in, or nil. "End Call" is only enabled during one.
    static func call() -> Call? {
        let c = commands(in: "Call")
        guard c.contains(where: { $0.id == "end_call" && $0.enabled }) else { return nil }
        func has(_ id: String) -> Bool { c.contains { $0.id == id } }
        // The call window knows better than the menu, when it can be read.
        var mic: Bool?, camera: Bool?
        for w in callWindows() {
            _ = search(w) { e in
                guard text(e, kAXRoleAttribute) == kAXButtonRole else { return false }
                let n = name(of: e)
                if cameraOff.contains(n) { camera = true } else if cameraOn.contains(n) { camera = false }
                if micOff.contains(n) { mic = true } else if micOn.contains(n) { mic = false }
                return mic != nil && camera != nil
            }
        }
        return Call(muted: mic ?? has("unmute_microphone"), cameraOff: camera ?? has("turn_on_camera"), sharing: has("stop_screen_sharing"))
    }

    // MARK: keys

    private static let source = CGEventSource(stateID: .hidSystemState)

    static func key(_ code: CGKeyCode, flags: CGEventFlags = [], text: String? = nil) {
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down)
            e?.flags = flags
            if let u = text.map({ Array($0.utf16) }) { e?.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u) }
            e?.post(tap: .cghidEventTap)
        }
    }

    /// Types text. A new line is Shift-Return, because Return alone would send.
    static func type(_ text: String) {
        for ch in text {
            if ch.isNewline { key(36, flags: .maskShift) } else if ch == " " { key(49) } else { key(0, text: String(ch)) }
            usleep(1500)
        }
    }

    /// Opens the choice WhatsApp shows when you hold its Send button ("Schedule message"). Nothing is sent.
    static func openSchedule() -> String? {
        guard isFront, let d = draft(), !d.isEmpty, let button = find("ChatBar_SendButton") else { return "Write a message first" }
        func isOpen(within seconds: Double) -> Bool {
            let end = Date().addingTimeInterval(seconds)
            repeat {
                if search(where: { name(of: $0) == "schedule message" }) != nil { return true }
                usleep(60_000)
            } while Date() < end
            return false
        }
        AXUIElementPerformAction(button, "AXShowMenu" as CFString)
        if isOpen(within: 0.6) { return nil }

        // Otherwise hold the real button with the pointer, if it is really there and not covered by something.
        guard let p = get(button, kAXPositionAttribute), let s = get(button, kAXSizeAttribute), isFront else { return "Couldn't open scheduling" }
        var origin = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(p as! AXValue, .cgPoint, &origin); AXValueGetValue(s as! AXValue, .cgSize, &size)
        let middle = CGPoint(x: origin.x + size.width / 2, y: origin.y + size.height / 2)
        var under: AXUIElement?
        AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(middle.x), Float(middle.y), &under)
        guard let under, text(under, kAXIdentifierAttribute) == "ChatBar_SendButton" else { return "Couldn't open scheduling" }
        let before = CGEvent(source: nil)?.location
        func mouse(_ type: CGEventType, _ at: CGPoint) {
            CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: at, mouseButton: .left)?.post(tap: .cghidEventTap)
        }
        mouse(.leftMouseDown, middle)
        let opened = isOpen(within: 1.5)
        // Letting go on the button could send the message, so always slide well off it first.
        for step in 1...6 { mouse(.leftMouseDragged, CGPoint(x: middle.x - CGFloat(step) * 40, y: middle.y)); usleep(12_000) }
        mouse(.leftMouseUp, CGPoint(x: middle.x - 240, y: middle.y))
        if let before { mouse(.mouseMoved, before) }
        return opened ? nil : "Couldn't open scheduling"
    }

    /// Only ever called from the Send button.
    static func send() -> Bool {
        guard let d = draft(), !d.isEmpty, focusComposer() else { return false }
        key(36); return true
    }

    // MARK: deleting

    /// Your newest message on screen.
    static func lastSent() -> Bubble? { bubbles().last { $0.message.mine && !$0.message.deleted } }

    /// Picks your newest message and opens WhatsApp's own question: delete for me, or for everyone?
    /// It stops there and never answers it. Returns what went wrong, or nil.
    static func openDeleteChoice() -> String? {
        if choose(["scrollChatToBottom"], in: "Chat") { usleep(400_000) }
        guard isFront, let bubble = lastSent() else { return "None of your messages in view" }
        func wait(_ look: () -> AXUIElement?) -> AXUIElement? {
            for _ in 0..<10 { if let e = look() { return e }; usleep(80_000) }
            return nil
        }
        AXUIElementPerformAction(bubble.element, "AXShowMenu" as CFString)
        guard let item = wait({ search { text($0, kAXRoleAttribute) == kAXMenuItemRole && text($0, kAXIdentifierAttribute) == "delete" } }) else {
            key(53); return "Couldn't find Delete"
        }
        _ = press(item)
        // WhatsApp selects the message and shows a bin. The bin asks who to delete it for.
        guard let count = wait({ find("Toolbar_SelectedMessageCount") }), text(count, kAXDescriptionAttribute).hasPrefix("1 "),
              let bin = find("Toolbar_DeleteButton") else { return "Couldn't open the delete options" }
        // While the bin is still sliding in, WhatsApp ignores a press: let it settle, then press until the question is there.
        usleep(350_000)
        let end = Date().addingTimeInterval(4)
        while Date() < end, isFront {
            _ = press(bin)
            let next = Date().addingTimeInterval(0.6)
            repeat { usleep(60_000); if deleteQuestion() != nil { return nil } } while Date() < next
        }
        return "Couldn't open the delete options"
    }
}
