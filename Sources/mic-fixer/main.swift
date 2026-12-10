// mic-fixer: keeps the Mac's microphone as the default input whenever
// a Bluetooth device tries to take it over.
import AppKit
import CoreAudio
import Foundation

let appVersion = "0.1.0"

let usage = """
mic-fixer \(appVersion): keep your Mac's microphone as input when Bluetooth headphones connect.

Usage:
  mic-fixer [run] [--no-menu-bar]   Run in the foreground (normally started by launchd)
  mic-fixer status                  Show the current input and settings
  mic-fixer list                    List input devices
  mic-fixer prefer <name|uid>       Switch to this microphone instead of the built-in one
  mic-fixer prefer --clear          Go back to the built-in microphone
  mic-fixer pause | resume          Temporarily allow Bluetooth microphones, or stop allowing them
  mic-fixer --version | --help
"""

setvbuf(stdout, nil, _IOLBF, 0)

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("mic-fixer: \(message)\n".utf8))
    exit(1)
}

func run(menuBar: Bool) -> Never {
    let fixer = Fixer()
    let observer = DistributedNotificationCenter.default().addObserver(
        forName: Settings.changedNotification, object: nil, queue: .main
    ) { _ in fixer.enforce() }

    withExtendedLifetime(observer) {
        if menuBar {
            let app = NSApplication.shared
            app.setActivationPolicy(.accessory)
            let bar = MenuBar(fixer: fixer)
            fixer.onUpdate = { bar.refresh() }
            fixer.start()
            withExtendedLifetime(bar) { app.run() }
        } else {
            fixer.start()
        }
    }
    dispatchMain()
}

func printStatus() {
    let current = Audio.defaultInput()
    print("Input:      \(current.map(Audio.name) ?? "none")")
    print("State:      \(Settings.paused ? "paused" : "active")")
    let preferred = Settings.preferredUID.map { _ in Settings.preferredName ?? "unknown" } ?? "built-in microphone"
    print("Preferred:  \(preferred)")
    print("Target now: \(Fixer.target().map(Audio.name) ?? "none available")")
}

func listDevices() {
    let current = Audio.defaultInput()
    for id in Audio.inputDevices() {
        var tags: [String] = []
        if id == current { tags.append("current") }
        if Audio.isBuiltIn(id) { tags.append("built-in") }
        if Audio.isBluetooth(id) { tags.append("bluetooth") }
        if let uid = Audio.uid(id), uid == Settings.preferredUID { tags.append("preferred") }
        let suffix = tags.isEmpty ? "" : "  [\(tags.joined(separator: ", "))]"
        print("\(Audio.name(id))\(suffix)\n    uid: \(Audio.uid(id) ?? "?")")
    }
}

func prefer(_ query: String) {
    if query == "--clear" {
        Settings.setPreferred(nil)
        Settings.notifyChanged()
        print("Preferred microphone: built-in")
        return
    }
    let candidates = Audio.inputDevices()
    let q = query.lowercased()
    let exact = candidates.filter { Audio.uid($0) == query || Audio.name($0).lowercased() == q }
    let partial = candidates.filter { Audio.name($0).lowercased().contains(q) }
    let matches = exact.isEmpty ? partial : exact
    guard matches.count == 1, let id = matches.first else {
        fail(matches.isEmpty ? "no input device matches \"\(query)\" (see `mic-fixer list`)"
                             : "\"\(query)\" matches several devices; use the full name or uid")
    }
    if Audio.isBluetooth(id) { fail("\(Audio.name(id)) is a Bluetooth device and can't be preferred") }
    Settings.setPreferred(id)
    Settings.notifyChanged()
    print("Preferred microphone: \(Audio.name(id))")
}

func setPaused(_ paused: Bool) {
    Settings.paused = paused
    Settings.notifyChanged()
    print(paused ? "Paused: Bluetooth microphones are allowed." : "Resumed.")
}

var args = Array(CommandLine.arguments.dropFirst())
let headless = args.contains("--no-menu-bar")
args.removeAll { $0 == "--no-menu-bar" }

switch args.first {
case nil, "run": run(menuBar: !headless)
case "status": printStatus()
case "list": listDevices()
case "prefer":
    guard args.count == 2 else { fail("usage: mic-fixer prefer <name|uid> | --clear") }
    prefer(args[1])
case "pause": setPaused(true)
case "resume": setPaused(false)
case "--version", "-v", "version": print(appVersion)
case "--help", "-h", "help": print(usage)
default: fail("unknown command \"\(args[0])\"\n\n\(usage)")
}
