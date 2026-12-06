import AgentBarCore
import AppKit

/// Brings the terminal that hosts an agent to the front, down to the exact tab
/// where the terminal exposes it (Terminal.app, iTerm2).
enum TerminalFocus {
    static let knownTerminals = [
        "com.mitchellh.ghostty", "com.googlecode.iterm2", "com.apple.Terminal", "dev.warp.Warp-Stable",
        "net.kovidgoyal.kitty", "com.github.wez.wezterm", "io.alacritty", "com.manaflow.cmux",
        "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92", "dev.zed.Zed", "co.zeit.hyper",
    ]

    /// The GUI app that owns `pid`, found by walking up the process tree.
    static func hostApp(for pid: Int32) -> NSRunningApplication? {
        let table = ProcessTable.snapshot()
        for ancestor in table.ancestors(of: pid, limit: 24) {
            if let app = NSRunningApplication(processIdentifier: ancestor), app.activationPolicy == .regular {
                return app
            }
        }
        return nil
    }

    static func focus(_ session: AgentSession) {
        let app = hostApp(for: session.pid)
            // tmux/screen detach the agent from its terminal; fall back to any running terminal.
            ?? knownTerminals.lazy.compactMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0).first }.first

        if let tty = session.tty, let id = app?.bundleIdentifier {
            switch id {
            case "com.apple.Terminal": runAppleScript(terminalScript(tty: tty))
            case "com.googlecode.iterm2": runAppleScript(itermScript(tty: tty))
            default: break
            }
        }
        app?.activate(from: NSRunningApplication.current, options: [])
        if app?.isActive == false { app?.activate() }
    }

    private static func runAppleScript(_ source: String) {
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
    }

    static func terminalScript(tty: String) -> String {
        """
        tell application "Terminal"
          repeat with w in windows
            repeat with t in tabs of w
              if tty of t is "/dev/\(tty)" then
                set selected of t to true
                set index of w to 1
                return
              end if
            end repeat
          end repeat
        end tell
        """
    }

    static func itermScript(tty: String) -> String {
        """
        tell application "iTerm2"
          repeat with w in windows
            repeat with t in tabs of w
              repeat with s in sessions of t
                if tty of s is "/dev/\(tty)" then
                  select w
                  select t
                  select s
                  return
                end if
              end repeat
            end repeat
          end repeat
        end tell
        """
    }
}
