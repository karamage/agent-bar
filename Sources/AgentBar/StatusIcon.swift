import AgentBarCore
import AppKit

/// Frames are rendered once at native pixel size, never resampled from the large cat.
@MainActor
enum StatusIcon {
    private static var cache: [CatPose: [NSImage]] = [:]

    static func image(_ pose: CatPose, frame: Int) -> NSImage {
        if let frames = cache[pose] { return frames[frame] }
        let frames = (0..<pose.frames).map {
            let pixels = CatArt.menu(pose, frame: $0)
            return NSImage(size: NSSize(width: 28, height: 18), flipped: false) { rect in
                guard let context = NSGraphicsContext.current?.cgContext else { return false }
                context.interpolationQuality = .none
                context.draw(pixels, in: rect)
                return true
            }
        }
        cache[pose] = frames
        return frames[frame]
    }

    static func accessibilityText(_ s: SessionSummary) -> String {
        if s.total == 0 { return "NekoBar · No agents" }
        return "NekoBar · \(s.needsApproval) need approval, \(s.running) running, \(s.waiting) idle"
    }
}
