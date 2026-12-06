import Foundation

/// Adds/removes AgentBar's entries in `~/.claude/settings.json` without
/// touching anything else in the file. A backup is written before each change.
public struct ClaudeHookInstaller {
    public static let events = ["SessionStart", "UserPromptSubmit", "PermissionRequest", "Notification", "Stop", "SessionEnd"]
    /// Marker used to recognise our own entries.
    public static let marker = "agentbar-hook"

    public var settingsURL: URL
    public var hookCommand: String

    public init(settingsURL: URL = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".claude/settings.json"),
                hookCommand: String) {
        self.settingsURL = settingsURL
        self.hookCommand = hookCommand
    }

    public var isInstalled: Bool {
        guard let root = try? load(), let hooks = root["hooks"] as? [String: Any] else { return false }
        return Self.events.allSatisfy { event in
            (hooks[event] as? [[String: Any]] ?? []).contains(where: Self.isOurs)
        }
    }

    public func install() throws {
        var root = try load()
        var hooks = root["hooks"] as? [String: Any] ?? [:]
        for event in Self.events {
            var groups = (hooks[event] as? [[String: Any]] ?? []).filter { !Self.isOurs($0) }
            groups.append(["matcher": "", "hooks": [["type": "command", "command": "\(hookCommand) claude", "timeout": 5]]])
            hooks[event] = groups
        }
        root["hooks"] = hooks
        try save(root)
    }

    public func uninstall() throws {
        var root = try load()
        guard var hooks = root["hooks"] as? [String: Any] else { return }
        for (event, value) in hooks {
            guard let groups = value as? [[String: Any]] else { continue }
            let kept = groups.filter { !Self.isOurs($0) }
            hooks[event] = kept.isEmpty ? nil : kept
        }
        root["hooks"] = hooks.isEmpty ? nil : hooks
        try save(root)
    }

    static func isOurs(_ group: [String: Any]) -> Bool {
        (group["hooks"] as? [[String: Any]] ?? []).contains { ($0["command"] as? String)?.contains(marker) == true }
    }

    private func load() throws -> [String: Any] {
        guard let data = try? Data(contentsOf: settingsURL), !data.isEmpty else { return [:] }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return obj
    }

    private func save(_ root: [String: Any]) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if fm.fileExists(atPath: settingsURL.path) {
            let backup = settingsURL.appendingPathExtension("agentbar-backup")
            try? fm.removeItem(at: backup)
            try? fm.copyItem(at: settingsURL, to: backup)
        }
        let data = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try data.write(to: settingsURL, options: .atomic)
    }
}

/// A tiny shell shim at a stable path, so hooks survive the app being moved or updated.
public enum HookShim {
    public static var url: URL {
        URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".agentbar/bin/agentbar-hook")
    }

    public static func script(binary: String) -> String {
        """
        #!/bin/sh
        # Installed by AgentBar. Forwards agent hook events to the menu bar app.
        # Always exits 0 so a missing app can never block your agent.
        B='\(binary.replacingOccurrences(of: "'", with: "'\\''"))'
        [ -x "$B" ] && "$B" "$@" >/dev/null 2>&1
        exit 0

        """
    }

    /// Writes the shim if it is missing or points at a different binary.
    @discardableResult
    public static func ensure(binary: String) throws -> URL {
        let fm = FileManager.default
        let contents = script(binary: binary)
        if (try? String(contentsOf: url, encoding: .utf8)) != contents {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try contents.write(to: url, atomically: true, encoding: .utf8)
        }
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return url
    }
}
