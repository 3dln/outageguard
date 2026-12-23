import Foundation
import OutageGuardCore

public enum LaunchAgentError: Error, LocalizedError {
    case missingBinary
    case launchctlFailed(String)

    public var errorDescription: String? {
        switch self {
        case .missingBinary:
            return "Could not resolve the OutageGuard executable path."
        case .launchctlFailed(let message):
            return message
        }
    }
}

public struct LaunchAgentStatus: Equatable, Sendable {
    public var installed: Bool
    public var loaded: Bool
    public var plistPath: String
    public var programPath: String?

    public init(installed: Bool, loaded: Bool, plistPath: String, programPath: String?) {
        self.installed = installed
        self.loaded = loaded
        self.plistPath = plistPath
        self.programPath = programPath
    }
}

public struct LaunchAgentManager: Sendable {
    public var home: String
    public var label: String

    public init(home: String = NSHomeDirectory(), label: String = ConfigPaths.launchAgentLabel) {
        self.home = home
        self.label = label
    }

    public var plistURL: URL {
        URL(fileURLWithPath: home, isDirectory: true)
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(label).plist")
    }

    public func status() -> LaunchAgentStatus {
        let installed = FileManager.default.fileExists(atPath: plistURL.path)
        let program = installed ? programPathFromPlist() : nil
        return LaunchAgentStatus(
            installed: installed,
            loaded: isLoaded(),
            plistPath: plistURL.path,
            programPath: program
        )
    }

    /// Installs or updates the LaunchAgent. Writes the boot guard first so
    /// `RunAtLoad` does not relaunch gated apps in the current session.
    public func install(binaryPath: String) throws {
        guard !binaryPath.isEmpty else { throw LaunchAgentError.missingBinary }
        FileBootGuard().markDoneSync()
        let directory = plistURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let logDir = ConfigPaths.logsDirectory(home: home)
        try FileManager.default.createDirectory(at: logDir, withIntermediateDirectories: true)
        let plist = makePlist(binaryPath: binaryPath, logDirectory: logDir.path)
        try plist.write(to: plistURL, atomically: true, encoding: .utf8)
        try reload()
    }

    public func uninstall() throws {
        try? bootout()
        if FileManager.default.fileExists(atPath: plistURL.path) {
            try FileManager.default.removeItem(at: plistURL)
        }
    }

    public func reload() throws {
        try? bootout()
        let uid = getuid()
        let result = try ProcessRunner.run(
            "/bin/launchctl",
            arguments: ["bootstrap", "gui/\(uid)", plistURL.path]
        )
        if !result.succeeded {
            throw LaunchAgentError.launchctlFailed(result.stderr.isEmpty ? result.stdout : result.stderr)
        }
    }

    private func bootout() throws {
        let uid = getuid()
        _ = try ProcessRunner.run(
            "/bin/launchctl",
            arguments: ["bootout", "gui/\(uid)/\(label)"]
        )
    }

    private func isLoaded() -> Bool {
        let uid = getuid()
        guard let result = try? ProcessRunner.run(
            "/bin/launchctl",
            arguments: ["print", "gui/\(uid)/\(label)"]
        ) else {
            return false
        }
        return result.succeeded
    }

    private func programPathFromPlist() -> String? {
        guard let data = try? Data(contentsOf: plistURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let args = plist["ProgramArguments"] as? [String]
        else {
            return nil
        }
        return args.first
    }

    func makePlist(binaryPath: String, logDirectory: String) -> String {
        let escapedBinary = xmlEscape(binaryPath)
        let escapedOut = xmlEscape(logDirectory + "/launchagent.out.log")
        let escapedErr = xmlEscape(logDirectory + "/launchagent.err.log")
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
          <key>Label</key>
          <string>\(label)</string>
          <key>ProgramArguments</key>
          <array>
            <string>\(escapedBinary)</string>
            <string>--run-startup</string>
          </array>
          <key>RunAtLoad</key>
          <true/>
          <key>StandardOutPath</key>
          <string>\(escapedOut)</string>
          <key>StandardErrorPath</key>
          <string>\(escapedErr)</string>
        </dict>
        </plist>
        """
    }

    private func xmlEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
