import Foundation
import Testing
@testable import AgentBarCore

@Suite struct ClassifierTests {
    @Test func claudeNative() {
        #expect(AgentClassifier.classify(exec: "/Users/me/.local/share/claude/versions/2.1.337", argv: ["claude"])?.kind == .claude)
        #expect(AgentClassifier.classify(exec: "/opt/homebrew/bin/claude", argv: ["claude", "--resume"])?.kind == .claude)
    }

    @Test func claudeViaNode() {
        let m = AgentClassifier.classify(exec: "/usr/local/bin/node",
                                         argv: ["node", "/usr/local/lib/node_modules/@anthropic-ai/claude-code/cli.js"])
        #expect(m?.kind == .claude)
    }

    @Test func codexWrapperAndNative() {
        let wrapper = AgentClassifier.classify(exec: "/usr/local/bin/node", argv: ["node", "/usr/local/bin/codex"])
        #expect(wrapper == .init(kind: .codex, isWrapper: true))
        #expect(AgentClassifier.classify(exec: "/x/codex", argv: ["codex"]) == .init(kind: .codex, isWrapper: false))
    }

    @Test func ignoresDaemonsAndSubcommands() {
        #expect(AgentClassifier.classify(exec: "/x/codex", argv: ["codex", "app-server"]) == nil)
        #expect(AgentClassifier.classify(exec: "/x/claude", argv: ["claude", "mcp", "serve"]) == nil)
        #expect(AgentClassifier.classify(exec: "/usr/bin/node", argv: ["node", "server.js"]) == nil)
        #expect(AgentClassifier.classify(exec: "/bin/zsh", argv: ["-zsh"]) == nil)
    }

    @Test func interestingNames() {
        #expect(AgentClassifier.isInteresting(comm: "claude"))
        #expect(AgentClassifier.isInteresting(comm: "2.1.337"))
        #expect(!AgentClassifier.isInteresting(comm: "zsh"))
        #expect(!AgentClassifier.isInteresting(comm: "Safari"))
    }
}

@Suite struct GitTests {
    @Test func head() {
        #expect(GitInspector.parseHEAD("ref: refs/heads/feat/x\n") == "feat/x")
        #expect(GitInspector.parseHEAD("3f2a9c1d0e8b7a6f5e4d3c2b1a0f9e8d7c6b5a4f") == "3f2a9c1")
    }

    @Test func worktreeGitdir() {
        #expect(GitInspector.parseGitdir("gitdir: /src/app/.git/worktrees/app-fix\n", relativeTo: "/src/app-fix")
            == "/src/app/.git/worktrees/app-fix")
        #expect(GitInspector.repoName(fromWorktreeGitdir: "/src/app/.git/worktrees/app-fix") == "app")
        #expect(GitInspector.repoName(fromWorktreeGitdir: "/src/app.git/worktrees/w1") == "app")
    }

    @Test func linkedWorktreeOnDisk() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("agentbar-git-\(UUID().uuidString)")
        let main = root.appendingPathComponent("repo"), wt = root.appendingPathComponent("repo-feature")
        let gitdir = main.appendingPathComponent(".git/worktrees/repo-feature")
        try FileManager.default.createDirectory(at: gitdir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: wt.appendingPathComponent("Sources"), withIntermediateDirectories: true)
        try "ref: refs/heads/feature/login\n".write(to: gitdir.appendingPathComponent("HEAD"), atomically: true, encoding: .utf8)
        try "gitdir: \(gitdir.path)\n".write(to: wt.appendingPathComponent(".git"), atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: root) }

        let ctx = GitInspector().context(for: wt.appendingPathComponent("Sources").path)
        #expect(ctx?.repoName == "repo")
        #expect(ctx?.branch == "feature/login")
        #expect(ctx?.isLinkedWorktree == true)
        #expect(ctx?.worktreeName == "repo-feature")
    }
}

@Suite struct TranscriptTests {
    func lines(_ s: String...) -> [Substring] { s.map { Substring($0) } }

