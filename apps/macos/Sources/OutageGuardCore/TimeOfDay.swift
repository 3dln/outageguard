import Foundation

/// A wall-clock time of day with minute precision (`HH:MM`).
public struct TimeOfDay: Equatable, Hashable, Codable, Sendable, Comparable {
    public var hour: Int
    public var minute: Int

    public init?(hour: Int, minute: Int) {
        guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        self.hour = hour
        self.minute = minute
    }

    /// Parses `H:MM`, `HH:MM`, or `HH:MM:SS` (seconds are ignored when zero or omitted).
    public init?(parsing raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ":")
        guard parts.count == 2 || parts.count == 3 else { return nil }
        guard let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
        if parts.count == 3 {
            guard let seconds = Int(parts[2]), seconds == 0 else { return nil }
        }
        self.init(hour: hour, minute: minute)
    }

    public var minutesSinceMidnight: Int { hour * 60 + minute }

    /// Zero-padded `HH:MM`.
    public var formatted: String {
        String(format: "%02d:%02d", hour, minute)
    }

    /// `pmset` expects `HH:MM:SS`.
    public var pmsetFormatted: String {
        String(format: "%02d:%02d:00", hour, minute)
    }

    /// Subtracts minutes and reports whether the result wrapped to the previous day.
    public func subtracting(minutes: Int) -> (time: TimeOfDay, dayOffset: Int) {
        precondition(minutes >= 0, "offset minutes must be non-negative")
        var total = minutesSinceMidnight - minutes
        var dayOffset = 0
        while total < 0 {
            total += 24 * 60
            dayOffset -= 1
        }
        let wrapped = TimeOfDay(hour: total / 60, minute: total % 60)!
        return (wrapped, dayOffset)
    }

    public static func < (lhs: TimeOfDay, rhs: TimeOfDay) -> Bool {
        lhs.minutesSinceMidnight < rhs.minutesSinceMidnight
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let value = TimeOfDay(parsing: raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid time of day: \(raw)"
            )
        }
        self = value
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(formatted)
    }
}
