import AppKit

/// A Pill with a second use when held. It reads the finger itself, so a hold can never count as a tap too.
final class HoldPill: NSView {
    private let pill: Pill, tap: () -> Void, hold: () -> Void
    private let title: String, symbol: String, heldSymbol: String
    private var timer: Timer?
    private enum Finger { case none, down, held }
    private var finger = Finger.none
    static let holdTime = 0.45

    init(_ title: String, symbol: String, heldSymbol: String, tint: NSColor, width: CGFloat, tap: @escaping () -> Void, hold: @escaping () -> Void) {
        self.title = title; self.symbol = symbol; self.heldSymbol = heldSymbol; self.tap = tap; self.hold = hold
        pill = Pill(title, symbol: symbol, tint: tint, width: width) { }
        super.init(frame: .zero)
        allowedTouchTypes = .direct
        pill.translatesAutoresizingMaskIntoConstraints = false
        addSubview(pill)
        NSLayoutConstraint.activate([pill.leadingAnchor.constraint(equalTo: leadingAnchor), pill.trailingAnchor.constraint(equalTo: trailingAnchor),
                                     pill.topAnchor.constraint(equalTo: topAnchor), pill.bottomAnchor.constraint(equalTo: bottomAnchor)])
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Touches come here, never to the button inside.
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }

    override func touchesBegan(with event: NSEvent) { press() }
    override func touchesEnded(with event: NSEvent) {
        let inside = event.touches(matching: .ended, in: self).contains { bounds.insetBy(dx: -8, dy: -20).contains($0.location(in: self)) }
        release(inside: inside)
    }
    override func touchesCancelled(with event: NSEvent) { release(inside: false) }

    func press() {
        guard finger == .none else { return }
        finger = .down
        pill.isHighlighted = true
        let t = Timer(timeInterval: HoldPill.holdTime, repeats: false) { [weak self] _ in
            guard let self, self.finger == .down else { return }
            self.finger = .held
            self.pill.show(self.title, self.heldSymbol)
            self.hold()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func release(inside: Bool) {
        let was = finger
        finger = .none
        timer?.invalidate(); timer = nil
        pill.isHighlighted = false
        if was == .held { pill.show(title, symbol) }
        if was == .down, inside { tap() }
    }
}
