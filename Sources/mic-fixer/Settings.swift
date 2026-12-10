import CoreAudio
import Foundation

/// Persistent settings, shared between the background process and the CLI.
enum Settings {
    static let domain = "com.local.mic-fixer"
    /// Posted (distributed) by the CLI so a running instance picks up changes at once.
    static let changedNotification = Notification.Name("com.local.mic-fixer.settings-changed")

    private static let defaults = UserDefaults(suiteName: domain) ?? .standard

    static var paused: Bool {
        get { defaults.bool(forKey: "paused") }
        set { defaults.set(newValue, forKey: "paused") }
    }

    /// UID of the microphone to switch to. nil means the built-in microphone.
    static var preferredUID: String? {
        get { defaults.string(forKey: "preferredUID") }
        set { defaults.set(newValue, forKey: "preferredUID") }
    }

    /// Display name of the preferred microphone, kept for when it is disconnected.
    static var preferredName: String? {
        get { defaults.string(forKey: "preferredName") }
        set { defaults.set(newValue, forKey: "preferredName") }
    }

    static func setPreferred(_ id: AudioDeviceID?) {
        preferredUID = id.flatMap(Audio.uid)
        preferredName = id.map(Audio.name)
    }

    static func notifyChanged() {
        DistributedNotificationCenter.default()
            .postNotificationName(changedNotification, object: nil, userInfo: nil, deliverImmediately: true)
    }
}
