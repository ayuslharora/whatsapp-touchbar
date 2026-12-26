import AppKit

/// Lives only as long as WhatsApp does. launchd starts it when WhatsApp opens (see the Makefile).
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let bar = Bar()
    private var shown = false
    private var checking = false, again = false
    private var useless = 0         // looks in a row with nothing to offer
    private var up = false          // our bar is on the Touch Bar
    private var keys: Any?
    private var timer: Timer?
    private var whatsAppExit: DispatchSourceProcess?
    private var callTimer: Timer?, checkingCall = false
    private let settings = Settings()

    /// Opened by you, from Spotlight or the Apps view, and not by macOS along with WhatsApp.
    static let byHand = ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"]?.hasPrefix("application.") ?? false
    static let showSettings = Notification.Name("dev.local.WhatsAppTouchBar.settings")

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool { settings.show(); return false }

    func applicationDidFinishLaunching(_ note: Notification) {
        guard Presenter.isAvailable else { NSApp.terminate(nil); return }
        Words.stayInEnglish()
        if let i = CommandLine.arguments.firstIndex(of: "--preview") {      // shows a layout for 2 seconds
            bar.preview(CommandLine.arguments.dropFirst(i + 1).first ?? "")
            Presenter.present(bar.touchBar); shown = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { NSApp.terminate(nil) }
            return
        }
        DistributedNotificationCenter.default().addObserver(forName: AppDelegate.showSettings, object: nil, queue: .main) { [weak self] _ in self?.settings.show() }
        if AppDelegate.byHand { settings.show() }
        let c = NSWorkspace.shared.notificationCenter
        guard WhatsApp.app != nil else {            // only the window for now; the rest follows when WhatsApp opens
            guard AppDelegate.byHand else { NSApp.terminate(nil); return }
            settings.onClose = { if WhatsApp.app == nil { NSApp.terminate(nil) } }
            c.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] n in
                let new = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                if new?.bundleIdentifier == WhatsApp.id { self?.start() }
            }
            return
        }
        start()
    }

    private func start() {
        guard timer == nil else { return }
        let c = NSWorkspace.shared.notificationCenter
        c.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in self?.evaluate() }
        // Something else may have taken the Touch Bar meanwhile, so show it afresh.
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            c.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.setShown(false); self?.evaluate() }
        }
        guard let whatsApp = WhatsApp.app else { NSApp.terminate(nil); return }     // it quit while we were starting
        // Watches the process itself: macOS doesn't always announce that WhatsApp has quit.
        let exit = DispatchSource.makeProcessSource(identifier: whatsApp.processIdentifier, eventMask: .exit, queue: .main)
        exit.setEventHandler { NSApp.terminate(nil) }
        exit.resume()
        whatsAppExit = exit
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        // Runs behind other apps too, because a call can come at any time.
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.look() }
        bar.lookAgain = { [weak self] in self?.look() }
        evaluate()
    }

    private func evaluate() { setShown(WhatsApp.isFront) }

    private func setShown(_ on: Bool) {
        guard on != shown else { return }
        shown = on
        if on {
            useless = 0
            raise(true)
            // A key press only means "look again now"; which key it was is ignored.
            keys = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self?.look() }
            }
            look()
        } else {
            if let keys { NSEvent.removeMonitor(keys) }
            keys = nil
            bar.leave()
            raise(false)
        }
    }

    private func raise(_ on: Bool) {
        guard on != up else { return }
        up = on
        if on { Presenter.present(bar.touchBar) } else { Presenter.dismiss(bar.touchBar) }
    }

    private func look() {
        guard AXIsProcessTrusted() else { return }
        guard !checking else { again = true; return }
        checking = true
        let front = shown
        WhatsApp.queue.async { [weak self] in
            let ringing = WhatsApp.ringing()
            guard front, ringing == nil else {        // behind another app, only a call matters
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.checking = false
                    self.bar.ring(ringing)
                    if ringing != nil { self.useless = 0; self.raise(true) } else if !self.shown { self.raise(false) }
                    if self.again { self.again = false; self.look() }
                }
                return
            }
            let draft = WhatsApp.draft()
            let now = Bar.Look(call: WhatsApp.call(), draft: draft, recent: WhatsApp.bubbles().suffix(8).map(\.message), atEnd: WhatsApp.cursorAtEnd(),
                               readOnly: draft == nil && WhatsApp.isReadOnly(),
                               question: draft == nil ? WhatsApp.deleteQuestion() : nil)      // picking messages hides the box
            DispatchQueue.main.async {
                guard let self else { return }
                self.checking = false
                self.bar.ring(nil)
                guard self.shown else { self.raise(false); return }
                // Without a message box, wait for a second look: switching chats hides it for a moment.
                self.useless = now.draft == nil && now.call == nil && now.question == nil && !self.bar.busy ? self.useless + 1 : 0
                if self.useless != 1 { self.bar.update(now) }
                self.watchCall(now.call != nil)
                // Nothing to offer at all (no chat is open): your normal Touch Bar comes back.
                self.raise(self.useless < 2 || now.readOnly)
                if self.again { self.again = false; self.look() }
            }
        }
    }

    /// During a call, looks at just the call three times a second, so muting in WhatsApp shows here quickly.
    private func watchCall(_ on: Bool) {
        guard on != (callTimer != nil) else { return }
        callTimer?.invalidate(); callTimer = nil
        guard on else { return }
        callTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
            guard let self, !self.checkingCall else { return }
            guard self.shown else { self.watchCall(false); return }
            self.checkingCall = true
            WhatsApp.queue.async {
                let call = WhatsApp.call()
                DispatchQueue.main.async {
                    self.checkingCall = false
                    if let call, self.shown { self.bar.follow(call) } else { self.watchCall(false) }     // the next full look tidies up
                }
            }
        }
    }

    func applicationWillTerminate(_ note: Notification) { bar.leave(); if up { Presenter.dismiss(bar.touchBar) } }
}

