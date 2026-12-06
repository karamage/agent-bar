import AgentBarCore
import AppKit
import SwiftUI

enum Theme {
    // State colours, tuned to read on both light and dark vibrancy.
    // Brighter on dark, deeper on light, so both pass contrast on vibrancy.
    static let approval = Color(nsColor: dynamic(dark: (1.00, 0.70, 0.16), light: (0.80, 0.45, 0.00)))
    static let running = Color(nsColor: dynamic(dark: (0.24, 0.84, 0.55), light: (0.05, 0.60, 0.33)))
    static let waiting = Color.secondary

    private static func dynamic(dark: (CGFloat, CGFloat, CGFloat), light: (CGFloat, CGFloat, CGFloat)) -> NSColor {
        NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
        }
    }

    static let approvalNS = NSColor(srgbRed: 1.00, green: 0.70, blue: 0.16, alpha: 1)
    static let runningNS = NSColor(srgbRed: 0.24, green: 0.84, blue: 0.55, alpha: 1)

    static func color(for state: SessionState) -> Color {
        switch state {
        case .needsApproval: return approval
        case .running: return running
        case .waiting: return waiting
        }
    }

    static func tint(for kind: AgentKind) -> Color {
        switch kind {
        case .claude: return Color(red: 0.85, green: 0.47, blue: 0.34)
        case .codex: return Color(white: 0.55)
        case .gemini: return Color(red: 0.30, green: 0.55, blue: 0.96)
        }
    }

    static let mono = Font.system(size: 11, weight: .medium, design: .monospaced)
}

enum Clock {
    /// 0:42 · 12:07 · 1:04:09
    static func timer(_ interval: TimeInterval) -> String {
        let s = max(0, Int(interval))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }

    /// 42s · 12m · 1h 04m · 2d 3h
    static func compact(_ interval: TimeInterval) -> String {
        let s = max(0, Int(interval))
        if s < 60 { return "\(s)s" }
        if s < 3600 { return "\(s / 60)m" }
        if s < 86400 { return String(format: "%dh %02dm", s / 3600, (s % 3600) / 60) }
        return "\(s / 86400)d \((s % 86400) / 3600)h"
    }
}
