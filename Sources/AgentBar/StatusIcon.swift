import AgentBarCore
import AppKit

/// Draws the menu bar glyph: one slim bar per agent, like a tiny equaliser.
///   running  → full-height bar in the menu bar's ink colour
///   needs you→ amber bar (blinks)
///   waiting  → short, faded bar
/// Unused slots (min. 3) → faint dots. No agents → a quiet three-bar outline.
enum StatusIcon {
    static let maxBars = 6

    static func image(for sessions: [AgentSession], dark: Bool, blinkPhase: Bool) -> NSImage {
        let ink = dark ? NSColor.white : NSColor.black
        let shown = Array(sessions.prefix(maxBars))
        let barW: CGFloat = 3, gap: CGFloat = 2, h: CGFloat = 16
        let count = max(shown.count, 3)
        let width = CGFloat(count) * barW + CGFloat(count - 1) * gap + 2
        let size = NSSize(width: width, height: h)

        let image = NSImage(size: size, flipped: false) { _ in
            if shown.isEmpty {
                for i in 0..<3 {
                    let height: CGFloat = [6, 9, 12][i]
                    let rect = NSRect(x: 1 + CGFloat(i) * (barW + gap) + 0.5, y: (h - height) / 2 + 0.5,
                                      width: barW - 1, height: height - 1)
                    ink.withAlphaComponent(0.55).setStroke()
                    let p = NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1)
                    p.lineWidth = 1
                    p.stroke()
                }
                return true
            }
            // Empty slots keep the glyph recognisable when only one agent runs.
            for i in shown.count..<count {
                let x = 1 + CGFloat(i) * (barW + gap)
                ink.withAlphaComponent(0.3).setFill()
                NSBezierPath(ovalIn: NSRect(x: x, y: (h - barW) / 2, width: barW, height: barW)).fill()
            }
            for (i, s) in shown.enumerated() {
                let height: CGFloat
                let color: NSColor
                switch s.state {
                case .needsApproval:
                    height = 14
                    color = Theme.approvalNS.withAlphaComponent(blinkPhase ? 1 : 0.35)
                case .running:
                    height = 14
                    color = ink
                case .waiting:
                    height = 6
                    color = ink.withAlphaComponent(0.4)
                }
                let rect = NSRect(x: 1 + CGFloat(i) * (barW + gap), y: (h - height) / 2, width: barW, height: height)
                color.setFill()
                NSBezierPath(roundedRect: rect, xRadius: barW / 2, yRadius: barW / 2).fill()
            }
            return true
        }
        image.isTemplate = false
        image.accessibilityDescription = accessibilityText(for: sessions)
        return image
    }

    static func accessibilityText(for sessions: [AgentSession]) -> String {
        let s = SessionSummary(sessions)
        if s.total == 0 { return "AgentBar: no agents" }
        return "AgentBar: \(s.needsApproval) need you, \(s.running) running, \(s.waiting) waiting"
    }
}
