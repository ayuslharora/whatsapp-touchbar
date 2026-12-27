import AppKit

/// Shown while the app is busy. Fixing a draft: a wand taps, light sweeps across your own words, and sparks follow it.
/// Then your words slide into place around the corrections, which are green.
/// Thinking of replies: a chat bubble with typing dots, beside a calmer sweep.
/// Core Animation does the moving, so the app itself stays idle.
final class Magic: NSView {
    enum Style { case fixing, thinking, ringing }
    private let style: Style, width: CGFloat
    private static let green = NSColor(red: 0.20, green: 0.83, blue: 0.50, alpha: 1)
    static let mint = NSColor(red: 0.72, green: 1.0, blue: 0.86, alpha: 1)
    /// Behind the AI button and the bubble that thinks of its replies.
    static let leaf = NSColor(red: 0.07, green: 0.42, blue: 0.27, alpha: 1)
    private static let textStart: CGFloat = 44
    private static let font = NSFont.systemFont(ofSize: 15, weight: .medium), dim = NSColor(white: 0.45, alpha: 1)
    /// How long the last step takes, from the first word to handing over the buttons.
    static let ending: TimeInterval = 0.95
    /// A fix often takes only half a second, so its light has to be quick.
    private var sweep: CFTimeInterval { style == .fixing ? 0.8 : 1.3 }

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

