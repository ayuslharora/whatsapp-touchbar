import AppKit

// Draws the app icon and writes Resources/AppIcon.icns: `make icon`.
let full: CGFloat = 1024, tile = CGRect(x: 100, y: 100, width: 824, height: 824)

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
func round(_ r: CGRect, _ radius: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil) }
func fill(_ c: CGContext, _ path: CGPath, from top: CGColor, to bottom: CGColor) {
    let box = path.boundingBox
    c.saveGState(); c.addPath(path); c.clip()
    c.drawLinearGradient(CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [top, bottom] as CFArray, locations: nil)!,
                         start: CGPoint(x: box.midX, y: box.maxY), end: CGPoint(x: box.midX, y: box.minY), options: [])
    c.restoreGState()
}
func edge(_ c: CGContext, _ r: CGRect, _ radius: CGFloat, _ width: CGFloat, _ colour: CGColor) {
    c.addPath(round(r.insetBy(dx: width / 2, dy: width / 2), radius - width / 2))
    c.setStrokeColor(colour); c.setLineWidth(width); c.strokePath()
}
/// The rounded tile every Mac icon sits on, with its soft shadow.
func background(_ c: CGContext, from top: CGColor, to bottom: CGColor) {
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10 * c.ctm.a), blur: 24 * c.ctm.a, color: color(0, 0.3))
    c.addPath(round(tile, 185)); c.setFillColor(bottom); c.fillPath()
    c.restoreGState()
    fill(c, round(tile, 185), from: top, to: bottom)
}

/// A green chat bubble lit up on the Touch Bar, above the keys.
func draw(_ c: CGContext) {
    background(c, from: color(0x1F1F21), to: color(0x000000))
    c.saveGState(); c.addPath(round(tile, 185)); c.clip()
    for x in stride(from: CGFloat(37), to: 924, by: 245) {
        let key = CGRect(x: x, y: 60, width: 215, height: 215)
        fill(c, round(key, 48), from: color(0x434347), to: color(0x252527))
        edge(c, key, 48, 6, color(0xFFFFFF, 0.16))
    }
    c.restoreGState()
    let body = CGRect(x: 192, y: 420, width: 640, height: 370)
    let tail = CGMutablePath()
    tail.move(to: CGPoint(x: 290, y: 500)); tail.addLine(to: CGPoint(x: 272, y: 338))
    tail.addQuadCurve(to: CGPoint(x: 300, y: 326), control: CGPoint(x: 274, y: 312))
    tail.addLine(to: CGPoint(x: 470, y: 440)); tail.closeSubpath()
    let bubble = round(body, 150).union(tail)
    c.saveGState()
    c.setShadow(offset: .zero, blur: 90 * c.ctm.a, color: color(0x25D366, 0.6))
    c.addPath(bubble); c.setFillColor(color(0x1FAF55)); c.fillPath()
    c.restoreGState()
    fill(c, bubble, from: color(0x4BE585), to: color(0x1FAF55))
    c.saveGState(); c.addPath(bubble); c.clip()
    c.addPath(bubble); c.setStrokeColor(color(0xFFFFFF, 0.35)); c.setLineWidth(12); c.strokePath()
    c.restoreGState()
    for x: CGFloat in [362, 512, 662] {
        fill(c, round(CGRect(x: x - 46, y: 559, width: 92, height: 92), 46), from: color(0xFFFFFF), to: color(0xEAFBF0))
    }
}

func png(_ pixels: Int) -> Data {
    let c = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(pixels) / full, y: CGFloat(pixels) / full)
    draw(c)
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}

let set = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon-\(getpid()).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try png(size).write(to: set.appendingPathComponent("icon_\(size)x\(size).png"))
    try png(size * 2).write(to: set.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let pack = Process()
pack.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
pack.arguments = ["-c", "icns", set.path, "-o", CommandLine.arguments.dropFirst().first ?? "Resources/AppIcon.icns"]
try pack.run(); pack.waitUntilExit()
try? FileManager.default.removeItem(at: set)
exit(pack.terminationStatus)
