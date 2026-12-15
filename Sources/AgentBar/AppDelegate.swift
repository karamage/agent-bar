import AgentBarCore
import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let model = AppModel()
    private let notifier = Notifier()
    private let settings = Settings()
    private var statusItem: NSStatusItem!
    private var popover: NSPopover?
    private var keyMonitor: Any?
    private var frameTimer: Timer?
    private var pose: CatPose = .away
    private var frame = 0
    private var hotKey: HotKey?
    private var lastDescription = ""

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "AgentBar"
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(togglePopover)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        model.onChange = { [weak self] in self?.updateIcon() }
        model.onTransition = { [weak self] old, new in
            guard let self else { return }
            self.notifier.handle(old: old, new: new, settings: self.settings)
        }
        notifier.onActivate = { [weak self] id in
            guard let self, let s = self.model.sessions.first(where: { $0.id == id }) else { return }
            TerminalFocus.focus(s)
        }
        notifier.setUp()

        // Keep the hook shim pointing at this copy of the app.
        if let hook = Self.hookBinaryPath { _ = try? HookShim.ensure(binary: hook) }

        if settings.hotkey { hotKey = HotKey { [weak self] in self?.togglePopover() } }

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(motionChanged(_:)),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)

        model.start()
        updateIcon()
        if CommandLine.arguments.contains("--open") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.showPopover() }
        }
    }

    static var hookBinaryPath: String? {
        let dir = Bundle.main.executableURL?.deletingLastPathComponent()
        let path = dir?.appendingPathComponent("agentbar-hook").path
        return path.flatMap { FileManager.default.isExecutableFile(atPath: $0) ? $0 : nil }
    }

    // MARK: - Icon

    @objc private func motionChanged(_ notification: Notification) { updateIcon() }

    private func updateIcon() {
        guard let button = statusItem.button else { return }
        let next = model.pose
        let description = model.previewPose.map { "NekoBar · Preview · " + $0.rawValue }
            ?? StatusIcon.accessibilityText(model.summary)
        if lastDescription != description {
            lastDescription = description
            button.setAccessibilityLabel(description)
            button.toolTip = description
        }

        let animate = settings.animate && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let interval = animate ? next.interval : nil
        guard pose != next || button.image == nil || frameTimer?.timeInterval != interval else { return }
        frameTimer?.invalidate()
        frameTimer = nil
        pose = next
        frame = 0
        model.playback.frame = 0
        button.image = StatusIcon.image(pose, frame: frame)
        guard let interval else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.frame = (self.frame + 1) % self.pose.frames
                if self.model.fastPolling { self.model.playback.frame = self.frame }
                self.statusItem.button?.image = StatusIcon.image(self.pose, frame: self.frame)
            }
        }
        timer.tolerance = interval * 0.12
        frameTimer = timer
    }

    // MARK: - Popover

    @objc func togglePopover() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showSettingsMenu(from: statusItem.button)
            return
        }
        if let popover, popover.isShown {
            popover.performClose(nil)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        let popover = self.popover ?? makePopover()
        self.popover = popover
        model.refreshHookStatus()
        model.selection = model.sessions.first?.id
        model.playback.frame = frame
        model.setFastPolling(true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        NSApp.activate()
        installKeyMonitor()
    }

    private func makePopover() -> NSPopover {
        let p = NSPopover()
        p.behavior = .transient
        p.animates = true
        p.delegate = self
        var actions = PopoverActions()
        actions.focus = { [weak self] s in self?.focus(s) }
        actions.reveal = { s in NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: s.cwd) }
        actions.copyPath = { s in
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(s.cwd, forType: .string)
        }
        actions.enablePreciseMode = { [weak self] in self?.setPreciseMode(true) }
        actions.showSettings = { [weak self] in self?.showSettingsMenu(from: nil) }
        let host = NSHostingController(rootView: PopoverView(model: model, actions: actions))
        host.sizingOptions = [.preferredContentSize]
        p.contentViewController = host
        return p
    }

    func popoverDidClose(_ notification: Notification) {
        model.setFastPolling(false)
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    private func focus(_ s: AgentSession) {
        popover?.performClose(nil)
        TerminalFocus.focus(s)
    }

    private func installKeyMonitor() {
        if keyMonitor != nil { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return self.handleKey(event) ? nil : event
        }
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        let sessions = model.sessions
        let idx = sessions.firstIndex { $0.id == model.selection }
        switch event.keyCode {
        case 125, 38: // ↓ / j
            guard !sessions.isEmpty else { return true }
            model.selection = sessions[min((idx ?? -1) + 1, sessions.count - 1)].id
            return true
        case 126, 40: // ↑ / k
            guard !sessions.isEmpty else { return true }
            model.selection = sessions[max((idx ?? sessions.count) - 1, 0)].id
            return true
        case 36, 76: // return
            if let idx { focus(sessions[idx]) }
            return true
        case 53: // esc
            popover?.performClose(nil)
            return true
        default:
            if let chars = event.charactersIgnoringModifiers, let n = Int(chars), (1...9).contains(n),
               event.modifierFlags.contains(.command) || event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty {
                if n <= sessions.count { focus(sessions[n - 1]) }
                return true
            }
            if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "q" {
                NSApp.terminate(nil)
                return true
            }
            return false
        }
    }

    // MARK: - Settings menu

    private func showSettingsMenu(from view: NSView?) {
        let menu = NSMenu()
        func toggle(_ title: String, _ on: Bool, _ action: Selector) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            item.state = on ? .on : .off
            menu.addItem(item)
        }
        let header = NSMenuItem(title: "Notify me when…", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        toggle("An agent needs approval", settings.notifyApproval, #selector(toggleNotifyApproval))
        toggle("A long task finishes", settings.notifyFinished, #selector(toggleNotifyFinished))
        toggle("Play sound", settings.sound, #selector(toggleSound))
        menu.addItem(.separator())
        toggle("Animate Mochi", settings.animate, #selector(toggleAnimation))
        toggle("Precise mode (Claude Code hooks)", model.hooksInstalled, #selector(togglePreciseMode))
        toggle("Global shortcut ⌃⌥A", settings.hotkey, #selector(toggleHotkey))
        toggle("Launch at login", settings.launchAtLogin, #selector(toggleLaunchAtLogin))
        menu.addItem(.separator())
        let about = NSMenuItem(title: "NekoBar on GitHub", action: #selector(openGitHub), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        let quit = NSMenuItem(title: "Quit NekoBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)

        if let view {
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height + 4), in: view)
        } else {
            menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        }
    }

    @objc private func toggleNotifyApproval() { settings.notifyApproval.toggle() }
    @objc private func toggleNotifyFinished() { settings.notifyFinished.toggle() }
    @objc private func toggleAnimation() {
        settings.animate.toggle()
        updateIcon()
    }
    @objc private func toggleSound() { settings.sound.toggle() }
    @objc private func toggleLaunchAtLogin() { settings.launchAtLogin.toggle() }
    @objc private func toggleHotkey() {
        settings.hotkey.toggle()
        hotKey = settings.hotkey ? HotKey { [weak self] in self?.togglePopover() } : nil
    }
    @objc private func togglePreciseMode() { setPreciseMode(!model.hooksInstalled) }
    @objc private func openGitHub() { NSWorkspace.shared.open(AppInfo.repository) }

    private func setPreciseMode(_ on: Bool) {
        do {
            guard let hook = Self.hookBinaryPath else {
                throw CocoaError(.fileNoSuchFile, userInfo: [NSLocalizedDescriptionKey: "agentbar-hook was not found next to the app binary."])
            }
            let shim = try HookShim.ensure(binary: hook)
            let installer = ClaudeHookInstaller(hookCommand: shim.path)
            if on { try installer.install() } else { try installer.uninstall() }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Couldn't update Claude Code settings"
            alert.runModal()
        }
        model.refreshHookStatus()
    }
}

enum AppInfo {
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    static let repository = URL(string: "https://github.com/karamage/agent-bar")!
}