if CommandLine.arguments.contains("--check") {      // finds every command, presses nothing
    let start = Date()
    for (menu, ids) in [("Chat", ["scrollChatToBottom"]), 
                        ("Call", ["mute_microphone", "turn_off_camera", "start_screen_sharing", "end_call"])] {
        let all = WhatsApp.commands(in: menu)
        for id in ids { print(menu, id, all.first { $0.id == id }.map { $0.enabled ? "on" : "off" } ?? "MISSING") }
    }
    print("in a call:", WhatsApp.call() != nil, "| took", Int(Date().timeIntervalSince(start) * 1000), "ms")
    exit(0)
}
if CommandLine.arguments.contains("--try-delete") {      // opens the delete question, then cancels; deletes nothing
    let t = Date(), problem = WhatsApp.openDeleteChoice(), q = WhatsApp.deleteQuestion()
    print("problem:", problem ?? "none", "| asked:", q != nil, "| for everyone offered:", q?.forEveryone ?? false, "|", Int(Date().timeIntervalSince(t) * 1000), "ms")
    if CommandLine.arguments.contains("--hold") { sleep(2) }
    print("cancelled:", WhatsApp.answerDelete("cancel"), "| message box back:", WhatsApp.draft() != nil)
    exit(0)
}
if CommandLine.arguments.contains("--time") {                  // how long one look takes; prints no text
    for _ in 0..<3 {
        let t = Date(); _ = WhatsApp.call(); let d = WhatsApp.draft(); let b = WhatsApp.bubbles()
        print("chat open:", d != nil, "| messages:", b.count, "| readable:", b.filter { $0.message.text != nil }.count, "| mine:", b.filter(\.message.mine).count, "|", Int(Date().timeIntervalSince(t) * 1000), "ms")
    }
    let t = Date(); for _ in 0..<10 { _ = WhatsApp.call() }
    print("one look at the call:", Int(Date().timeIntervalSince(t) * 100), "ms")
    exit(0)
}
if CommandLine.arguments.contains("--wait-readonly") {         // waits for a chat you can't write in; prints no text
    for _ in 0..<280 {
        if !WhatsApp.bubbles().isEmpty, WhatsApp.draft() == nil { usleep(700_000); if !WhatsApp.bubbles().isEmpty, WhatsApp.draft() == nil { print("read-only chat seen: no message box found"); exit(0) } }
        sleep(2)
    }
    print("no read-only chat opened"); exit(1)
}
if CommandLine.arguments.contains("--selftest") { selfTest() }
if !CommandLine.arguments.contains("--preview") {
    guard WhatsApp.app != nil || AppDelegate.byHand else { exit(0) }
    let others = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
    if others.contains(where: { $0.processIdentifier != getpid() }) {
        if AppDelegate.byHand { DistributedNotificationCenter.default().postNotificationName(AppDelegate.showSettings, object: nil, deliverImmediately: true) }
        exit(0)
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
