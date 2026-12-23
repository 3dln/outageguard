import Foundation

public enum RepeatingEventKind: String, Equatable, Sendable {
    case shutdown
    case wake
    case wakeOrPowerOn
    case powerOn
    case sleep
    case unknown
}

public struct RepeatingPowerEvent: Equatable, Sendable {
    public var kind: RepeatingEventKind
    public var time: TimeOfDay
    public var daysDescription: String

    public init(kind: RepeatingEventKind, time: TimeOfDay, daysDescription: String) {
        self.kind = kind
        self.time = time
        self.daysDescription = daysDescription
    }
}

public struct PmsetScheduleSnapshot: Equatable, Sendable {
    public var repeating: [RepeatingPowerEvent]
    public var raw: String

    public init(repeating: [RepeatingPowerEvent], raw: String) {
        self.repeating = repeating
        self.raw = raw
    }

    public var shutdownEvent: RepeatingPowerEvent? {
        repeating.first { $0.kind == .shutdown }
    }

    public var wakeEvent: RepeatingPowerEvent? {
        repeating.first { $0.kind == .wake || $0.kind == .wakeOrPowerOn || $0.kind == .powerOn }
    }
}

public enum PmsetScheduleParser {
    /// Parses `pmset -g sched` output. Unknown lines are ignored.
    public static func parse(_ output: String) -> PmsetScheduleSnapshot {
        var events: [RepeatingPowerEvent] = []
        var inRepeating = false
        var sawRepeatingHeader = false
        var sawScheduledHeader = false

        for rawLine in output.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            let lower = line.lowercased()
            if lower.hasPrefix("repeating power events") {
                inRepeating = true
                sawRepeatingHeader = true
                continue
            }
            if lower.hasPrefix("scheduled power events") {
                inRepeating = false
                sawScheduledHeader = true
                continue
            }
            if sawScheduledHeader && !inRepeating {
                continue
            }
            guard inRepeating || (!sawRepeatingHeader && looksLikeRepeatingLine(lower)) else { continue }
            if let event = parseRepeatingLine(line) {
                events.append(event)
            }
        }

        return PmsetScheduleSnapshot(repeating: events, raw: output)
    }

    /// Next wall-clock occurrence of the repeating shutdown trigger, if present.
    public static func nextShutdownTrigger(
        from snapshot: PmsetScheduleSnapshot,
        now: Date,
        calendar: Calendar = Calendar.current
    ) -> Date? {
        guard let event = snapshot.shutdownEvent else { return nil }
        return nextOccurrence(of: event.time, now: now, calendar: calendar)
    }

    /// Next actual power-off, adding the warning lead to the `pmset` trigger.
    public static func nextDesiredShutdown(
        from snapshot: PmsetScheduleSnapshot,
        warningLeadMinutes: Int,
        now: Date,
        calendar: Calendar = Calendar.current
    ) -> Date? {
        guard let trigger = nextShutdownTrigger(from: snapshot, now: now, calendar: calendar) else {
            return nil
        }
        return calendar.date(byAdding: .minute, value: warningLeadMinutes, to: trigger)
    }

    public static func nextOccurrence(
        of time: TimeOfDay,
        now: Date,
        calendar: Calendar = Calendar.current
    ) -> Date? {
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = time.hour
        components.minute = time.minute
        components.second = 0
        guard let today = calendar.date(from: components) else { return nil }
        if today > now {
            return today
        }
        return calendar.date(byAdding: .day, value: 1, to: today)
    }

    private static func looksLikeRepeatingLine(_ lower: String) -> Bool {
        lower.contains("shutdown at")
            || lower.contains("wakeorpoweron at")
            || lower.contains("wakepoweron at")
            || lower.contains("wake at")
            || lower.contains("poweron at")
            || lower.contains("sleep at")
    }

    private static func parseRepeatingLine(_ line: String) -> RepeatingPowerEvent? {
        let lower = line.lowercased()
        let kind: RepeatingEventKind
        if lower.contains("shutdown at") {
            kind = .shutdown
        } else if lower.contains("wakeorpoweron at") {
            kind = .wakeOrPowerOn
        } else if lower.contains("wakepoweron at") {
            kind = .wakeOrPowerOn
        } else if lower.contains("poweron at") {
            kind = .powerOn
        } else if lower.contains("wake at") {
            kind = .wake
        } else if lower.contains("sleep at") {
            kind = .sleep
        } else {
            return nil
        }

        guard let time = parseTime(from: line) else { return nil }
        let days = parseDaysDescription(from: line)
        return RepeatingPowerEvent(kind: kind, time: time, daysDescription: days)
    }

    static func parseTime(from line: String) -> TimeOfDay? {
        let pattern = #"(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([AaPp][Mm])?"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(line.startIndex..<line.endIndex, in: line)
        guard let match = regex.firstMatch(in: line, range: range) else { return nil }

        func group(_ index: Int) -> String? {
            let ns = match.range(at: index)
            guard ns.location != NSNotFound, let swiftRange = Range(ns, in: line) else { return nil }
            return String(line[swiftRange])
        }

        guard var hour = Int(group(1) ?? ""), let minute = Int(group(2) ?? "") else { return nil }
        if let meridiem = group(4)?.uppercased() {
            if meridiem == "AM" {
                if hour == 12 { hour = 0 }
            } else if meridiem == "PM" {
                if hour < 12 { hour += 12 }
            }
        }
        return TimeOfDay(hour: hour, minute: minute)
    }

    private static func parseDaysDescription(from line: String) -> String {
        let lower = line.lowercased()
        if lower.contains("every day") { return "every day" }
        let dayNames = [
            "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
            "weekdays", "weekends"
        ]
        let found = dayNames.filter { lower.contains($0) }
        if found.isEmpty {
            if let atRange = lower.range(of: " at ") {
                return String(line[atRange.upperBound...]).trimmingCharacters(in: .whitespaces)
            }
            return ""
        }
        return found.joined(separator: " ")
    }
}
