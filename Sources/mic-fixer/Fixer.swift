import CoreAudio
import Foundation

private let timestamp = ISO8601DateFormatter()

func log(_ message: String) {
    print("[\(timestamp.string(from: Date()))] \(message)")
}

/// Switches the default input away from Bluetooth devices. All work runs on the main queue.
final class Fixer {
    /// Called after every check, e.g. to refresh the menu bar icon.
    var onUpdate: (() -> Void)?
    private var lastWarning: String?

    func start() {
        Audio.observeChanges(queue: .main) { [weak self] in
            // Short delay: macOS sometimes re-applies the Bluetooth input right after connecting.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self?.enforce() }
        }
        log("mic-fixer \(appVersion) started. Current input: \(Audio.defaultInput().map(Audio.name) ?? "none")")
        enforce()
    }

    /// The microphone to switch to: the preferred one if connected, otherwise the built-in one.
    static func target() -> AudioDeviceID? {
        if let uid = Settings.preferredUID, let id = Audio.device(uid: uid),
           Audio.hasInput(id), !Audio.isBluetooth(id) {
            return id
        }
        return Audio.inputDevices().first(where: Audio.isBuiltIn)
    }

    func enforce() {
        defer { onUpdate?() }
        guard !Settings.paused,
              let current = Audio.defaultInput(), Audio.isBluetooth(current) else { return }
        guard let target = Fixer.target() else {
            warnOnce("No built-in or preferred microphone available; keeping \(Audio.name(current))")
            return
        }
        let status = Audio.setDefaultInput(target)
        if status == noErr {
            lastWarning = nil
            log("Input switched: \(Audio.name(current)) -> \(Audio.name(target))")
        } else {
            warnOnce("Could not switch input to \(Audio.name(target)) (OSStatus \(status))")
        }
    }

    private func warnOnce(_ message: String) {
        guard message != lastWarning else { return }
        lastWarning = message
        log(message)
    }
}
