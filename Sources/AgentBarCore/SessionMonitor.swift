import Foundation

/// Produces the current list of agent sessions. Not thread-safe: drive it from
/// a single serial queue. A full refresh is one sysctl, a handful of
/// `proc_pidinfo` calls and a few tail reads — typically well under 5 ms.
public final class SessionMonitor {
    private struct Memory {
        var state: SessionState
        var since: Date
        var cpu: UInt64
        var cpuAt: Date
        var transcript: String?
        var transcriptCheckedAt: Date
        var waitingCandidate: Date?
    }

    /// Seconds an inferred "waiting" must persist after "running" before it is shown.
    static let waitingDebounce: TimeInterval = 4

    private let git = GitInspector()
    private var memory: [String: Memory] = [:]
    private var codexMeta: [String: CodexRollout.Meta] = [:]
    private let fm = FileManager.default
    private let home: String
    private let hookDirectory: URL

    /// CPU share above which a process counts as busy.
    public var busyThreshold: Double = 0.03

    public init(home: String = NSHomeDirectory(), hookDirectory: URL = HookStore.directory) {
        self.home = home
        self.hookDirectory = hookDirectory
    }

    public func refresh(now: Date = Date()) -> [AgentSession] {
        let table = ProcessTable.snapshot()
        let candidates = findAgents(in: table)
        let hooks = HookStore.readAll(in: hookDirectory)
        var hookByPID: [Int32: HookRecord] = [:]
        for h in hooks {
            guard let pid = h.pid else { continue }
            if let old = hookByPID[pid], old.timestamp > h.timestamp { continue }
            hookByPID[pid] = h
        }

        var claimed = Set<String>()
        // Claude Code names each live process's transcript; reserve those before guessing for the rest.
        var pinned: [Int32: String] = [:]
        for c in candidates where c.kind == .claude && hookByPID[c.row.pid]?.transcript == nil {
            if let path = ClaudeTranscript.transcriptPath(pid: c.row.pid, home: home) {
                pinned[c.row.pid] = path
                claimed.insert(path)
            }
        }
        var sessions: [AgentSession] = []
        // Oldest first so that when two agents share a cwd, the older one claims the older transcript.
        for c in candidates.sorted(by: { $0.row.startedAt < $1.row.startedAt }) {
            let pid = c.row.pid
            let key = "\(c.kind.rawValue)-\(pid)"
            let cwd = ProcInspect.cwd(pid: pid) ?? hookByPID[pid]?.cwd ?? home
            var mem = memory[key] ?? Memory(state: .waiting, since: now, cpu: 0, cpuAt: .distantPast,
                                            transcript: nil, transcriptCheckedAt: .distantPast, waitingCandidate: nil)

            // CPU share since the previous refresh.
            var busy = false
            if let cpu = ProcInspect.cpuNanos(pid: pid) {
                let wall = now.timeIntervalSince(mem.cpuAt)
                if wall > 0, wall < 60, cpu >= mem.cpu {
                    busy = Double(cpu - mem.cpu) / 1e9 / wall > busyThreshold
                }
                mem.cpu = cpu
                mem.cpuAt = now
            }

            let hook = hookByPID[pid]
            var transcript: String? = hook?.transcript
            if transcript == nil, let path = pinned[pid] {
                transcript = FileStat.mtime(path) != nil ? path : nil
            } else if transcript == nil {
                if mem.transcript == nil || now.timeIntervalSince(mem.transcriptCheckedAt) > 8 {
                    mem.transcript = locateTranscript(kind: c.kind, cwd: cwd, start: c.row.startedAt, claimed: claimed)
                    mem.transcriptCheckedAt = now
                }
                transcript = mem.transcript
            }
            if let t = transcript { claimed.insert(t) }

            var activity: TranscriptActivity?
            var lastWrite: Date?
            if let t = transcript {
                (lastWrite, activity) = readActivity(path: t, kind: c.kind)
            } else if c.kind != .gemini {
                // Claude Code and Codex log every turn, so no transcript means no turn has started.
                // Their MCP servers and background helpers are child processes, not work.
                activity = .turnEnded
            }

            let signals = StateResolver.Signals(
                hook: hook.map { ($0.state, $0.date) },
                activity: activity, lastWrite: lastWrite, cpuBusy: busy,
                newestChild: table.newestDescendantStart(of: pid), now: now)
            var result = StateResolver.resolve(signals)

            // Inferred running → waiting must hold for a moment before we believe it;
            // a brief pause between streaming and a tool call shouldn't fire "done".
            if result.state == .waiting, result.confidence == .inferred, mem.state == .running {
                let since = mem.waitingCandidate ?? now
                mem.waitingCandidate = since
                if now.timeIntervalSince(since) < Self.waitingDebounce {
                    result = StateResolver.Result(state: .running, confidence: .inferred, detail: nil)
                }
            } else {
                mem.waitingCandidate = nil
            }

            if result.state != mem.state {
                mem.state = result.state
                mem.since = memory[key] == nil ? (lastWrite ?? now) : now
            } else if memory[key] == nil {
                mem.since = lastWrite.map { min($0, now) } ?? c.row.startedAt
            }
            memory[key] = mem

            let detail = result.state == .needsApproval ? (hook?.detail ?? result.detail) : nil
            sessions.append(AgentSession(
                kind: c.kind, pid: pid, cwd: cwd,
                tty: c.row.tdev.flatMap(ProcInspect.ttyName),
                startedAt: c.row.startedAt, state: result.state, stateSince: mem.since,
                confidence: result.confidence, git: git.context(for: cwd), detail: detail,
                sessionID: hook?.sessionID))
        }

        let live = Set(sessions.map(\.id))
        memory = memory.filter { live.contains($0.key) }
        return sessions.sorted {
            if $0.state != $1.state { return $0.state < $1.state }
            return $0.startedAt > $1.startedAt
        }
    }

