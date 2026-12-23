import Foundation

public struct ShutdownPlan: Equatable, Sendable {
    public var desiredShutdown: TimeOfDay
    public var warningLeadMinutes: Int
    /// Time passed to `pmset repeat shutdown`. The warning appears at this time;
    /// the Mac actually powers off `warningLeadMinutes` later.
    public var pmsetShutdown: TimeOfDay
    public var shutdownWarning: TimeOfDay
    /// `-1` when the `pmset` trigger falls on the previous calendar day.
    public var shutdownDayOffset: Int
    public var pmsetShutdownDays: WeekdayMask
    public var powerOn: TimeOfDay
    public var powerOnDays: WeekdayMask
    public var desiredShutdownDays: WeekdayMask

    public init(
        desiredShutdown: TimeOfDay,
        warningLeadMinutes: Int,
        pmsetShutdown: TimeOfDay,
        shutdownWarning: TimeOfDay,
        shutdownDayOffset: Int,
        pmsetShutdownDays: WeekdayMask,
        powerOn: TimeOfDay,
        powerOnDays: WeekdayMask,
        desiredShutdownDays: WeekdayMask
    ) {
        self.desiredShutdown = desiredShutdown
        self.warningLeadMinutes = warningLeadMinutes
        self.pmsetShutdown = pmsetShutdown
        self.shutdownWarning = shutdownWarning
        self.shutdownDayOffset = shutdownDayOffset
        self.pmsetShutdownDays = pmsetShutdownDays
        self.powerOn = powerOn
        self.powerOnDays = powerOnDays
        self.desiredShutdownDays = desiredShutdownDays
    }
}

public enum ScheduleError: Error, Equatable, LocalizedError {
    case invalidLeadMinutes(Int)

    public var errorDescription: String? {
        switch self {
        case .invalidLeadMinutes(let value):
            return "Warning lead minutes must be between 0 and 120 (got \(value))."
        }
    }
}

public enum ScheduleCalculator {
    public static func plan(from schedule: ScheduleConfig) throws -> ShutdownPlan {
        try plan(
            desiredShutdown: schedule.desiredShutdown,
            powerOn: schedule.powerOn,
            days: schedule.daysOfWeek,
            warningLeadMinutes: schedule.macosWarningLeadMinutes
        )
    }

    public static func plan(
        desiredShutdown: TimeOfDay,
        powerOn: TimeOfDay,
        days: WeekdayMask,
        warningLeadMinutes: Int
    ) throws -> ShutdownPlan {
        guard (0...120).contains(warningLeadMinutes) else {
            throw ScheduleError.invalidLeadMinutes(warningLeadMinutes)
        }
        let shifted = desiredShutdown.subtracting(minutes: warningLeadMinutes)
        let pmsetDays = shifted.dayOffset < 0 ? days.rotatedBackwardOneDay() : days
        return ShutdownPlan(
            desiredShutdown: desiredShutdown,
            warningLeadMinutes: warningLeadMinutes,
            pmsetShutdown: shifted.time,
            shutdownWarning: shifted.time,
            shutdownDayOffset: shifted.dayOffset,
            pmsetShutdownDays: pmsetDays,
            powerOn: powerOn,
            powerOnDays: days,
            desiredShutdownDays: days
        )
    }

    /// Exact `pmset repeat` argument string (no shell). Validated separately before execution.
    public static func pmsetRepeatCommand(plan: ShutdownPlan) -> String {
        [
            "/usr/bin/pmset",
            "repeat",
            "shutdown",
            plan.pmsetShutdownDays.pmsetString,
            plan.pmsetShutdown.pmsetFormatted,
            "wakeorpoweron",
            plan.powerOnDays.pmsetString,
            plan.powerOn.pmsetFormatted
        ].joined(separator: " ")
    }

    public static func pmsetCancelCommand() -> String {
        "/usr/bin/pmset repeat cancel"
    }
}
