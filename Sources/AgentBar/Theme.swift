import AgentBarCore
import AppKit
import SwiftUI

enum Theme {
    static let approval = adaptive(0xae3026, 0xff9c82)
    static let running = adaptive(0x106955, 0x67e7c0)
    static let waiting = adaptive(0x61527f, 0xbeb2e1)
    static let paper = adaptive(0xfffaf1, 0x211d30)
    static let text = adaptive(0x291e38, 0xfff4df)
    static let muted = adaptive(0x6f6072, 0xc5b8d1)

    static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(c >> 16) / 255, green: CGFloat(c >> 8 & 255) / 255,
                           blue: CGFloat(c & 255) / 255, alpha: 1)
        })
    }

    static func color(for state: SessionState) -> Color {
        switch state {
        case .needsApproval: return approval
        case .running: return running
        case .waiting: return waiting
        }
    }

    static func tint(for kind: AgentKind) -> Color {
        switch kind {
        case .claude: return adaptive(0xaf4327, 0xffaa82)
        case .codex: return adaptive(0x5442a0, 0xbfacff)
        case .gemini: return adaptive(0x275798, 0x9bc8ff)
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
