import Foundation

/// What the tail of an agent's transcript says it was last doing.
public enum TranscriptActivity: Equatable, Sendable {
    /// Model asked to run a tool and no result has been recorded yet.
    case toolPending(String?)
    /// A tool result or user prompt was recorded; the model is up next.
    case modelTurn
    /// The model produced text (possibly the end of a turn).
    case assistantText
    /// Turn is definitely over (Codex `task_complete`, Claude interrupt).
    case turnEnded
    /// The agent explicitly asked for approval (Codex approval events).
    case approvalRequested(String?)
}

public enum TailReader {
    /// Last `maxBytes` of a file split into complete lines, newest last.
    public static func lines(at path: String, maxBytes: Int = 96 * 1024) -> [Substring] {
        guard let fh = FileHandle(forReadingAtPath: path) else { return [] }
        defer { try? fh.close() }
        let end = (try? fh.seekToEnd()) ?? 0
        let start = end > UInt64(maxBytes) ? end - UInt64(maxBytes) : 0
        try? fh.seek(toOffset: start)
        guard let data = try? fh.readToEnd(), !data.isEmpty else { return [] }
        let text = String(decoding: data, as: UTF8.self)
        var lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        if start > 0, !lines.isEmpty { lines.removeFirst() } // first line is probably cut
        return lines
    }

    public static func firstLine(at path: String, maxBytes: Int = 64 * 1024) -> Substring? {
        guard let fh = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? fh.close() }
        guard let data = try? fh.read(upToCount: maxBytes) else { return nil }
        let text = String(decoding: data, as: UTF8.self)
        return text.split(separator: "\n", maxSplits: 1).first
    }
}

private func parse(_ line: Substring) -> [String: Any]? {
    guard let data = line.data(using: .utf8) else { return nil }
    return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
}

public enum ClaudeTranscript {
    public static func activity(from lines: [Substring]) -> TranscriptActivity? {
        for line in lines.reversed() {
            // Compaction while the user was away writes a summary that reads like a prompt.
            if line.contains("\"tag\":\"compacted_while_away\"") { return .turnEnded }
            // Cheap pre-filter before paying for JSON parsing.
            guard line.contains("\"type\":\"assistant\"") || line.contains("\"type\":\"user\"") else { continue }
            guard let obj = parse(line), let type = obj["type"] as? String else { continue }
            if obj["isSidechain"] as? Bool == true { continue }
            if obj["isMeta"] as? Bool == true { continue }
            let message = obj["message"] as? [String: Any]
            let content = message?["content"]
            if type == "assistant" {
                let blocks = content as? [[String: Any]] ?? []
                if let tool = blocks.last(where: { $0["type"] as? String == "tool_use" }) {
                    return .toolPending(tool["name"] as? String)
                }
                // Each content block is its own line, but all carry the message's final stop_reason.
                switch message?["stop_reason"] as? String {
                case "end_turn", "stop_sequence", "max_tokens", "refusal": return .turnEnded
                case "tool_use", "pause_turn": return .modelTurn // a tool call is about to follow
                default: break
                }
                if blocks.contains(where: { $0["type"] as? String == "text" }) { return .assistantText }
                return .modelTurn
            }
            if type == "user" {
                if let s = content as? String {
                    if s.contains("[Request interrupted by user") { return .turnEnded }
                    if s.hasPrefix("<command-name>") || s.hasPrefix("<local-command") { return .turnEnded }
                    // `!` shell commands run without the model.
                    if s.hasPrefix("<bash-input>") || s.hasPrefix("<bash-stdout>") || s.hasPrefix("<bash-stderr>") { return .turnEnded }
                    return .modelTurn
                }
                if let blocks = content as? [[String: Any]] {
                    let texts = blocks.compactMap { $0["text"] as? String }
                    if texts.contains(where: { $0.contains("[Request interrupted by user") }) { return .turnEnded }
                    return .modelTurn
                }
            }
        }
        return nil
    }