    @Test func claudeToolPending() {
        let a = ClaudeTranscript.activity(from: lines(
            #"{"type":"user","message":{"role":"user","content":"fix the bug"}}"#,
            #"{"type":"assistant","message":{"content":[{"type":"text","text":"Running tests"},{"type":"tool_use","name":"Bash","input":{}}]}}"#,
            #"{"type":"last-prompt","x":1}"#))
        #expect(a == .toolPending("Bash"))
    }

    @Test func claudeToolResultMeansModelTurn() {
        let a = ClaudeTranscript.activity(from: lines(
            #"{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read"}]}}"#,
            #"{"type":"user","message":{"content":[{"type":"tool_result","content":"ok"}]}}"#))
        #expect(a == .modelTurn)
    }

    @Test func claudeStopReason() {
        #expect(ClaudeTranscript.activity(from: lines(
            #"{"type":"assistant","message":{"stop_reason":"tool_use","content":[{"type":"text","text":"Let me check"}]}}"#)) == .modelTurn)
        #expect(ClaudeTranscript.activity(from: lines(
            #"{"type":"assistant","message":{"stop_reason":"end_turn","content":[{"type":"text","text":"Done."}]}}"#)) == .turnEnded)
    }

    @Test func claudeInterrupt() {
        let a = ClaudeTranscript.activity(from: lines(
            #"{"type":"user","message":{"content":[{"type":"text","text":"[Request interrupted by user]"}]}}"#))
        #expect(a == .turnEnded)
    }

    @Test func claudeIgnoresSidechains() {
        let a = ClaudeTranscript.activity(from: lines(
            #"{"type":"assistant","message":{"content":[{"type":"text","text":"Done."}]}}"#,
            #"{"type":"assistant","isSidechain":true,"message":{"content":[{"type":"tool_use","name":"Grep"}]}}"#))
        #expect(a == .assistantText)
    }

    @Test func claudeBashModeIsNotAModelTurn() {
        // `!` commands run without the model; Claude Code logs them as user lines.
        let a = ClaudeTranscript.activity(from: lines(
            #"{"type":"assistant","message":{"stop_reason":"end_turn","content":[{"type":"text","text":"Done."}]}}"#,
            #"{"type":"user","isMeta":true,"message":{"content":"<local-command-caveat>Caveat</local-command-caveat>"}}"#,
            #"{"type":"user","message":{"content":"<bash-input>ls</bash-input>"}}"#,
            #"{"type":"user","message":{"content":"<bash-stdout>a b</bash-stdout><bash-stderr></bash-stderr>"}}"#,
            #"{"type":"last-prompt","x":1}"#))
        #expect(a == .turnEnded)
    }

    @Test func claudeIdleCompactionEndsTurn() {
        let compacted = [
            #"{"type":"assistant","message":{"stop_reason":"end_turn","content":[{"type":"text","text":"Done."}]}}"#,
            #"{"type":"system","subtype":"compact_boundary","compactMetadata":{"trigger":"auto"}}"#,
            #"{"type":"user","isCompactSummary":true,"message":{"content":"This session is being continued..."}}"#,
        ]
        // Mid-turn auto-compaction: the model continues afterwards.
        #expect(ClaudeTranscript.activity(from: compacted.map { Substring($0) }) == .modelTurn)
        // Compaction while the user is away leaves the session idle.
        let idle = compacted + [#"{"type":"system","subtype":"informational","content":"Compacted while idle","tag":"compacted_while_away"}"#]
        #expect(ClaudeTranscript.activity(from: idle.map { Substring($0) }) == .turnEnded)
        // A prompt sent after that starts a new turn.
        let resumed = idle + [#"{"type":"user","message":{"content":"next task"}}"#]
        #expect(ClaudeTranscript.activity(from: resumed.map { Substring($0) }) == .modelTurn)
    }

    @Test func claudeTranscriptFromSessionFile() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let dir = home.appendingPathComponent(".claude/sessions")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try #"{"pid":42,"sessionId":"abc-123","cwd":"/w/app","status":"idle"}"#
            .write(to: dir.appendingPathComponent("42.json"), atomically: true, encoding: .utf8)
        #expect(ClaudeTranscript.transcriptPath(pid: 42, home: home.path)
            == "\(home.path)/.claude/projects/-w-app/abc-123.jsonl")
        #expect(ClaudeTranscript.transcriptPath(pid: 43, home: home.path) == nil)
    }

    @Test func claudeProjectDir() {
        #expect(ClaudeTranscript.projectDirectory(for: "/Users/me/my.app/x_y", home: "/Users/me")
            == "/Users/me/.claude/projects/-Users-me-my-app-x-y")
    }

    @Test func codexStates() {
        #expect(CodexRollout.activity(from: lines(
            #"{"type":"event_msg","payload":{"type":"task_started"}}"#,
            #"{"type":"response_item","payload":{"type":"reasoning"}}"#,
            #"{"type":"event_msg","payload":{"type":"task_complete"}}"#)) == .turnEnded)
        #expect(CodexRollout.activity(from: lines(
            #"{"type":"event_msg","payload":{"type":"task_started"}}"#,
            #"{"type":"response_item","payload":{"type":"function_call","name":"shell","call_id":"c1"}}"#)) == .toolPending("shell"))
        #expect(CodexRollout.activity(from: lines(
            #"{"type":"response_item","payload":{"type":"function_call","name":"shell","call_id":"c1"}}"#,
            #"{"type":"response_item","payload":{"type":"function_call_output","call_id":"c1"}}"#)) == .modelTurn)
        #expect(CodexRollout.activity(from: lines(
            #"{"type":"event_msg","payload":{"type":"exec_approval_request","command":"rm -rf build"}}"#)) == .approvalRequested("rm -rf build"))
    }

    @Test func codexMeta() {
        let m = CodexRollout.meta(fromFirstLine: #"{"timestamp":"2026-11-24T08:28:20.332Z","type":"session_meta","payload":{"id":"abc","timestamp":"2026-11-24T08:28:19.874Z","cwd":"/w"}}"#)
        #expect(m?.cwd == "/w")
        #expect(m?.id == "abc")
        #expect(m?.start != nil)
    }
}

@Suite struct ResolverTests {
    let now = Date(timeIntervalSince1970: 10_000)
    func ago(_ s: TimeInterval) -> Date { now.addingTimeInterval(-s) }

    @Test func pendingToolWithoutActivityNeedsApproval() {
        let r = StateResolver.resolve(.init(activity: .toolPending("Bash"), lastWrite: ago(20), now: now))
        #expect(r.state == .needsApproval)
        #expect(r.detail == "Bash")
    }

    @Test func pendingToolWithChildProcessIsRunning() {
        let r = StateResolver.resolve(.init(activity: .toolPending("Bash"), lastWrite: ago(20), newestChild: ago(19), now: now))
        #expect(r.state == .running)
    }

    @Test func oldChildDoesNotCount() {
        // An MCP server started at launch is not a running tool.
        let r = StateResolver.resolve(.init(activity: .toolPending("Bash"), lastWrite: ago(20), newestChild: ago(600), now: now))
        #expect(r.state == .needsApproval)
    }

    @Test func freshAssistantTextIsStreaming() {
        #expect(StateResolver.resolve(.init(activity: .assistantText, lastWrite: ago(1), now: now)).state == .running)
        #expect(StateResolver.resolve(.init(activity: .assistantText, lastWrite: ago(30), now: now)).state == .waiting)
    }

    @Test func hookApprovalClearsWhenTranscriptMoves() {
        let pending = StateResolver.resolve(.init(hook: (.needsApproval, ago(10)), lastWrite: ago(12), now: now))
        #expect(pending.state == .needsApproval)
        #expect(pending.confidence == .exact)
        let approved = StateResolver.resolve(.init(hook: (.needsApproval, ago(10)), lastWrite: ago(2), now: now))
        #expect(approved.state == .running)
    }

    @Test func hookRunningFallsBackOnInterrupt() {
        let r = StateResolver.resolve(.init(hook: (.running, ago(60)), activity: .turnEnded, lastWrite: ago(30), now: now))
        #expect(r.state == .waiting)
    }

    @Test func staleTurnIsWaiting() {
        #expect(StateResolver.resolve(.init(activity: .modelTurn, lastWrite: ago(3600), now: now)).state == .waiting)
    }
}

@Suite struct HookTests {
    @Test func permissionRequest() {
        let out = HookTranslator.claude(["session_id": "s1", "hook_event_name": "PermissionRequest", "tool_name": "Edit", "cwd": "/w"],
                                        pid: 42, now: Date(timeIntervalSince1970: 5))
        guard case .write(let rec) = out else { Issue.record("expected write"); return }
        #expect(rec.state == .needsApproval)
        #expect(rec.detail == "Edit")
        #expect(rec.pid == 42)
    }

    @Test func notificationTypes() {
        guard case .write(let a) = HookTranslator.claude(["session_id": "s", "hook_event_name": "Notification",
                                                          "message": "Claude needs your permission to use Bash"], pid: 1)
        else { Issue.record("expected write"); return }
        #expect(a.state == .needsApproval)
        #expect(a.detail == "Bash")
        guard case .write(let b) = HookTranslator.claude(["session_id": "s", "hook_event_name": "Notification",
                                                          "notification_type": "idle_prompt", "message": "x"], pid: 1)
        else { Issue.record("expected write"); return }
        #expect(b.state == .waiting)
        #expect(HookTranslator.claude(["session_id": "s", "hook_event_name": "Notification", "message": "auth ok"], pid: 1) == .ignore)
    }

    @Test func sessionEndRemoves() {
        #expect(HookTranslator.claude(["session_id": "s", "hook_event_name": "SessionEnd"], pid: 1) == .remove(.claude, "s"))
    }

    @Test func codexNotify() {
        guard case .write(let r) = HookTranslator.codex(["type": "agent-turn-complete", "thread-id": "t1"], pid: 9)
        else { Issue.record("expected write"); return }
        #expect(r.state == .waiting)
        #expect(r.sessionID == "t1")
    }

    @Test func storeRoundTripPrunesDeadSessions() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("agentbar-store-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let alive = HookRecord(agent: .claude, sessionID: "a/b", event: "Stop", state: .waiting, cwd: "/w", pid: 1,
                               transcript: nil, detail: nil, timestamp: 1)
        var dead = alive
        dead.sessionID = "dead"
        dead.pid = 2
        try HookStore.write(alive, in: dir)
        try HookStore.write(dead, in: dir)
        let read = HookStore.readAll(in: dir, isAlive: { $0 == 1 })
        #expect(read == [alive])
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).count == 1)
    }
}

@Suite struct InstallerTests {
    @Test func installPreservesUserHooksAndIsIdempotent() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("settings-\(UUID().uuidString).json")
        defer {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: url.appendingPathExtension("agentbar-backup"))
        }
        let original: [String: Any] = [
            "model": "opus",
            "hooks": ["Stop": [["matcher": "", "hooks": [["type": "command", "command": "say done"]]]]],
        ]
        try JSONSerialization.data(withJSONObject: original).write(to: url)

        let installer = ClaudeHookInstaller(settingsURL: url, hookCommand: "/Users/me/.agentbar/bin/agentbar-hook")
        #expect(!installer.isInstalled)
        try installer.install()
        try installer.install()
        #expect(installer.isInstalled)

        let root = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        #expect(root["model"] as? String == "opus")
        let stop = (root["hooks"] as! [String: Any])["Stop"] as! [[String: Any]]
        #expect(stop.count == 2) // user's hook + ours, no duplicates

        try installer.uninstall()
        #expect(!installer.isInstalled)
        let after = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        let stopAfter = (after["hooks"] as! [String: Any])["Stop"] as! [[String: Any]]
        #expect(stopAfter.count == 1)
        #expect((after["hooks"] as! [String: Any])["PermissionRequest"] == nil)
    }

    @Test func shimNeverFails() {
        let script = HookShim.script(binary: "/Apps/Agent Bar's.app/Contents/MacOS/agentbar-hook")
        #expect(script.contains("exit 0"))
        #expect(script.contains(#"'/Apps/Agent Bar'\''s.app/Contents/MacOS/agentbar-hook'"#))
    }
}

@Suite struct ProcessTableTests {
    @Test func snapshotSeesOurselves() {
        let table = ProcessTable.snapshot()
        let me = getpid()
        #expect(table.rows[me] != nil)
        #expect(table.ancestors(of: me).contains(getppid()))
        #expect(ProcInspect.cwd(pid: me) != nil)
        #expect(ProcInspect.cpuNanos(pid: me) ?? 0 > 0)
        #expect(ProcInspect.arguments(pid: me)?.exec.isEmpty == false)
    }
}

@Suite struct CatPoseTests {
    @Test func priority() {
        var summary = SessionSummary([])
        #expect(CatPose(summary) == .away)
        summary.waiting = 8
        #expect(CatPose(summary) == .sleeping)
        summary.running = 2
        #expect(CatPose(summary) == .typing)
        summary.needsApproval = 1
        #expect(CatPose(summary) == .calling)
        summary.running = 0
        #expect(CatPose(summary) == .calling)
    }

    @Test func animationBudget() {
        #expect(CatPose.away.interval == nil)
        for pose in CatPose.allCases where pose != .away {
            #expect(pose.frames > 1)
            #expect((pose.interval ?? 0) >= 0.125)
        }
    }
}
