import Foundation

public enum ScutilParser {
    /// Parses `scutil --nc list`.
    public static func parseList(_ output: String) -> [VPNService] {
        var services: [VPNService] = []
        for rawLine in output.split(whereSeparator: \.isNewline) {
            let line = String(rawLine)
            if line.lowercased().contains("available network connection services") {
                continue
            }
            if let service = parseListLine(line) {
                services.append(service)
            }
        }
        return services
    }

    /// Parses `scutil --nc status "<service>"`. The first non-empty line is the state.
    public static func parseStatus(_ output: String) -> VPNConnectionState {
        for rawLine in output.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            if line.lowercased().hasPrefix("extended status") { break }
            return VPNConnectionState(parsing: line)
        }
        return .unknown
    }

    static func parseListLine(_ line: String) -> VPNService? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }

        let enabled = trimmed.hasPrefix("*")
        let pattern = #"^\*?\s*\(([^)]+)\)\s+([0-9A-Fa-f-]{36})\s+(.*)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        guard let match = regex.firstMatch(in: trimmed, range: range) else { return nil }

        func group(_ index: Int) -> String {
            let ns = match.range(at: index)
            guard ns.location != NSNotFound, let swiftRange = Range(ns, in: trimmed) else { return "" }
            return String(trimmed[swiftRange])
        }

        let state = VPNConnectionState(parsing: group(1))
        let uuid = group(2)
        let remainder = group(3)
        let name = quotedName(in: remainder) ?? fallbackName(in: remainder)
        guard !name.isEmpty else { return nil }
        let type = serviceType(in: remainder)
        return VPNService(
            name: name,
            uuid: uuid,
            type: type,
            state: state,
            enabled: enabled
        )
    }

    private static func quotedName(in remainder: String) -> String? {
        guard let start = remainder.firstIndex(of: "\"") else { return nil }
        let after = remainder.index(after: start)
        guard let end = remainder[after...].firstIndex(of: "\"") else { return nil }
        return String(remainder[after..<end])
    }

    private static func fallbackName(in remainder: String) -> String {
        remainder
            .replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private static func serviceType(in remainder: String) -> String {
        if let start = remainder.lastIndex(of: "["),
           let end = remainder.lastIndex(of: "]"),
           start < end {
            return String(remainder[remainder.index(after: start)..<end])
        }
        let tokens = remainder.split(separator: " ")
        return tokens.first.map(String.init) ?? ""
    }
}
