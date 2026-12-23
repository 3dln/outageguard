import Foundation
import OutageGuardCore

public struct LoginItem: Equatable, Sendable, Identifiable {
    public var id: String { name + "|" + path }
    public var name: String
    public var path: String

    public init(name: String, path: String) {
        self.name = name
        self.path = path
    }
}

public enum LoginItemsService {
    public static func list() -> [LoginItem] {
        let script = """
        tell application "System Events"
          set output to ""
          repeat with li in login items
            set output to output & (name of li) & tab & (path of li) & linefeed
          end repeat
          return output
        end tell
        """
        guard let result = try? ProcessRunner.run("/usr/bin/osascript", arguments: ["-e", script]) else {
            return []
        }
        return parse(result.stdout)
    }

    public static func parse(_ output: String) -> [LoginItem] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            let parts = line.split(separator: "\t", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { return nil }
            let name = parts[0].trimmingCharacters(in: .whitespaces)
            let path = parts[1].trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { return nil }
            return LoginItem(name: name, path: path)
        }
    }

    public static func duplicates(of apps: [StartupApp], loginItems: [LoginItem]? = nil) -> [LoginItem] {
        let items = loginItems ?? list()
        let gatedPaths = Set(apps.filter(\.enabled).map { ConfigPaths.expandTilde($0.bundlePath) })
        let gatedNames = Set(apps.filter(\.enabled).map { $0.name.lowercased() })
        return items.filter { item in
            gatedPaths.contains(item.path) || gatedNames.contains(item.name.lowercased())
        }
    }

    public static func remove(named name: String) throws {
        let escaped = name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        tell application "System Events"
          delete login item "\(escaped)"
        end tell
        """
        let result = try ProcessRunner.run("/usr/bin/osascript", arguments: ["-e", script])
        if !result.succeeded {
            throw ProcessRunnerError.launchFailed(result.stderr)
        }
    }
}
