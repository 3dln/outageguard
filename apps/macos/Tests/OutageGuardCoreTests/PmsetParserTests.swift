import XCTest
@testable import OutageGuardCore

final class PmsetParserTests: XCTestCase {
    func testParsesEverydayRepeatingEvents() {
        let output = """
        Repeating power events:
          wakepoweron at 11:15AM every day
          shutdown at 8:45AM every day

        Scheduled power events:
         [0]  wake at 12/24/2026 11:15:00 by 'com.apple.alarm.user-invisible-wake'
        """
        let snapshot = PmsetScheduleParser.parse(output)
        XCTAssertEqual(snapshot.repeating.count, 2)
        XCTAssertEqual(snapshot.shutdownEvent?.time, TimeOfDay(hour: 8, minute: 45)!)
        XCTAssertEqual(snapshot.wakeEvent?.time, TimeOfDay(hour: 11, minute: 15)!)
        XCTAssertEqual(snapshot.shutdownEvent?.daysDescription, "every day")
    }

    func testParsesTwentyFourHourAndWeekdayList() {
        let output = """
        Repeating power events:
          shutdown at 23:55:00 Sunday Monday Tuesday Wednesday Thursday
          wakeorpoweron at 07:00:00 Monday Tuesday Wednesday Thursday Friday
        """
        let snapshot = PmsetScheduleParser.parse(output)
        XCTAssertEqual(snapshot.shutdownEvent?.time, TimeOfDay(hour: 23, minute: 55)!)
        XCTAssertEqual(snapshot.wakeEvent?.time, TimeOfDay(hour: 7, minute: 0)!)
        XCTAssertTrue(snapshot.shutdownEvent?.daysDescription.contains("sunday") == true)
    }

    func testParsesPMTimes() {
        let output = """
        Repeating power events:
          shutdown at 11:05PM every day
          wake at 12:15AM every day
        """
        let snapshot = PmsetScheduleParser.parse(output)
        XCTAssertEqual(snapshot.shutdownEvent?.time, TimeOfDay(hour: 23, minute: 5)!)
        XCTAssertEqual(snapshot.wakeEvent?.time, TimeOfDay(hour: 0, minute: 15)!)
    }

    func testEmptyOutputYieldsNoEvents() {
        let snapshot = PmsetScheduleParser.parse("")
        XCTAssertTrue(snapshot.repeating.isEmpty)
        XCTAssertNil(snapshot.shutdownEvent)
    }

    func testNextShutdownCountdownAddsWarningLead() {
        let output = """
        Repeating power events:
          shutdown at 8:45AM every day
          wakepoweron at 11:15AM every day
        """
        let snapshot = PmsetScheduleParser.parse(output)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 8, minute: 0))!
        let trigger = PmsetScheduleParser.nextShutdownTrigger(from: snapshot, now: now, calendar: calendar)!
        let desired = PmsetScheduleParser.nextDesiredShutdown(
            from: snapshot,
            warningLeadMinutes: 10,
            now: now,
            calendar: calendar
        )!
        XCTAssertEqual(calendar.component(.hour, from: trigger), 8)
        XCTAssertEqual(calendar.component(.minute, from: trigger), 45)
        XCTAssertEqual(calendar.component(.hour, from: desired), 8)
        XCTAssertEqual(calendar.component(.minute, from: desired), 55)
    }

    func testScheduleMismatchDetection() throws {
        let plan = try ScheduleCalculator.plan(from: .default)
        let matching = PmsetScheduleParser.parse("""
        Repeating power events:
          shutdown at 8:45AM every day
          wakepoweron at 11:15AM every day
        """)
        let mismatch = PmsetScheduleParser.parse("""
        Repeating power events:
          shutdown at 9:00AM every day
          wakepoweron at 11:15AM every day
        """)
        XCTAssertTrue(ScheduleMismatch.pmsetMatches(plan: plan, snapshot: matching))
        XCTAssertFalse(ScheduleMismatch.pmsetMatches(plan: plan, snapshot: mismatch))
    }
}
