import XCTest
@testable import OutageGuardCore

final class ScheduleCalculatorTests: XCTestCase {
    func testNormalDaySubtractsTenMinuteWarning() throws {
        let plan = try ScheduleCalculator.plan(
            desiredShutdown: TimeOfDay(hour: 8, minute: 55)!,
            powerOn: TimeOfDay(hour: 11, minute: 15)!,
            days: .everyday,
            warningLeadMinutes: 10
        )
        XCTAssertEqual(plan.pmsetShutdown, TimeOfDay(hour: 8, minute: 45)!)
        XCTAssertEqual(plan.shutdownWarning, TimeOfDay(hour: 8, minute: 45)!)
        XCTAssertEqual(plan.shutdownDayOffset, 0)
        XCTAssertEqual(plan.pmsetShutdownDays.raw, "MTWRFSU")
        XCTAssertEqual(
            ScheduleCalculator.pmsetRepeatCommand(plan: plan),
            "/usr/bin/pmset repeat shutdown MTWRFSU 08:45:00 wakeorpoweron MTWRFSU 11:15:00"
        )
    }

    func testMidnightWraparoundMovesTriggerToPreviousDay() throws {
        let plan = try ScheduleCalculator.plan(
            desiredShutdown: TimeOfDay(hour: 0, minute: 5)!,
            powerOn: TimeOfDay(hour: 6, minute: 0)!,
            days: .everyday,
            warningLeadMinutes: 10
        )
        XCTAssertEqual(plan.pmsetShutdown, TimeOfDay(hour: 23, minute: 55)!)
        XCTAssertEqual(plan.shutdownDayOffset, -1)
        XCTAssertEqual(plan.pmsetShutdownDays.raw, "MTWRFSU")
    }

    func testDayMaskRotatesWhenShutdownWrapsPastMidnight() throws {
        let weekdays = WeekdayMask(parsing: "MTWRF")!
        let plan = try ScheduleCalculator.plan(
            desiredShutdown: TimeOfDay(hour: 0, minute: 5)!,
            powerOn: TimeOfDay(hour: 7, minute: 0)!,
            days: weekdays,
            warningLeadMinutes: 10
        )
        XCTAssertEqual(plan.pmsetShutdown, TimeOfDay(hour: 23, minute: 55)!)
        XCTAssertEqual(plan.shutdownDayOffset, -1)
        // Monday 00:05 desired → Sunday 23:55 trigger, and so on.
        XCTAssertEqual(plan.pmsetShutdownDays.raw, "MTWRFSU".filter { "UMTWR".contains($0) })
        XCTAssertEqual(plan.pmsetShutdownDays.raw, "MTWRU")
        XCTAssertEqual(plan.powerOnDays.raw, "MTWRF")
    }

    func testMondayOnlyWrapsToSunday() throws {
        let monday = WeekdayMask(parsing: "M")!
        let plan = try ScheduleCalculator.plan(
            desiredShutdown: TimeOfDay(hour: 0, minute: 5)!,
            powerOn: TimeOfDay(hour: 8, minute: 0)!,
            days: monday,
            warningLeadMinutes: 10
        )
        XCTAssertEqual(plan.pmsetShutdownDays.raw, "U")
    }

    func testZeroLeadKeepsDesiredTime() throws {
        let plan = try ScheduleCalculator.plan(
            desiredShutdown: TimeOfDay(hour: 8, minute: 55)!,
            powerOn: TimeOfDay(hour: 11, minute: 15)!,
            days: .everyday,
            warningLeadMinutes: 0
        )
        XCTAssertEqual(plan.pmsetShutdown, TimeOfDay(hour: 8, minute: 55)!)
        XCTAssertEqual(plan.shutdownDayOffset, 0)
    }

    func testExactTenMinuteBoundaryStaysOnSameDay() throws {
        let plan = try ScheduleCalculator.plan(
            desiredShutdown: TimeOfDay(hour: 0, minute: 10)!,
            powerOn: TimeOfDay(hour: 6, minute: 0)!,
            days: WeekdayMask(parsing: "T")!,
            warningLeadMinutes: 10
        )
        XCTAssertEqual(plan.pmsetShutdown, TimeOfDay(hour: 0, minute: 0)!)
        XCTAssertEqual(plan.shutdownDayOffset, 0)
        XCTAssertEqual(plan.pmsetShutdownDays.raw, "T")
    }

    func testInvalidLeadThrows() {
        XCTAssertThrowsError(
            try ScheduleCalculator.plan(
                desiredShutdown: TimeOfDay(hour: 8, minute: 55)!,
                powerOn: TimeOfDay(hour: 11, minute: 15)!,
                days: .everyday,
                warningLeadMinutes: -1
            )
        )
    }

    func testTimeParsingAndFormatting() {
        XCTAssertEqual(TimeOfDay(parsing: "8:55")?.formatted, "08:55")
        XCTAssertEqual(TimeOfDay(parsing: "08:55:00")?.pmsetFormatted, "08:55:00")
        XCTAssertNil(TimeOfDay(parsing: "24:00"))
        XCTAssertNil(TimeOfDay(parsing: "08:55:01"))
    }

    func testWeekdayMaskRejectsUnknownLetters() {
        XCTAssertNil(WeekdayMask(parsing: "XYZ"))
        XCTAssertEqual(WeekdayMask(parsing: "m,t,w")?.raw, "MTW")
    }
}
