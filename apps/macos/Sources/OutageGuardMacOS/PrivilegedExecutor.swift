import Foundation
import OutageGuardCore

public enum PrivilegedExecutorError: Error, LocalizedError {
    case rejectedCommand(String)
    case appleScriptFailed(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .rejectedCommand(let command):
            return "Refusing to run unvalidated privileged command: \(command)"
        case .appleScriptFailed(let message):
            return message
        case .cancelled:
            return "Administrator prompt was cancelled."
        }
    }
}

public enum PrivilegedExecutor {
    /// Runs a validated `pmset` command through the standard macOS administrator prompt.
    public static func runPmset(_ command: String) throws {
        guard ShellSafety.isAllowedPmsetCommand(command) else {
            throw PrivilegedExecutorError.rejectedCommand(command)
        }
        let escaped = ShellSafety.appleScriptString(command)
        let source = "do shell script \"\(escaped)\" with administrator privileges"
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            throw PrivilegedExecutorError.appleScriptFailed("Could not create AppleScript.")
        }
        _ = script.executeAndReturnError(&error)
        if let error {
            let message = error[NSAppleScript.errorMessage] as? String ?? "AppleScript failed."
            let number = error[NSAppleScript.errorNumber] as? Int ?? 0
            if number == -128 {
                throw PrivilegedExecutorError.cancelled
            }
            throw PrivilegedExecutorError.appleScriptFailed(message)
        }
    }
}