    /// The transcript of a live Claude Code process, named by the `~/.claude/sessions/<pid>.json`
    /// that Claude Code keeps for it. nil when there is no such file (older versions).
    /// The file may not exist yet: Claude Code creates it on the first prompt.
    public static func transcriptPath(pid: Int32, home: String = NSHomeDirectory()) -> String? {
        struct SessionFile: Decodable { var sessionId: String; var cwd: String }
        guard let data = FileManager.default.contents(atPath: "\(home)/.claude/sessions/\(pid).json"),
              let s = try? JSONDecoder().decode(SessionFile.self, from: data),
              !s.sessionId.isEmpty, !s.sessionId.contains("/") else { return nil }
        return "\(projectDirectory(for: s.cwd, home: home))/\(s.sessionId).jsonl"
    }

    /// `~/.claude/projects/<cwd with every non-alphanumeric replaced by '-'>`
    public static func projectDirectory(for cwd: String, home: String = NSHomeDirectory()) -> String {
        let escaped = String(cwd.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) && $0.isASCII ? Character($0) : "-" })
        return "\(home)/.claude/projects/\(escaped)"
    }
}

public enum CodexRollout {
    public static func activity(from lines: [Substring]) -> TranscriptActivity? {
        var pendingCalls: [String: String?] = [:]   // call_id → tool name
        var resolved = Set<String>()
        for line in lines.reversed() {
            guard let obj = parse(line), let payload = obj["payload"] as? [String: Any],
                  let ptype = payload["type"] as? String else { continue }
            let kind = obj["type"] as? String
            if kind == "event_msg" {
                switch ptype {
                case "task_complete", "turn_aborted", "shutdown_complete":
                    return .turnEnded
                case let t where t.hasSuffix("approval_request"):
                    return .approvalRequested(payload["command"].map { "\($0)" })
                case "task_started":
                    if let (_, name) = pendingCalls.first { return .toolPending(name) }
                    return .modelTurn
                default: continue
                }
            }
            if kind == "response_item" {
                let callID = payload["call_id"] as? String
                switch ptype {
                case "function_call_output", "custom_tool_call_output", "local_shell_call_output":
                    if let callID { resolved.insert(callID) }
                    if pendingCalls.isEmpty { return .modelTurn }
                case "function_call", "custom_tool_call", "local_shell_call":
                    if let callID, !resolved.contains(callID) {
                        pendingCalls[callID] = payload["name"] as? String
                        return .toolPending(payload["name"] as? String)
                    }
                case "message":
                    if payload["role"] as? String == "assistant" { return .assistantText }
                    if payload["role"] as? String == "user" { return .modelTurn }
                case "reasoning":
                    return .modelTurn
                default: continue
                }
            }
        }
        return nil
    }

    public struct Meta: Equatable { public var id: String?; public var cwd: String?; public var start: Date? }

    public static func meta(fromFirstLine line: Substring) -> Meta? {
        guard let obj = parse(line), obj["type"] as? String == "session_meta",
              let p = obj["payload"] as? [String: Any] else { return nil }
        var start: Date?
        if let ts = p["timestamp"] as? String { start = ISO8601.parse(ts) }
        return Meta(id: p["id"] as? String, cwd: p["cwd"] as? String, start: start)
    }
}

enum ISO8601 {
    nonisolated(unsafe) static let frac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    nonisolated(unsafe) static let plain = ISO8601DateFormatter()
    static func parse(_ s: String) -> Date? { frac.date(from: s) ?? plain.date(from: s) }
}

/// Combines every weak signal into one state. Kept pure for testing.
public enum StateResolver {
    public struct Signals: Equatable {
        public var hook: (state: SessionState, at: Date)?
        public var activity: TranscriptActivity?
        public var lastWrite: Date?
        public var cpuBusy: Bool
        /// Most recent start time of any descendant process (tool subprocess).
        public var newestChild: Date?
        public var now: Date