    // MARK: - Transcript activity (cached on mtime + size)

    private struct ActivityCache { var mtime: Date; var size: UInt64; var activity: TranscriptActivity? }
    private var activityCache: [String: ActivityCache] = [:]

    private func readActivity(path: String, kind: AgentKind) -> (Date?, TranscriptActivity?) {
        var st = stat()
        guard stat(path, &st) == 0 else { return (nil, nil) }
        let mtime = Date(timeIntervalSince1970: TimeInterval(st.st_mtimespec.tv_sec) + TimeInterval(st.st_mtimespec.tv_nsec) / 1e9)
        let size = UInt64(st.st_size)
        if let c = activityCache[path], c.mtime == mtime, c.size == size { return (mtime, c.activity) }
        // Most turns resolve in the last few KB; widen only when needed (huge tool outputs).
        var activity: TranscriptActivity?
        for window in [16 * 1024, 256 * 1024] {
            let lines = TailReader.lines(at: path, maxBytes: window)
            activity = kind == .codex ? CodexRollout.activity(from: lines) : ClaudeTranscript.activity(from: lines)
            if activity != nil || size <= UInt64(window) { break }
        }
        activityCache[path] = ActivityCache(mtime: mtime, size: size, activity: activity)
        if activityCache.count > 64 { activityCache.removeAll(keepingCapacity: true) }
        return (mtime, activity)
    }

    // MARK: - Discovery

    struct Candidate { var row: ProcessInfoRow; var kind: AgentKind }

    private var argvCache: [Int32: (start: Date, match: AgentClassifier.Match?)] = [:]

