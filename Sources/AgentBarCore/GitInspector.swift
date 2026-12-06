import Foundation

/// Reads git metadata straight from disk. No `git` subprocess, so it costs a
/// couple of `stat`s and two tiny file reads per directory.
public final class GitInspector {
    private struct Entry {
        var context: GitContext?
        var headPath: String?
        var headMTime: Date?
    }

    private var cache: [String: Entry] = [:]
    private let fm = FileManager.default

    public init() {}

    public func context(for cwd: String) -> GitContext? {
        if let e = cache[cwd] {
            // Branch switches rewrite HEAD; re-read only when its mtime moves.
            guard let head = e.headPath else { return e.context }
            if mtime(head) == e.headMTime { return e.context }
        }
        let entry = resolve(cwd)
        cache[cwd] = entry
        if cache.count > 128 { cache.removeAll(keepingCapacity: true) }
        return entry.context
    }

    private func mtime(_ path: String) -> Date? { FileStat.mtime(path) }

    private func resolve(_ cwd: String) -> Entry {
        var dir = cwd
        for _ in 0..<64 {
            let dotGit = (dir as NSString).appendingPathComponent(".git")
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: dotGit, isDirectory: &isDir) {
                if isDir.boolValue {
                    let head = (dotGit as NSString).appendingPathComponent("HEAD")
                    let ctx = GitContext(repoName: (dir as NSString).lastPathComponent,
                                         branch: Self.branch(fromHEAD: head),
                                         isLinkedWorktree: false, worktreeRoot: dir)
                    return Entry(context: ctx, headPath: head, headMTime: mtime(head))
                }
                // Linked worktree: `.git` is a file containing "gitdir: <main>/.git/worktrees/<name>".
                if let text = try? String(contentsOfFile: dotGit, encoding: .utf8),
                   let gitdir = Self.parseGitdir(text, relativeTo: dir) {
                    let head = (gitdir as NSString).appendingPathComponent("HEAD")
                    let repo = Self.repoName(fromWorktreeGitdir: gitdir) ?? (dir as NSString).lastPathComponent
                    let ctx = GitContext(repoName: repo, branch: Self.branch(fromHEAD: head),
                                         isLinkedWorktree: gitdir.contains("/worktrees/"), worktreeRoot: dir)
                    return Entry(context: ctx, headPath: head, headMTime: mtime(head))
                }
                return Entry()
            }
            let parent = (dir as NSString).deletingLastPathComponent
            if parent == dir || parent.isEmpty { break }
            dir = parent
        }
        return Entry()
    }

    static func parseGitdir(_ text: String, relativeTo dir: String) -> String? {
        guard let line = text.split(separator: "\n").first(where: { $0.hasPrefix("gitdir:") }) else { return nil }
        let path = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
        if path.hasPrefix("/") { return path }
        return ((dir as NSString).appendingPathComponent(path) as NSString).standardizingPath
    }

    /// `<repo>/.git/worktrees/<name>` → `<repo>`'s folder name.
    static func repoName(fromWorktreeGitdir gitdir: String) -> String? {
        guard let r = gitdir.range(of: "/.git/worktrees/") else {
            // Bare repos: `<repo>.git/worktrees/<name>`
            if let r2 = gitdir.range(of: "/worktrees/") {
                let base = (String(gitdir[..<r2.lowerBound]) as NSString).lastPathComponent
                return base.hasSuffix(".git") ? String(base.dropLast(4)) : base
            }
            return nil
        }
        return (String(gitdir[..<r.lowerBound]) as NSString).lastPathComponent
    }

    static func branch(fromHEAD path: String) -> String? {
        guard let raw = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
        return parseHEAD(raw)
    }

    static func parseHEAD(_ raw: String) -> String? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("ref: refs/heads/") { return String(s.dropFirst("ref: refs/heads/".count)) }
        if s.hasPrefix("ref: ") { return String(s.dropFirst(5)) }
        return s.isEmpty ? nil : String(s.prefix(7))
    }
}
