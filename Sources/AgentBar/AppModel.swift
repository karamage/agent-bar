import AgentBarCore
import Combine
import Foundation

/// Owns the monitor and publishes sessions to the UI.
@MainActor
final class AppModel: ObservableObject {
    @Published fileprivate(set) var sessions: [AgentSession] = []
    let playback = CatPlayback()
    @Published var previewPose: CatPose? {
        didSet { onChange?() }
    }
    var pose: CatPose { sessions.isEmpty ? previewPose ?? .away : CatPose(summary) }
    @Published var selection: String?
    @Published fileprivate(set) var hooksInstalled = false

    /// Fires with (old, new) whenever a session changes state.
    var onTransition: ((AgentSession?, AgentSession) -> Void)?
    var onChange: (() -> Void)?

    private let queue = DispatchQueue(label: "agentbar.monitor", qos: .utility)
    nonisolated(unsafe) private let monitor: SessionMonitor // confined to `queue`
    private var timer: DispatchSourceTimer?
    private var watcher: DispatchSourceFileSystemObject?
    private var pendingKick = false
    private(set) var fastPolling = false

    init(monitor: SessionMonitor = SessionMonitor()) {
        self.monitor = monitor
    }

    var summary: SessionSummary { SessionSummary(sessions) }

    func start() {
        refreshHookStatus()
        scheduleTimer()
        watchHookDirectory()
        kick()
    }

    /// Poll faster while the popover is visible so timers and states feel live.
    func setFastPolling(_ fast: Bool) {
        guard fast != fastPolling else { return }
        fastPolling = fast
        if !fast { previewPose = nil }
        scheduleTimer()
        if fast { kick() }
    }

    func refreshHookStatus() {
        hooksInstalled = ClaudeHookInstaller(hookCommand: HookShim.url.path).isInstalled
    }

    /// Refresh now (coalesced).
    func kick() {
        guard !pendingKick else { return }
        pendingKick = true
        queue.asyncAfter(deadline: .now() + .milliseconds(40)) { [weak self] in
            guard let self else { return }
            let result = self.monitor.refresh()
            DispatchQueue.main.async {
                self.pendingKick = false
                self.apply(result)
            }
        }
    }

    private func apply(_ new: [AgentSession]) {
        let old = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0) })
        for s in new where old[s.id]?.state != s.state {
            onTransition?(old[s.id], s)
        }
        if new != sessions {
            sessions = new
            if !new.isEmpty { previewPose = nil }
            if !new.contains(where: { $0.id == selection }) { selection = new.first?.id }
        }
        onChange?()
    }

    private func scheduleTimer() {
        timer?.cancel()
        let t = DispatchSource.makeTimerSource(queue: queue)
        let interval: DispatchTimeInterval = fastPolling ? .milliseconds(1500) : .seconds(3)
        // Generous leeway lets macOS coalesce wakeups with other work.
        t.schedule(deadline: .now() + interval, repeating: interval, leeway: .milliseconds(fastPolling ? 200 : 900))
        t.setEventHandler { [weak self] in
            DispatchQueue.main.async { self?.kick() }
        }
        t.resume()
        timer = t
    }

    /// Hooks write into this folder; react instantly instead of waiting for the next poll.
    private func watchHookDirectory() {
        let dir = HookStore.directory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let fd = open(dir.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename, .delete], queue: queue)
        src.setEventHandler { [weak self] in
            DispatchQueue.main.async { self?.kick() }
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        watcher = src
    }
}

extension AppModel {
    /// Static data for screenshots; disables live monitoring.
    func showPreview(_ sessions: [AgentSession], hooksInstalled: Bool) {
        self.sessions = sessions
        self.hooksInstalled = hooksInstalled
    }
}
