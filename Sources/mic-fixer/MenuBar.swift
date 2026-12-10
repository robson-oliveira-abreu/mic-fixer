import AppKit
import CoreAudio

/// Menu bar icon with the current input, a pause toggle and a preferred-microphone picker.
final class MenuBar: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let fixer: Fixer

    init(fixer: Fixer) {
        self.fixer = fixer
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        refresh()
    }

    func refresh() {
        let paused = Settings.paused
        let image = NSImage(systemSymbolName: paused ? "mic.slash" : "mic.fill",
                            accessibilityDescription: "mic-fixer")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = paused ? "mic-fixer (paused)" : "mic-fixer"
    }

    // Rebuilt each time it opens, so the device list is always current.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let current = Audio.defaultInput().map(Audio.name) ?? "None"
        menu.addItem(withTitle: "Input: \(current)", action: nil, keyEquivalent: "").isEnabled = false
        menu.addItem(.separator())

        let toggle = action("Keep Mac Microphone", #selector(togglePaused))
        toggle.state = Settings.paused ? .off : .on
        menu.addItem(toggle)

        let picker = NSMenuItem(title: "Preferred Microphone", action: nil, keyEquivalent: "")
        picker.submenu = preferredMenu()
        menu.addItem(picker)

        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit mic-fixer", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q")
    }

    private func preferredMenu() -> NSMenu {
        let menu = NSMenu()
        let preferred = Settings.preferredUID

        let auto = action("Built-in Microphone", #selector(choosePreferred(_:)))
        auto.state = preferred == nil ? .on : .off
        menu.addItem(auto)

        let candidates = Audio.inputDevices().filter { !Audio.isBluetooth($0) && !Audio.isBuiltIn($0) }
        if !candidates.isEmpty { menu.addItem(.separator()) }
        var preferredConnected = false
        for id in candidates {
            let uid = Audio.uid(id)
            let entry = action(Audio.name(id), #selector(choosePreferred(_:)))
            entry.representedObject = id
            if uid != nil && uid == preferred {
                entry.state = .on
                preferredConnected = true
            }
            menu.addItem(entry)
        }
        if preferred != nil && !preferredConnected {
            let missing = NSMenuItem(title: "\(Settings.preferredName ?? "Unknown") (disconnected)",
                                     action: nil, keyEquivalent: "")
            missing.state = .on
            missing.isEnabled = false
            menu.addItem(missing)
        }
        return menu
    }

    private func action(_ title: String, _ selector: Selector) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        entry.target = self
        return entry
    }

    @objc private func togglePaused() {
        Settings.paused.toggle()
        log(Settings.paused ? "Paused" : "Resumed")
        fixer.enforce()
    }

    @objc private func choosePreferred(_ sender: NSMenuItem) {
        let id = sender.representedObject as? AudioDeviceID
        Settings.setPreferred(id)
        log("Preferred microphone: \(id.map(Audio.name) ?? "built-in")")
        // Picking a microphone also selects it now, unless paused.
        if let id, !Settings.paused { Audio.setDefaultInput(id) }
        fixer.enforce()
    }
}
