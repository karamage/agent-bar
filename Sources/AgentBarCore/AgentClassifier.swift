import Foundation

/// Decides whether a process is a coding agent from its executable path and argv.
/// Pure function so it can be unit tested against real-world command lines.
public enum AgentClassifier {
    /// Process names worth a closer look. Everything else is skipped without
    /// reading argv, which keeps a full scan well under a millisecond.
    public static func isInteresting(comm: String) -> Bool {
        switch comm {
        case "claude", "codex", "gemini", "node", "bun", "deno": return true
        default:
            // Claude Code's native installer names the binary after its version (e.g. "2.1.337").
            return comm.first?.isNumber == true && comm.contains(".")
        }
    }

    public struct Match: Equatable {
        public var kind: AgentKind
        /// Wrappers (node/bun shims) yield to a child process of the same kind.
        public var isWrapper: Bool
    }

    public static func classify(exec: String, argv: [String]) -> Match? {
        let execName = (exec as NSString).lastPathComponent
        let arg0 = argv.first.map { ($0 as NSString).lastPathComponent } ?? execName
        let rest = argv.dropFirst()

        // Subcommands that are not interactive sessions.
        let nonSession: Set<String> = ["mcp", "app-server", "mcp-server", "proto", "login", "logout",
                                       "doctor", "update", "install", "completion", "config"]
        if let first = rest.first, nonSession.contains(first) { return nil }

        let isRuntime = ["node", "bun", "deno"].contains(execName) || ["node", "bun", "deno"].contains(arg0)
        if isRuntime {
            let script = rest.first(where: { !$0.hasPrefix("-") }) ?? ""
            if script.contains("@anthropic-ai/claude-code") || script.hasSuffix("/claude") {
                return Match(kind: .claude, isWrapper: false)
            }
            if script.contains("@openai/codex") || script.hasSuffix("/codex") || script.hasSuffix("codex.js") {
                return Match(kind: .codex, isWrapper: true)
            }
            if script.contains("@google/gemini-cli") || script.hasSuffix("/gemini") {
                return Match(kind: .gemini, isWrapper: false)
            }
            return nil
        }

        if arg0 == "claude" || execName == "claude" || exec.contains("/claude/versions/") {
            return Match(kind: .claude, isWrapper: false)
        }
        if arg0 == "codex" || execName == "codex" {
            return Match(kind: .codex, isWrapper: false)
        }
        if arg0 == "gemini" || execName == "gemini" {
            return Match(kind: .gemini, isWrapper: false)
        }
        return nil
    }
}
