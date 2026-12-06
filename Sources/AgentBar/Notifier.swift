import AgentBarCore
import AppKit
import UserNotifications

/// Posts a notification when an agent starts waiting on you, or finishes a long turn.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    var onActivate: ((String) -> Void)?
    private var center: UNUserNotificationCenter? {
        // UNUserNotificationCenter crashes outside an app bundle (e.g. `swift run`).
        Bundle.main.bundleIdentifier == nil ? nil : UNUserNotificationCenter.current()
    }

    /// A turn shorter than this isn't worth a "finished" ping.
    static let minimumTurn: TimeInterval = 20

    func setUp() {
        guard let center else { return }
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func handle(old: AgentSession?, new: AgentSession, settings: Settings) {
        guard let old else { return } // don't spam on launch
        if new.state == .needsApproval, settings.notifyApproval {
            let what = new.detail.map { "wants to use \($0)" } ?? "is waiting for your approval"
            post(id: new.id, title: "\(new.title) needs you", body: "\(new.kind.displayName) \(what)", sound: settings.sound)
        } else if old.state == .running, new.state == .waiting, settings.notifyFinished,
                  Date().timeIntervalSince(old.stateSince) >= Self.minimumTurn, !isFrontmost(new) {
            post(id: new.id, title: "\(new.title) is done",
                 body: "\(new.kind.displayName) finished after \(Clock.compact(Date().timeIntervalSince(old.stateSince)))",
                 sound: settings.sound)
        }
    }

    private func isFrontmost(_ s: AgentSession) -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication else { return false }
        return TerminalFocus.hostApp(for: s.pid)?.processIdentifier == front.processIdentifier
    }

    private func post(id: String, title: String, body: String, sound: Bool) {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.userInfo = ["session": id]
        content.threadIdentifier = id
        if sound { content.sound = .default }
        center.add(UNNotificationRequest(identifier: "\(id)-\(Date().timeIntervalSince1970)", content: content, trigger: nil))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if let id = response.notification.request.content.userInfo["session"] as? String {
            DispatchQueue.main.async { self.onActivate?(id) }
        }
        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
