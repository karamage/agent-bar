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
    private var blinkTimer: Timer?
    private var blinkPhase = true
    private var hotKey: HotKey?
    private var lastIconKey = ""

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

        // Redraw the icon when the menu bar flips between light and dark.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(appearanceChanged),
            name: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil)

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

    @objc private func appearanceChanged() {
        lastIconKey = ""
        updateIcon()
    }

    private func updateIcon() {
        guard let button = statusItem.button else { return }
        let sessions = model.sessions
        let needsBlink = sessions.contains { $0.state == .needsApproval }
        if needsBlink, blinkTimer == nil {
            blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.blinkPhase.toggle()
                    self.updateIcon()
                }
            }
            blinkTimer?.tolerance = 0.15
        } else if !needsBlink, blinkTimer != nil {
            blinkTimer?.invalidate()
            blinkTimer = nil
            blinkPhase = true
        }
        let dark = button.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        // Only rasterise when something visible changed.
        let key = "\(dark)|\(blinkPhase)|" + sessions.prefix(StatusIcon.maxBars).map(\.state.rawValue).joined(separator: ",")
        guard key != lastIconKey else { return }
        lastIconKey = key
        button.image = StatusIcon.image(for: sessions, dark: dark, blinkPhase: blinkPhase || !needsBlink)
        button.setAccessibilityLabel(StatusIcon.accessibilityText(for: sessions))
        button.toolTip = StatusIcon.accessibilityText(for: sessions)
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
        toggle("Precise mode (Claude Code hooks)", model.hooksInstalled, #selector(togglePreciseMode))
        toggle("Global shortcut ⌃⌥A", settings.hotkey, #selector(toggleHotkey))
        toggle("Launch at login", settings.launchAtLogin, #selector(toggleLaunchAtLogin))
        menu.addItem(.separator())
        let about = NSMenuItem(title: "AgentBar on GitHub", action: #selector(openGitHub), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        let quit = NSMenuItem(title: "Quit AgentBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)

        if let view {
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height + 4), in: view)
        } else {
            menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        }
    }

    @objc private func toggleNotifyApproval() { settings.notifyApproval.toggle() }
    @objc private func toggleNotifyFinished() { settings.notifyFinished.toggle() }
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
