import Foundation

public enum ShellSafety {
    /// POSIX single-quote escaping: `foo'bar` → `'foo'"'"'bar'`.
    public static func posixSingleQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }

    /// Escape a string for use inside an AppleScript double-quoted literal.
    public static func appleScriptString(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }

    public static func isSafeWeekdayMask(_ value: String) -> Bool {
        WeekdayMask(parsing: value) != nil && value.range(of: #"^[MTWRFSU]+$"#, options: .regularExpression) != nil
    }

    public static func isSafePmsetTime(_ value: String) -> Bool {
        value.range(of: #"^([01][0-9]|2[0-3]):[0-5][0-9]:00$"#, options: .regularExpression) != nil
    }

    /// Accepts only the exact command shapes OutageGuard is allowed to run as root.
    public static func isAllowedPmsetCommand(_ command: String) -> Bool {
        if command == ScheduleCalculator.pmsetCancelCommand() {
            return true
        }
        let pattern = #"^/usr/bin/pmset repeat shutdown [MTWRFSU]+ ([01][0-9]|2[0-3]):[0-5][0-9]:00 wakeorpoweron [MTWRFSU]+ ([01][0-9]|2[0-3]):[0-5][0-9]:00$"#
        return command.range(of: pattern, options: .regularExpression) != nil
    }

    public static func isSafeVPNServiceName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 128 else { return false }
        if trimmed.contains(where: { $0.isNewline || $0 == "\0" }) { return false }
        return true
    }

    /// Builds a preview of `scutil --nc start` with a quoted service name.
    public static func scutilStartPreview(serviceName: String) -> String? {
        guard isSafeVPNServiceName(serviceName) else { return nil }
        return "/usr/sbin/scutil --nc start \(posixSingleQuote(serviceName))"
    }

    public static func scutilStopPreview(serviceName: String) -> String? {
        guard isSafeVPNServiceName(serviceName) else { return nil }
        return "/usr/sbin/scutil --nc stop \(posixSingleQuote(serviceName))"
    }

    public static func scutilStatusPreview(serviceName: String) -> String? {
        guard isSafeVPNServiceName(serviceName) else { return nil }
        return "/usr/sbin/scutil --nc status \(posixSingleQuote(serviceName))"
    }
}
