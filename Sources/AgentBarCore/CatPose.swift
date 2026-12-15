import Foundation

/// A single, stable menu slot for the entire group. An approval always wins.
public enum CatPose: String, CaseIterable {
    case typing, calling, sleeping, away

    public init(_ summary: SessionSummary) {
        if summary.needsApproval > 0 { self = .calling }
        else if summary.running > 0 { self = .typing }
        else if summary.waiting > 0 { self = .sleeping }
        else { self = .away }
    }

    public var frames: Int {
        switch self {
        case .typing: return 16
        case .calling: return 8
        case .sleeping: return 4
        case .away: return 1
        }
    }

    public var interval: TimeInterval? {
        switch self {
        case .typing: return 0.14
        case .calling: return 0.24
        case .sleeping: return 1.2
        case .away: return nil
        }
    }
}
