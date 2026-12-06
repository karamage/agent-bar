import Foundation

/// The last thing a hook told us about a session. One small JSON file per
/// session, written atomically by `agentbar-hook` and read by the app.
public struct HookRecord: Codable, Equatable, Sendable {
    public var agent: AgentKind
    public var sessionID: String
    public var event: String
    public var state: SessionState
    public var cwd: String?
    /// PID of the agent process that fired the hook (not the hook's own PID).
    public var pid: Int32?
    public var transcript: String?
    public var detail: String?
    public var timestamp: Double

    public var date: Date { Date(timeIntervalSince1970: timestamp) }
}

public enum HookStore {
    public static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("AgentBar/sessions", isDirectory: true)
    }

    static func fileURL(agent: AgentKind, sessionID: String, in dir: URL = directory) -> URL {
        let safe = sessionID.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) || $0 == "-" ? Character($0) : "_" }
        return dir.appendingPathComponent("\(agent.rawValue)-\(String(safe)).json")
    }

    public static func write(_ record: HookRecord, in dir: URL = directory) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(record)
        try data.write(to: fileURL(agent: record.agent, sessionID: record.sessionID, in: dir), options: .atomic)
    }

    public static func remove(agent: AgentKind, sessionID: String, in dir: URL = directory) {
        try? FileManager.default.removeItem(at: fileURL(agent: agent, sessionID: sessionID, in: dir))
    }

    /// All records, pruning ones whose agent process is gone.
    public static func readAll(in dir: URL = directory, isAlive: (Int32) -> Bool = ProcInspect.isAlive) -> [HookRecord] {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return [] }
        let decoder = JSONDecoder()
        var out: [HookRecord] = []
        for name in names where name.hasSuffix(".json") {
            let url = dir.appendingPathComponent(name)
            guard let data = try? Data(contentsOf: url), let rec = try? decoder.decode(HookRecord.self, from: data) else {
                try? FileManager.default.removeItem(at: url)
                continue
            }
            if let pid = rec.pid, !isAlive(pid) {
                try? FileManager.default.removeItem(at: url)
                continue
            }
            out.append(rec)
        }
        return out
    }
}

/// Translates raw hook payloads into `HookRecord`s.
public enum HookTranslator {
    public enum Outcome: Equatable {
        case write(HookRecord)
        case remove(AgentKind, String)
        case ignore
    }

    /// Claude Code hook payload (stdin JSON).
    /// https://docs.claude.com/en/docs/claude-code/hooks
    public static func claude(_ json: [String: Any], pid: Int32?, now: Date = Date()) -> Outcome {
        guard let sid = json["session_id"] as? String, let event = json["hook_event_name"] as? String else { return .ignore }
        let state: SessionState
        var detail: String?
        switch event {
        case "SessionEnd":
            return .remove(.claude, sid)
        case "SessionStart", "Stop":
            state = .waiting
        case "UserPromptSubmit", "PreToolUse", "PostToolUse", "SubagentStop", "PreCompact":
            state = .running
        case "PermissionRequest":
            state = .needsApproval
            detail = json["tool_name"] as? String
        case "Notification":
            let type = json["notification_type"] as? String
            let message = json["message"] as? String ?? ""
            if type == "permission_prompt" || type == "elicitation_dialog" || message.localizedCaseInsensitiveContains("permission") {
                state = .needsApproval
                detail = Self.toolName(fromPermissionMessage: message)
            } else if type == "idle_prompt" || message.localizedCaseInsensitiveContains("waiting for your input") {
                state = .waiting
            } else {
                return .ignore
            }
        default:
            return .ignore
        }
        return .write(HookRecord(agent: .claude, sessionID: sid, event: event, state: state,
                                 cwd: json["cwd"] as? String, pid: pid,
                                 transcript: json["transcript_path"] as? String,
                                 detail: detail, timestamp: now.timeIntervalSince1970))
    }

    /// Codex `notify` payload (argv[1] JSON), e.g. `{"type":"agent-turn-complete","thread-id":...}`.
    public static func codex(_ json: [String: Any], pid: Int32?, now: Date = Date()) -> Outcome {
        guard let type = json["type"] as? String else { return .ignore }
        let sid = (json["thread-id"] as? String) ?? (json["thread_id"] as? String) ?? pid.map { "pid\($0)" } ?? "unknown"
        let state: SessionState
        switch type {
        case "agent-turn-complete": state = .waiting
        case let t where t.contains("approval"): state = .needsApproval
        default: return .ignore
        }
        return .write(HookRecord(agent: .codex, sessionID: sid, event: type, state: state,
                                 cwd: json["cwd"] as? String, pid: pid, transcript: nil,
                                 detail: nil, timestamp: now.timeIntervalSince1970))
    }

    /// "Claude needs your permission to use Bash" → "Bash"
    static func toolName(fromPermissionMessage message: String) -> String? {
        guard let r = message.range(of: "permission to use ") else { return nil }
        let tail = message[r.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        return tail.isEmpty ? nil : tail
    }
}
