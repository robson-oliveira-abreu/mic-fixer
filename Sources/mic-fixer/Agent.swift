import Foundation

/// Manages the per-user LaunchAgent that keeps mic-fixer running in the background.
///
/// The agent's plist lives in ~/Library/LaunchAgents when "Launch at Login" is on (launchd
/// loads it at every login), or in Application Support when it is off (loaded only by `start`).
enum Agent {
    static let label = "com.local.mic-fixer"
    static let homebrewLabel = "homebrew.mxcl.mic-fixer"

    private static let fm = FileManager.default
    private static let home = fm.homeDirectoryForCurrentUser
    static let loginPlist = home.appendingPathComponent("Library/LaunchAgents/\(label).plist")
    static let manualPlist = home.appendingPathComponent("Library/Application Support/mic-fixer/\(label).plist")
    static let logFile = home.appendingPathComponent("Library/Logs/mic-fixer.log")

    private static var domain: String { "gui/\(getuid())" }
    private static func target(_ label: String) -> String { "\(domain)/\(label)" }

    static var launchesAtLogin: Bool { fm.fileExists(atPath: loginPlist.path) }
    static var isLoaded: Bool { launchctl("print", target(label)).status == 0 }
    static var isRunning: Bool { launchctl("print", target(label)).output.contains("state = running") }
    static var homebrewServiceLoaded: Bool { launchctl("print", target(homebrewLabel)).status == 0 }

    @discardableResult
    private static func launchctl(_ args: String...) -> (status: Int32, output: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        do { try p.run() } catch { return (-1, "\(error)") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    /// Absolute path of this executable as invoked, without resolving symlinks, so that
    /// Homebrew's /opt/homebrew/bin/mic-fixer keeps working across upgrades.
    static func executablePath() -> String {
        let arg0 = CommandLine.arguments[0]
        if arg0.hasPrefix("/") { return (arg0 as NSString).standardizingPath }
        if arg0.contains("/") {
            return (fm.currentDirectoryPath as NSString).appendingPathComponent(arg0)
                .replacingOccurrences(of: "/./", with: "/")
        }
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        for dir in path.split(separator: ":") {
            let candidate = "\(dir)/\(arg0)"
            if fm.isExecutableFile(atPath: candidate) { return candidate }
        }
        return Bundle.main.executablePath ?? arg0
    }

    /// Writes the plist to the location matching `login` and removes the other one.
    private static func writePlist(login: Bool) throws -> URL {
        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": [executablePath()],
            "RunAtLoad": true,
            // Restart after a crash, but a clean Quit keeps it stopped.
            "KeepAlive": ["SuccessfulExit": false],
            "ProcessType": "Interactive",
            "StandardOutPath": logFile.path,
            "StandardErrorPath": logFile.path,
        ]
        let (url, other) = login ? (loginPlist, manualPlist) : (manualPlist, loginPlist)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.createDirectory(at: logFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: url)
        try? fm.removeItem(at: other)
        return url
    }

    enum StartResult { case started, alreadyRunning }

    /// Starts the background agent. Launch at Login is turned on unless the user turned it off.
    static func start() throws -> StartResult {
        if isRunning { return .alreadyRunning }
        let login = launchesAtLogin || !fm.fileExists(atPath: manualPlist.path)
        let url = try writePlist(login: login)
        launchctl("bootout", target(label))  // unload a stopped copy so the new plist is used
        let result = launchctl("bootstrap", domain, url.path)
        guard result.status == 0 else {
            throw NSError(domain: "mic-fixer", code: Int(result.status),
                          userInfo: [NSLocalizedDescriptionKey: "launchctl bootstrap failed: \(result.output)"])
        }
        return .started
    }

    static func stop() {
        launchctl("bootout", target(label))
    }

    /// Moves the plist; the running agent is not affected.
    static func setLaunchAtLogin(_ on: Bool) throws {
        _ = try writePlist(login: on)
    }

    static func uninstall() {
        stop()
        try? fm.removeItem(at: loginPlist)
        try? fm.removeItem(at: manualPlist)
    }
}
