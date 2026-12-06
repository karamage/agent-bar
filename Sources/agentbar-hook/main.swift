// agentbar-hook — receives hook events from coding agents and records the
// session state for AgentBar. Foundation only; starts in a few milliseconds.
//
//   Claude Code:  agentbar-hook claude          (payload on stdin)
//   Codex notify: agentbar-hook codex '<json>'  (payload as argument)
//
// It must never interfere with the agent: no output, always exit 0.

import AgentBarCore
import Foundation

let args = CommandLine.arguments
guard args.count >= 2, let agent = AgentKind(rawValue: args[1]) else { exit(0) }

let payload: Data
if args.count >= 3 {
    payload = Data(args[2].utf8)
} else {
    payload = FileHandle.standardInput.readDataToEndOfFile()
}
guard let json = (try? JSONSerialization.jsonObject(with: payload)) as? [String: Any] else { exit(0) }

/// The agent process is our nearest ancestor that classifies as `agent`
/// (hooks run as `agent → sh → shim → agentbar-hook`).
func agentPID() -> Int32? {
    let table = ProcessTable.snapshot()
    for pid in table.ancestors(of: getpid(), limit: 12) {
        guard let a = ProcInspect.arguments(pid: pid),
              let m = AgentClassifier.classify(exec: a.exec, argv: a.argv), m.kind == agent else { continue }
        return pid
    }
    return nil
}

let outcome: HookTranslator.Outcome
switch agent {
case .claude: outcome = HookTranslator.claude(json, pid: agentPID())
case .codex: outcome = HookTranslator.codex(json, pid: agentPID())
case .gemini: outcome = .ignore
}

switch outcome {
case .write(let record): try? HookStore.write(record)
case .remove(let kind, let sid): HookStore.remove(agent: kind, sessionID: sid)
case .ignore: break
}
exit(0)
