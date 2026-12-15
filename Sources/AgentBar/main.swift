import AgentBarCore
import AppKit

let arguments = CommandLine.arguments

if let i = arguments.firstIndex(of: "--artwork"), i + 1 < arguments.count {
    try Artwork.export(to: URL(fileURLWithPath: arguments[i + 1]))
    exit(0)
}

if arguments.contains("--version") {
    print("NekoBar \(AppInfo.version)")
    exit(0)
}

// `AgentBar --list`: print what AgentBar sees. Handy for scripts and bug reports.
if arguments.contains("--list") {
    let monitor = SessionMonitor()
    _ = monitor.refresh()
    Thread.sleep(forTimeInterval: 1) // second sample gives a CPU delta
    let sessions = monitor.refresh()
    if sessions.isEmpty { print("No agents running.") }
    for s in sessions {
        let branch = s.git?.branch.map { " [\($0)\(s.git!.isLinkedWorktree ? " worktree" : "")]" } ?? ""
        let state = s.state.label.padding(toLength: 10, withPad: " ", startingAt: 0)
        print("\(state) \(s.kind.displayName.padding(toLength: 12, withPad: " ", startingAt: 0)) pid \(s.pid)  \(s.displayPath)\(branch)  (\(s.confidence.rawValue), \(Int(Date().timeIntervalSince(s.stateSince)))s)")
    }
    exit(0)
}

// `AgentBar --bench`: how long one refresh takes on this machine.
if arguments.contains("--bench") {
    let monitor = SessionMonitor()
    _ = monitor.refresh()
    let n = 200
    let t0 = DispatchTime.now().uptimeNanoseconds
    for _ in 0..<n { _ = monitor.refresh() }
    let ms = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6 / Double(n)
    let t1 = DispatchTime.now().uptimeNanoseconds
    for _ in 0..<n { _ = ProcessTable.snapshot() }
    let t2 = DispatchTime.now().uptimeNanoseconds
    for _ in 0..<n { _ = HookStore.readAll() }
    let t3 = DispatchTime.now().uptimeNanoseconds
    print(String(format: "  process table: %.2f ms · hook store: %.2f ms", Double(t2 - t1) / 1e6 / Double(n), Double(t3 - t2) / 1e6 / Double(n)))
    print(String(format: "refresh: %.2f ms avg over %d runs (%d sessions, %d processes)", ms, n,
                 monitor.refresh().count, ProcessTable.snapshot().rows.count))
    exit(0)
}

// `AgentBar --snapshot out.png [--light]`: render the popover with demo data (README screenshots).
if let i = arguments.firstIndex(of: "--snapshot"), i + 1 < arguments.count {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    MainActor.assumeIsolated {
        Snapshot.render(to: URL(fileURLWithPath: arguments[i + 1]), dark: !arguments.contains("--light"),
                        empty: arguments.contains("--empty"))
    }
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.run()
