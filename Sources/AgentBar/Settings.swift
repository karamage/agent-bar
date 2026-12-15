import Foundation
import ServiceManagement

struct Settings {
    private let d = UserDefaults.standard

    init() {
        d.register(defaults: ["animate": true, "notifyApproval": true, "notifyFinished": true, "sound": true, "hotkey": true])
    }

    var animate: Bool {
        get { d.bool(forKey: "animate") }
        nonmutating set { d.set(newValue, forKey: "animate") }
    }
    var notifyApproval: Bool {
        get { d.bool(forKey: "notifyApproval") }
        nonmutating set { d.set(newValue, forKey: "notifyApproval") }
    }
    var notifyFinished: Bool {
        get { d.bool(forKey: "notifyFinished") }
        nonmutating set { d.set(newValue, forKey: "notifyFinished") }
    }
    var sound: Bool {
        get { d.bool(forKey: "sound") }
        nonmutating set { d.set(newValue, forKey: "sound") }
    }
    var hotkey: Bool {
        get { d.bool(forKey: "hotkey") }
        nonmutating set { d.set(newValue, forKey: "hotkey") }
    }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        nonmutating set {
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSLog("AgentBar: launch at login failed: \(error)")
            }
        }
    }
}
