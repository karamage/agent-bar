import Foundation

/// A coding agent AgentBar knows how to watch.
public enum AgentKind: String, Codable, CaseIterable, Sendable {
    case claude
    case codex
    case gemini

    public var displayName: String {
        switch self {
        case .claude: return "Claude Code"
        case .codex: return "Codex"
        case .gemini: return "Gemini CLI"
        }
    }

    /// Two-letter monogram used in the list.
    public var monogram: String {
        switch self {
        case .claude: return "CC"
        case .codex: return "CX"
        case .gemini: return "GM"
        }
    }
}

/// What the agent is doing right now, ordered by how urgently it needs a human.
public enum SessionState: String, Codable, Sendable, Comparable {
    /// Blocked on a permission prompt. Highest priority: the agent is wasting time.
    case needsApproval
    /// Thinking, streaming, or running a tool.
    case running
    /// Finished a turn and is waiting for the next prompt.
    case waiting

    public var rank: Int {
        switch self {
        case .needsApproval: return 0
        case .running: return 1
        case .waiting: return 2
        }
    }

    public static func < (lhs: SessionState, rhs: SessionState) -> Bool { lhs.rank < rhs.rank }

    public var label: String {
        switch self {
        case .needsApproval: return "Needs you"
        case .running: return "Running"
        case .waiting: return "Waiting"
        }
    }
}

/// How sure we are about `state`. Hooks are exact; everything else is inferred.
public enum Confidence: String, Codable, Sendable {
    case exact
    case inferred
}

public struct GitContext: Equatable, Sendable {
    /// Name of the main repository (the directory that owns `.git`).
    public var repoName: String
    /// Current branch, or a short SHA when detached.
    public var branch: String?
    /// True when `cwd` is a linked worktree (`git worktree add`).
    public var isLinkedWorktree: Bool
    /// Root of the working tree that contains cwd.
    public var worktreeRoot: String

    public init(repoName: String, branch: String?, isLinkedWorktree: Bool, worktreeRoot: String) {
        self.repoName = repoName
        self.branch = branch
        self.isLinkedWorktree = isLinkedWorktree
        self.worktreeRoot = worktreeRoot
    }

    /// Worktree folder name, shown when it differs from the repo name.
    public var worktreeName: String { (worktreeRoot as NSString).lastPathComponent }
}

public struct AgentSession: Identifiable, Equatable, Sendable {
    /// Stable for the lifetime of the process.
    public var id: String { "\(kind.rawValue)-\(pid)" }
    public var kind: AgentKind
    public var pid: Int32
    public var cwd: String
    public var tty: String?
    public var startedAt: Date
    public var state: SessionState
    public var stateSince: Date
    public var confidence: Confidence
    public var git: GitContext?
    /// Short human hint, e.g. the tool waiting for approval.
    public var detail: String?
    public var sessionID: String?

    public init(kind: AgentKind, pid: Int32, cwd: String, tty: String?, startedAt: Date,
                state: SessionState, stateSince: Date, confidence: Confidence,
                git: GitContext?, detail: String?, sessionID: String?) {
        self.kind = kind
        self.pid = pid
        self.cwd = cwd
        self.tty = tty
        self.startedAt = startedAt
        self.state = state
        self.stateSince = stateSince
        self.confidence = confidence
        self.git = git
        self.detail = detail
        self.sessionID = sessionID
    }

    /// The headline for this session: repo name, or folder name outside git.
    public var title: String {
        if let git { return git.repoName }
        let name = (cwd as NSString).lastPathComponent
        return name.isEmpty ? cwd : name
    }

    /// `cwd` with the home directory abbreviated to `~`.
    public var displayPath: String { (cwd as NSString).abbreviatingWithTildeInPath }
}

public struct SessionSummary: Equatable, Sendable {
    public var needsApproval = 0
    public var running = 0
    public var waiting = 0
    public var total: Int { needsApproval + running + waiting }

    public init(_ sessions: [AgentSession]) {
        for s in sessions {
            switch s.state {
            case .needsApproval: needsApproval += 1
            case .running: running += 1
            case .waiting: waiting += 1
            }
        }
    }
}
