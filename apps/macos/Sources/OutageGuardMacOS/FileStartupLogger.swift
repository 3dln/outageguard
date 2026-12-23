import Foundation
import OutageGuardCore

public actor FileStartupLogger: StartupLogging {
    public let fileURL: URL

    public init(fileURL: URL = ConfigPaths.startupLogURL()) {
        self.fileURL = fileURL
    }

    public func log(_ message: String) async {
        appendSync(message)
    }

    public nonisolated func appendSync(_ message: String) {
        let directory = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date())
        let line = "[\(stamp)] \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        if FileManager.default.fileExists(atPath: fileURL.path) {
            if let handle = try? FileHandle(forWritingTo: fileURL) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            }
        } else {
            try? data.write(to: fileURL)
        }
    }

    public nonisolated func read() -> String {
        (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
    }

    public nonisolated func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