    /// Your words slide to their new places, mistakes shrink away, and corrections pop in green.
    func finish(_ new: String, was old: String) {
        guard style == .fixing else { return }
        stop()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        addTick()
        let words = Magic.view(new, was: old), now = CACurrentMediaTime()
        let before = place(old.split(whereSeparator: \.isWhitespace).map(String.init)), after = place(words.map(\.word))
        var stayed = Set<Int>()
        let moved = words.first?.word == "…"         // a long message, now showing another part: fade over instead
        for (i, spot) in after.enumerated() {
            let w = words[i], from = moved ? nil : w.was.flatMap { before.indices.contains($0) && before[$0].text == spot.text ? before[$0] : nil }
            let text = word(spot, color: w.changed ? Magic.green : .white)
            let late = Double((spot.minX - Magic.textStart) / width) * 0.22        // from left to right
            func add(_ path: String, _ values: [Any], _ length: Double, after wait: Double) {
                let a = CAKeyframeAnimation(keyPath: path)
                a.values = values; a.duration = length; a.beginTime = now + wait; a.fillMode = .backwards
                a.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: values.count - 1)
                text.add(a, forKey: path)
            }
            if let from, let was = w.was {
                stayed.insert(was)
                add("position.x", [from.center, spot.center], 0.34, after: 0.04)
                add("foregroundColor", [Magic.dim.cgColor, NSColor.white.cgColor], 0.25, after: 0.08 + late)
            } else if w.changed {
                add("opacity", [0, 1, 1], 0.26, after: 0.2 + late)
                add("transform.scale", [0.4, 1.22, 1], 0.32, after: 0.2 + late)
                addSpark(at: CGPoint(x: spot.maxX + 1, y: 24), size: 4.5, when: now + 0.32 + late)
            } else {
                add("opacity", [0, 1], 0.25, after: moved ? 0.1 + late * 0.4 : 0.14 + late)
            }
        }
        for (i, spot) in before.enumerated() where !stayed.contains(i) {
            let text = word(spot, color: Magic.dim)
            text.opacity = 0
            for (path, to) in [("opacity", 0.0), ("transform.scale", moved ? 1 : 0.5)] {
                let a = CABasicAnimation(keyPath: path)
                a.fromValue = 1; a.toValue = to; a.duration = 0.2; a.beginTime = now + (moved ? 0.12 : 0); a.fillMode = .backwards; a.timingFunction = CAMediaTimingFunction(name: .easeIn)
                text.add(a, forKey: path)
            }
        }
    }

    private struct Spot { let text: String, minX: CGFloat, size: CGSize; var maxX: CGFloat { minX + size.width }; var center: CGFloat { minX + ceil(size.width) / 2 + 1 } }

    /// Where each word goes on the line. Whatever doesn't fit is left out, with "…" in its place.
    private func place(_ words: [String]) -> [Spot] {
        func size(_ s: String) -> CGSize { NSAttributedString(string: s, attributes: [.font: Magic.font]).size() }
        let space = size(" ").width, dots = size("…").width
        var x = Magic.textStart, out: [Spot] = []
        for (i, w) in words.enumerated() {
            let s = size(w)
            guard x + s.width + (i == words.count - 1 ? 0 : space + dots) <= width - 4 else { out.append(Spot(text: "…", minX: x, size: size("…"))); break }
            out.append(Spot(text: w, minX: x, size: s))
            x += s.width + space
        }
        return out
    }

    private func word(_ spot: Spot, color: NSColor) -> CATextLayer {
        let text = CATextLayer()
        text.string = spot.text; text.font = Magic.font; text.fontSize = Magic.font.pointSize
        text.foregroundColor = color.cgColor; text.contentsScale = 2
        text.bounds = CGRect(x: 0, y: 0, width: ceil(spot.size.width) + 2, height: ceil(spot.size.height))
        text.position = CGPoint(x: spot.center, y: 15)
        layer?.addSublayer(text)
        return text
    }

    /// One spark that flares once.
    private func addSpark(at point: CGPoint, size: CGFloat, when: CFTimeInterval) {
        let spark = CAShapeLayer()
        spark.path = Magic.star(size); spark.fillColor = Magic.mint.cgColor; spark.position = point; spark.opacity = 0
        let glow = CAKeyframeAnimation(keyPath: "opacity"); glow.values = [0, 1, 0]
        let grow = CAKeyframeAnimation(keyPath: "transform.scale"); grow.values = [0.2, 1.3, 0.3]
        for a in [glow, grow] { a.duration = 0.4; a.beginTime = when; spark.add(a, forKey: nil) }
        layer?.addSublayer(spark)
    }

    private static func star(_ big: CGFloat) -> CGPath {
        let path = CGMutablePath()
        for k in 0..<8 {
            let r = k % 2 == 0 ? big : big * 0.28, a = CGFloat(k) * .pi / 4
            let p = CGPoint(x: r * cos(a), y: r * sin(a))
            if k == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }

    /// Shortens a line that is too long. CATextLayer can do that too, but then draws the words too low to be seen.
    static func fit(_ line: NSAttributedString, in width: CGFloat) -> NSAttributedString {
        guard line.length > 0, line.size().width + 2 > width else { return line }
        func cut(_ n: Int) -> NSAttributedString {
            let whole = (line.string as NSString).rangeOfComposedCharacterSequence(at: n).location      // never half an emoji
            let out = NSMutableAttributedString(attributedString: line.attributedSubstring(from: NSRange(location: 0, length: whole)))
            out.append(NSAttributedString(string: "…", attributes: line.attributes(at: 0, effectiveRange: nil)))
            return out
        }
        var low = 0, high = line.length - 1
        while low < high { let mid = (low + high + 1) / 2; if cut(mid).size().width + 2 <= width { low = mid } else { high = mid - 1 } }
        return cut(low)
    }

    /// The new words and whether each one changed, or where it was. A long message starts just before its first change.
    static func view(_ new: String, was old: String) -> [(word: String, changed: Bool, was: Int?)] {
        let after = new.split(whereSeparator: \.isWhitespace).map(String.init), before = old.split(whereSeparator: \.isWhitespace).map(String.init)
        var changed = Set<Int>(), gone = Set<Int>()
        for c in after.difference(from: before) { switch c { case .insert(let i, _, _): changed.insert(i); case .remove(let i, _, _): gone.insert(i) } }
        var kept = before.indices.filter { !gone.contains($0) }[...]          // the rest match, in order
        let all = after.enumerated().map { (word: $1, changed: changed.contains($0), was: changed.contains($0) ? nil : kept.popFirst()) }
        guard new.count > 80, let first = changed.min(), first > 5 else { return all }
        return [("…", false, nil)] + all.dropFirst(first - 3)
    }

    private func addTick() {
        let look = NSImage.SymbolConfiguration(pointSize: 16, weight: .semibold).applying(.init(paletteColors: [.black, Magic.green]))
        guard let image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)?.withSymbolConfiguration(look) else { return }
        let tick = CALayer()
        tick.contents = image.layerContents(forContentsScale: 2); tick.contentsScale = 2
        tick.bounds = CGRect(origin: .zero, size: image.size); tick.position = CGPoint(x: 14, y: 15)
        let pop = CAKeyframeAnimation(keyPath: "transform.scale")
        pop.values = [0.3, 1.18, 1]; pop.keyTimes = [0, 0.6, 1]; pop.duration = 0.28
        tick.add(pop, forKey: nil)
        layer?.addSublayer(tick)
    }

    func stop() { layer?.sublayers?.forEach { $0.removeFromSuperlayer() } }

    private func forever(_ a: CAAnimation) -> CAAnimation {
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
        phone.add(forever(shake), forKey: nil)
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
        wand.add(forever(tap), forKey: nil)
        layer?.addSublayer(wand)
    }

    /// The bubble you see when someone is typing. It pops in, then its dots hop in turn.
    private func addDots() {
        let bubble = CAShapeLayer(), shape = CGMutablePath()
        shape.addRoundedRect(in: CGRect(x: 0, y: 3, width: 32, height: 19), cornerWidth: 9.5, cornerHeight: 9.5)
        shape.move(to: CGPoint(x: 2, y: 10)); shape.addQuadCurve(to: CGPoint(x: -1, y: 1), control: CGPoint(x: 2.5, y: 4))      // its tail
        shape.addQuadCurve(to: CGPoint(x: 11, y: 4), control: CGPoint(x: 5, y: 1)); shape.closeSubpath()
        bubble.path = shape; bubble.fillColor = Magic.leaf.cgColor
        bubble.bounds = CGRect(x: 0, y: 0, width: 32, height: 22); bubble.anchorPoint = CGPoint(x: 0.1, y: 0.1); bubble.position = CGPoint(x: 5.2, y: 5.2)
        let pop = CAKeyframeAnimation(keyPath: "transform.scale")
        pop.values = [0.2, 1.1, 1]; pop.keyTimes = [0, 0.65, 1]; pop.duration = 0.3
        bubble.add(pop, forKey: nil)
        for i in 0..<3 {
            let dot = CALayer()
            dot.bounds = CGRect(x: 0, y: 0, width: 4.6, height: 4.6); dot.cornerRadius = 2.3
            dot.backgroundColor = Magic.mint.cgColor; dot.position = CGPoint(x: 8.5 + CGFloat(i) * 7.5, y: 11.5)
            let start = 0.08 + Double(i) * 0.12, times = [0, start, start + 0.13, start + 0.3, 1].map { NSNumber(value: $0) }
            let hop = CAKeyframeAnimation(keyPath: "position.y"); hop.values = [11.5, 11.5, 16, 11.5, 11.5]; hop.keyTimes = times
            let glow = CAKeyframeAnimation(keyPath: "opacity"); glow.values = [0.5, 0.5, 1, 0.5, 0.5]; glow.keyTimes = times
            for a in [hop, glow] { a.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 4); dot.add(forever(a), forKey: nil) }
            bubble.addSublayer(dot)
        }
        layer?.addSublayer(bubble)
    }

    /// The words, dim, with a band of light running along them. Returns their width.
    private func addText(_ words: String) -> CGFloat {
        let text = CATextLayer(), font = NSFont.systemFont(ofSize: 15, weight: .medium)
        let string = Magic.fit(NSAttributedString(string: words, attributes: [.font: font, .foregroundColor: NSColor.white]), in: width - Magic.textStart)
        let size = string.size(), length = ceil(size.width) + 2
        text.string = string; text.contentsScale = 2
        text.frame = CGRect(x: 0, y: 0, width: length, height: ceil(size.height))
        let light = CAGradientLayer(), dim = NSColor(white: 0.45, alpha: 1)
        light.frame = CGRect(x: Magic.textStart, y: (30 - ceil(size.height)) / 2, width: length, height: ceil(size.height))
        light.startPoint = CGPoint(x: 0, y: 0.5); light.endPoint = CGPoint(x: 1, y: 0.5)
        light.colors = [dim, Magic.green, Magic.mint, Magic.green, dim].map(\.cgColor)
        light.locations = [-0.4, -0.3, -0.2, -0.1, 0]
        light.mask = text
        let run = CABasicAnimation(keyPath: "locations")
        run.fromValue = [-0.4, -0.3, -0.2, -0.1, 0]; run.toValue = [1, 1.1, 1.2, 1.3, 1.4]
        light.add(forever(run), forKey: nil)
        layer?.addSublayer(light)
        return length
    }

    /// Four-pointed sparks that flare just as the light passes them.
    private func addSparks(over length: CGFloat) {
        let count = max(3, min(12, Int(length / 48)))
        for i in 0..<count {
            let place = (CGFloat(i) + 0.5) / CGFloat(count), big: CGFloat = [4.5, 3, 3.8][i % 3]
            let spark = CAShapeLayer()
            spark.path = Magic.star(big); spark.fillColor = (i % 2 == 0 ? Magic.mint : Magic.green).cgColor
            spark.position = CGPoint(x: Magic.textStart + place * length, y: i % 2 == 0 ? 25 : 5)
            spark.opacity = 0
            let peak = Double((place + 0.2) / 1.4)       // when the band's middle gets here
            let times = [0, max(0.01, peak - 0.10), peak, min(0.99, peak + 0.16), 1].map { NSNumber(value: $0) }
            let glow = CAKeyframeAnimation(keyPath: "opacity"); glow.values = [0, 0, 1, 0, 0]; glow.keyTimes = times
            let grow = CAKeyframeAnimation(keyPath: "transform.scale"); grow.values = [0.2, 0.2, 1.2, 0.3, 0.2]; grow.keyTimes = times
            spark.add(forever(glow), forKey: nil); spark.add(forever(grow), forKey: nil)
            layer?.addSublayer(spark)
        }
    }
}
