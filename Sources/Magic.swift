import AppKit

/// Shown while the app is busy. Fixing a draft: a wand taps, light sweeps across your own words, and sparks follow it.
/// Thinking of replies: three dots rise in turn beside a calmer sweep.
/// Core Animation does the moving, so the app itself stays idle.
final class Magic: NSView {
    enum Style { case fixing, thinking, ringing }
    private let style: Style, width: CGFloat
    private static let green = NSColor(red: 0.20, green: 0.83, blue: 0.50, alpha: 1)
    private static let mint = NSColor(red: 0.72, green: 1.0, blue: 0.86, alpha: 1)
    private static let sweep: CFTimeInterval = 1.5, textStart: CGFloat = 38

    init(_ style: Style, width: CGFloat) {
        self.style = style; self.width = width
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 30))
        wantsLayer = true
        widthAnchor.constraint(equalToConstant: width).isActive = true
        heightAnchor.constraint(equalToConstant: 30).isActive = true
        setAccessibilityElement(true); setAccessibilityRole(.staticText); setAccessibilityLabel(["Fixing your message", "Thinking of a reply", "Incoming call"][style == .fixing ? 0 : style == .thinking ? 1 : 2])
    }
    required init?(coder: NSCoder) { fatalError() }

    func start(_ draft: String) {
        stop()
        let words = draft.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        CATransaction.begin(); CATransaction.setDisableActions(true)
        if style == .ringing { addPhone(); CATransaction.commit(); return }
        if style == .fixing { addWand() } else { addDots() }
        let length = addText(words)
        if style == .fixing { addSparks(over: length) }
        CATransaction.commit()
    }

    func stop() { layer?.sublayers?.forEach { $0.removeFromSuperlayer() } }

    private static func forever(_ a: CAAnimation) -> CAAnimation {
        a.duration = sweep; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
        return a
    }

    /// A phone that shakes twice, then rests.
    private func addPhone() {
        let look = NSImage.SymbolConfiguration(pointSize: 16, weight: .medium).applying(.init(paletteColors: [Magic.green]))
        guard let image = NSImage(systemSymbolName: "phone.fill", accessibilityDescription: nil)?.withSymbolConfiguration(look) else { return }
        let phone = CALayer()
        phone.contents = image.layerContents(forContentsScale: 2); phone.contentsScale = 2
        phone.bounds = CGRect(origin: .zero, size: image.size); phone.position = CGPoint(x: 11, y: 15)
        let shake = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        shake.values = [0, 0.22, -0.22, 0.22, -0.22, 0.1, 0, 0]; shake.keyTimes = [0, 0.06, 0.13, 0.20, 0.27, 0.34, 0.40, 1]
        phone.add(Magic.forever(shake), forKey: nil)
        layer?.addSublayer(phone)
    }

    private func addWand() {
        let look = NSImage.SymbolConfiguration(pointSize: 17, weight: .medium).applying(.init(paletteColors: [Magic.green]))
        guard let image = NSImage(systemSymbolName: "wand.and.stars", accessibilityDescription: nil)?.withSymbolConfiguration(look) else { return }
        let wand = CALayer()
        wand.contents = image.layerContents(forContentsScale: 2); wand.contentsScale = 2
        wand.bounds = CGRect(origin: .zero, size: image.size); wand.position = CGPoint(x: 14, y: 15)
        let tap = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        tap.values = [0, 0.30, -0.22, 0.08, 0, 0]; tap.keyTimes = [0, 0.10, 0.22, 0.32, 0.42, 1]
        wand.add(Magic.forever(tap), forKey: nil)
        layer?.addSublayer(wand)
    }

    private func addDots() {
        for i in 0..<3 {
            let dot = CALayer()
            dot.bounds = CGRect(x: 0, y: 0, width: 6, height: 6); dot.cornerRadius = 3
            dot.backgroundColor = Magic.green.cgColor; dot.position = CGPoint(x: 6 + CGFloat(i) * 10, y: 13)
            let start = 0.05 + Double(i) * 0.13, times = [0, start, start + 0.15, start + 0.32, 1].map { NSNumber(value: $0) }
            let rise = CAKeyframeAnimation(keyPath: "position.y"); rise.values = [13, 13, 19, 13, 13]; rise.keyTimes = times
            let glow = CAKeyframeAnimation(keyPath: "opacity"); glow.values = [0.4, 0.4, 1, 0.4, 0.4]; glow.keyTimes = times
            for a in [rise, glow] { a.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 4); dot.add(Magic.forever(a), forKey: nil) }
            layer?.addSublayer(dot)
        }
    }

    /// The words, dim, with a band of light running along them. Returns their width.
    private func addText(_ words: String) -> CGFloat {
        let text = CATextLayer(), font = NSFont.systemFont(ofSize: 15, weight: .medium)
        let string = NSAttributedString(string: words, attributes: [.font: font, .foregroundColor: NSColor.white])
        let size = string.size(), length = min(ceil(size.width) + 2, width - Magic.textStart)
        text.string = string; text.truncationMode = .end; text.contentsScale = 2
        text.frame = CGRect(x: 0, y: 0, width: length, height: ceil(size.height))
        let light = CAGradientLayer(), dim = NSColor(white: 0.45, alpha: 1)
        light.frame = CGRect(x: Magic.textStart, y: (30 - ceil(size.height)) / 2, width: length, height: ceil(size.height))
        light.startPoint = CGPoint(x: 0, y: 0.5); light.endPoint = CGPoint(x: 1, y: 0.5)
        light.colors = [dim, Magic.green, Magic.mint, Magic.green, dim].map(\.cgColor)
        light.locations = [-0.4, -0.3, -0.2, -0.1, 0]
        light.mask = text
        let run = CABasicAnimation(keyPath: "locations")
        run.fromValue = [-0.4, -0.3, -0.2, -0.1, 0]; run.toValue = [1, 1.1, 1.2, 1.3, 1.4]
        light.add(Magic.forever(run), forKey: nil)
        layer?.addSublayer(light)
        return length
    }

    /// Four-pointed sparks that flare just as the light passes them.
    private func addSparks(over length: CGFloat) {
        let count = max(3, min(12, Int(length / 48)))
        for i in 0..<count {
            let place = (CGFloat(i) + 0.5) / CGFloat(count), big: CGFloat = [4.5, 3, 3.8][i % 3]
            let spark = CAShapeLayer(), path = CGMutablePath()
            for k in 0..<8 {
                let r = k % 2 == 0 ? big : big * 0.28, a = CGFloat(k) * .pi / 4
                let p = CGPoint(x: r * cos(a), y: r * sin(a))
                if k == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
            spark.path = path; spark.fillColor = (i % 2 == 0 ? Magic.mint : Magic.green).cgColor
            spark.position = CGPoint(x: Magic.textStart + place * length, y: i % 2 == 0 ? 25 : 5)
            spark.opacity = 0
            let peak = Double((place + 0.2) / 1.4)       // when the band's middle gets here
            let times = [0, max(0.01, peak - 0.10), peak, min(0.99, peak + 0.16), 1].map { NSNumber(value: $0) }
            let glow = CAKeyframeAnimation(keyPath: "opacity"); glow.values = [0, 0, 1, 0, 0]; glow.keyTimes = times
            let grow = CAKeyframeAnimation(keyPath: "transform.scale"); grow.values = [0.2, 0.2, 1.2, 0.3, 0.2]; grow.keyTimes = times
            spark.add(Magic.forever(glow), forKey: nil); spark.add(Magic.forever(grow), forKey: nil)
            layer?.addSublayer(spark)
        }
    }
}
