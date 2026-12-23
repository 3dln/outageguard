import Foundation
import OutageGuardCore

public enum MacAppLauncherError: Error, LocalizedError {
    case missingBundle(String)
    case launchFailed(String)

    public var errorDescription: String? {
        switch self {
        case .missingBundle(let path):
            return "App bundle not found: \(path)"
        case .launchFailed(let message):
            return message
        }
    }
}

public struct MacAppLauncher: AppLaunching, Sendable {
    public init() {}

    public func launchApp(bundlePath: String, hidden: Bool) async throws {
        try launchAppSync(bundlePath: bundlePath, hidden: hidden)
    }

    public func launchAppSync(bundlePath: String, hidden: Bool) throws {
        let expanded = ConfigPaths.expandTilde(bundlePath)
        guard FileManager.default.fileExists(atPath: expanded) else {
            throw MacAppLauncherError.missingBundle(expanded)
        }
        var arguments = ["-a", expanded]
        if hidden {
            arguments.insert("-g", at: 0)
        }
        let result = try ProcessRunner.run("/usr/bin/open", arguments: arguments)
        if !result.succeeded {
            throw MacAppLauncherError.launchFailed(result.stderr)
        }
    }
}