    func findAgents(in table: ProcessTable) -> [Candidate] {
        var found: [Int32: (Candidate, Bool)] = [:]
        var seen = Set<Int32>()
        for row in table.rows.values {
            // Interactive sessions own a terminal; this skips daemons and app-server helpers.
            guard row.tdev != nil, AgentClassifier.isInteresting(comm: row.comm) else { continue }
            seen.insert(row.pid)
            let match: AgentClassifier.Match?
            if let cached = argvCache[row.pid], cached.start == row.startedAt {
                match = cached.match
            } else {
                let args = ProcInspect.arguments(pid: row.pid)
                match = args.flatMap { AgentClassifier.classify(exec: $0.exec, argv: $0.argv) }
                argvCache[row.pid] = (row.startedAt, match)
            }
            if let match { found[row.pid] = (Candidate(row: row, kind: match.kind), match.isWrapper) }
        }
        argvCache = argvCache.filter { seen.contains($0.key) }

        // Drop wrappers whose descendant is the real agent, and children of a
        // same-kind agent that are just re-execs (e.g. node → native binary).
        var result: [Candidate] = []
        for (pid, (cand, _)) in found {
            let ancestors = table.ancestors(of: pid, limit: 4)
            let shadowedByParent = ancestors.contains { a in
                guard let (p, wrapper) = found[a] else { return false }
                return p.kind == cand.kind && !wrapper && table.rows[a]?.tdev == cand.row.tdev
                    && Self.isReexec(parent: p.row, child: cand.row)
            }
            if shadowedByParent { continue }
            let isWrapperWithChild = found[pid]!.1 && found.contains { other in
                other.value.0.kind == cand.kind && other.key != pid && table.ancestors(of: other.key, limit: 4).contains(pid)
            }
            if isWrapperWithChild { continue }
            result.append(cand)
        }
        return result
    }

    /// A child started within a second of its same-kind parent is a re-exec, not a nested session.
    static func isReexec(parent: ProcessInfoRow, child: ProcessInfoRow) -> Bool {
        abs(child.startedAt.timeIntervalSince(parent.startedAt)) < 1.5
    }

    // MARK: - Transcripts

    private func locateTranscript(kind: AgentKind, cwd: String, start: Date, claimed: Set<String>) -> String? {
        switch kind {
        case .claude:
            let dir = ClaudeTranscript.projectDirectory(for: cwd, home: home)
            return newestFile(in: [dir], ext: "jsonl", after: start.addingTimeInterval(-5), claimed: claimed)
        case .codex:
            return locateCodexRollout(cwd: cwd, start: start, claimed: claimed)
        case .gemini:
            return nil
        }
    }

    private func newestFile(in dirs: [String], ext: String, after: Date, claimed: Set<String>,
                            filter: ((String) -> Bool)? = nil) -> String? {
        var best: (String, Date)?
        for dir in dirs {
            guard let names = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in names where name.hasSuffix("." + ext) {
                let path = "\(dir)/\(name)"
                if claimed.contains(path) { continue }
                guard let m = FileStat.mtime(path), m >= after else { continue }
                if let filter, !filter(path) { continue }
                if best == nil || m > best!.1 { best = (path, m) }
            }
        }
        return best?.0
    }

    private func locateCodexRollout(cwd: String, start: Date, claimed: Set<String>) -> String? {
        let cal = Calendar.current
        var days: [Date] = []
        var d = cal.startOfDay(for: start)
        let today = cal.startOfDay(for: Date())
        while d <= today, days.count < 8 { days.append(d); d = cal.date(byAdding: .day, value: 1, to: d)! }
        if days.count >= 8 { days = Array(days.suffix(3)) }
        let dirs = days.map { day -> String in
            let c = cal.dateComponents([.year, .month, .day], from: day)
            return String(format: "%@/.codex/sessions/%04d/%02d/%02d", home, c.year!, c.month!, c.day!)
        }
        return newestFile(in: dirs, ext: "jsonl", after: start.addingTimeInterval(-5), claimed: claimed) { path in
            let meta: CodexRollout.Meta?
            if let m = self.codexMeta[path] { meta = m } else {
                meta = TailReader.firstLine(at: path).flatMap(CodexRollout.meta(fromFirstLine:))
                if let meta {
                    if self.codexMeta.count > 512 { self.codexMeta.removeAll(keepingCapacity: true) }
                    self.codexMeta[path] = meta
                }
            }
            return meta?.cwd == cwd
        }
    }
}