        public init(hook: (state: SessionState, at: Date)? = nil, activity: TranscriptActivity? = nil,
                    lastWrite: Date? = nil, cpuBusy: Bool = false, newestChild: Date? = nil, now: Date = Date()) {
            self.hook = hook
            self.activity = activity
            self.lastWrite = lastWrite
            self.cpuBusy = cpuBusy
            self.newestChild = newestChild
            self.now = now
        }

        public static func == (a: Signals, b: Signals) -> Bool {
            a.hook?.state == b.hook?.state && a.hook?.at == b.hook?.at && a.activity == b.activity
                && a.lastWrite == b.lastWrite && a.cpuBusy == b.cpuBusy && a.newestChild == b.newestChild && a.now == b.now
        }
    }

    public struct Result: Equatable {
        public var state: SessionState
        public var confidence: Confidence
        public var detail: String?
    }

    /// Seconds after the last transcript write during which we assume the agent is still streaming.
    static let streamingGrace: TimeInterval = 3
    /// A transcript stuck mid-turn for this long is treated as abandoned.
    static let staleTurn: TimeInterval = 15 * 60

    public static func resolve(_ s: Signals) -> Result {
        let age = s.lastWrite.map { s.now.timeIntervalSince($0) } ?? .infinity
        let toolRunning: Bool = {
            guard let child = s.newestChild else { return false }
            return child > (s.lastWrite ?? .distantPast).addingTimeInterval(-1)
        }()

        if let hook = s.hook {
            let wroteSinceHook = (s.lastWrite.map { $0 > hook.at.addingTimeInterval(1) }) ?? false
            switch hook.state {
            case .needsApproval:
                // Approved: either the transcript moved on or a tool process started.
                if wroteSinceHook || (s.newestChild.map { $0 > hook.at } ?? false) {
                    return Result(state: .running, confidence: .exact, detail: nil)
                }
                return Result(state: .needsApproval, confidence: .exact, detail: nil)
            case .running:
                // Esc-interrupts fire no hook; trust the transcript once it settles.
                if wroteSinceHook, age > streamingGrace, !s.cpuBusy, !toolRunning,
                   s.activity == .turnEnded {
                    return Result(state: .waiting, confidence: .inferred, detail: nil)
                }
                return Result(state: .running, confidence: .exact, detail: nil)
            case .waiting:
                if wroteSinceHook, s.activity == .modelTurn, age < staleTurn {
                    return Result(state: .running, confidence: .inferred, detail: nil)
                }
                return Result(state: .waiting, confidence: .exact, detail: nil)
            }
        }

        switch s.activity {
        case .approvalRequested(let d):
            return Result(state: .needsApproval, confidence: .exact, detail: d)
        case .toolPending(let name):
            if toolRunning || s.cpuBusy || age < streamingGrace {
                return Result(state: .running, confidence: .inferred, detail: name)
            }
            if age > staleTurn { return Result(state: .waiting, confidence: .inferred, detail: nil) }
            return Result(state: .needsApproval, confidence: .inferred, detail: name)
        case .modelTurn:
            if age < staleTurn || s.cpuBusy { return Result(state: .running, confidence: .inferred, detail: nil) }
            return Result(state: .waiting, confidence: .inferred, detail: nil)
        case .assistantText:
            if age < streamingGrace || s.cpuBusy || toolRunning {
                return Result(state: .running, confidence: .inferred, detail: nil)
            }
            return Result(state: .waiting, confidence: .inferred, detail: nil)
        case .turnEnded:
            return Result(state: s.cpuBusy && age < streamingGrace ? .running : .waiting, confidence: .inferred, detail: nil)
        case nil:
            return Result(state: s.cpuBusy || toolRunning ? .running : .waiting, confidence: .inferred, detail: nil)
        }
    }
}
