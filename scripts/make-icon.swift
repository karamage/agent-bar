// Renders Resources/AppIcon.icns from code, so the icon is reproducible and reviewable.
// Usage: swift scripts/make-icon.swift Resources/AppIcon.icns
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources/AppIcon.icns"
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AgentBar.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func draw(_ px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext

    // macOS icon grid: 824/1024 body with soft shadow.
    let inset = s * 100 / 1024
    let body = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = body.width * 0.225
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.012), blur: s * 0.03, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    let path = CGPath(roundedRect: body, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(path)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                        colors: [NSColor(srgbRed: 0.13, green: 0.13, blue: 0.17, alpha: 1).cgColor,
                                 NSColor(srgbRed: 0.05, green: 0.05, blue: 0.07, alpha: 1).cgColor] as CFArray,
                        locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.minY), options: [])
    // Glow behind the bars.
    let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                          colors: [NSColor(srgbRed: 0.24, green: 0.84, blue: 0.55, alpha: 0.28).cgColor,
                                   NSColor(srgbRed: 0.24, green: 0.84, blue: 0.55, alpha: 0).cgColor] as CFArray,
                          locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: body.midX, y: body.midY - body.height * 0.1), startRadius: 0,
                           endCenter: CGPoint(x: body.midX, y: body.midY - body.height * 0.1), endRadius: body.width * 0.6, options: [])

    // The equaliser: needs-you, running, running, waiting.
    let bars: [(CGFloat, NSColor)] = [
        (0.50, NSColor(srgbRed: 1.00, green: 0.70, blue: 0.16, alpha: 1)),
        (0.62, NSColor.white),
        (0.42, NSColor(srgbRed: 0.24, green: 0.84, blue: 0.55, alpha: 1)),
        (0.20, NSColor.white.withAlphaComponent(0.35)),
    ]
    let barW = body.width * 0.105, gap = body.width * 0.07
    let total = CGFloat(bars.count) * barW + CGFloat(bars.count - 1) * gap
    var x = body.midX - total / 2
    for (h, color) in bars {
        let height = body.height * h
        let r = CGRect(x: x, y: body.midY - height / 2, width: barW, height: height)
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: barW / 2, cornerHeight: barW / 2, transform: nil))
        ctx.setFillColor(color.cgColor)
        ctx.fillPath()
        x += barW + gap
    }
    // Hairline highlight.
    ctx.addPath(CGPath(roundedRect: body.insetBy(dx: s * 0.002, dy: s * 0.002), cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.12).cgColor)
    ctx.setLineWidth(max(1, s * 0.004))
    ctx.strokePath()
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

// 512@2x (1024px) is skipped: a menu bar app is never shown that large, and it would double the bundle size.
for base in [16, 32, 128, 256, 512] {
    try! draw(base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    if base < 512 { try! draw(base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png")) }
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", out]
try! p.run()
p.waitUntilExit()
try! draw(512).write(to: URL(fileURLWithPath: "docs/icon.png"))
print("wrote \(out)")
