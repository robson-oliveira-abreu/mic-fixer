// mic-fixer: keeps the Mac's microphone as the default input whenever
// a Bluetooth device tries to take it over.
import AppKit
import CoreAudio
import Foundation

let appVersion = "0.2.0"

let usage = """
mic-fixer \(appVersion): keep your Mac's microphone as input when Bluetooth headphones connect.

Usage:
  mic-fixer start                   Start in the background (and at every login)
  mic-fixer stop                    Stop until the next login or `start`
  mic-fixer login on | off          Turn Launch at Login on or off
  mic-fixer uninstall               Stop and remove the login item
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

func start() {
    if Agent.homebrewServiceLoaded {
        print("Note: it is also running as a Homebrew service. Run `brew services stop mic-fixer` to avoid two copies.")
    }
    do {
        switch try Agent.start() {
        case .alreadyRunning: print("mic-fixer is already running.")
        case .started: print("mic-fixer started. Look for the microphone icon in the menu bar.")
        }
    } catch {
        fail(error.localizedDescription)
    }
    print(Agent.launchesAtLogin ? "It will also start at every login." : "Launch at Login is off.")
}

func printStatus() {
    let current = Audio.defaultInput()
    print("Running:    \(Agent.isRunning ? "yes" : "no")\(Agent.launchesAtLogin ? ", starts at login" : "")")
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
case "start": start()
case "stop":
    Agent.stop()
    print("mic-fixer stopped.\(Agent.launchesAtLogin ? " It will start again at next login." : "")")
case "login":
    guard args.count == 2, ["on", "off"].contains(args[1]) else { fail("usage: mic-fixer login on | off") }
    do { try Agent.setLaunchAtLogin(args[1] == "on") } catch { fail(error.localizedDescription) }
    print("Launch at Login \(args[1]).")
case "uninstall":
    Agent.uninstall()
    print("mic-fixer stopped and removed from login items. Settings were kept.")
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
