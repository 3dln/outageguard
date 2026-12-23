import Foundation

public enum ConfigPaths {
    public static let supportDirectoryName = "OutageGuard"
    public static let configFileName = "config.json"

    public static func expandTilde(_ path: String, home: String = NSHomeDirectory()) -> String {
        if path == "~" { return home }
        if path.hasPrefix("~/") {
            return home + String(path.dropFirst(1))
        }
        return path
    }

    public static func applicationSupportDirectory(home: String = NSHomeDirectory()) -> URL {
        URL(fileURLWithPath: home, isDirectory: true)
            .appendingPathComponent("Library/Application Support", isDirectory: true)
            .appendingPathComponent(supportDirectoryName, isDirectory: true)
    }

    public static func configFileURL(home: String = NSHomeDirectory()) -> URL {
        applicationSupportDirectory(home: home).appendingPathComponent(configFileName)
    }

    public static func logsDirectory(home: String = NSHomeDirectory()) -> URL {
        URL(fileURLWithPath: home, isDirectory: true)
            .appendingPathComponent("Library/Logs", isDirectory: true)
            .appendingPathComponent(supportDirectoryName, isDirectory: true)
    }

    public static func startupLogURL(home: String = NSHomeDirectory()) -> URL {
        logsDirectory(home: home).appendingPathComponent("startup.log")
    }

    public static let bootGuardPath = "/tmp/outageguard-startup.done"
    public static let launchAgentLabel = "io.outageguard.startup"
}

public struct ConfigStore: Sendable {
    public var fileURL: URL

    public init(fileURL: URL = ConfigPaths.configFileURL()) {
        self.fileURL = fileURL
    }

    public func load() throws -> OutageGuardConfig {
        let fm = FileManager.default
        if !fm.fileExists(atPath: fileURL.path) {
            return .default
        }
        let data = try Data(contentsOf: fileURL)
        return try OutageGuardConfig.decode(from: data)
    }

    public func save(_ config: OutageGuardConfig) throws {
        var validated = config
        try validated.validate()
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try validated.jsonData()
        try data.write(to: fileURL, options: .atomic)
    }
}
