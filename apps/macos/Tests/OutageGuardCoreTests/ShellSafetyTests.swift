import XCTest
@testable import OutageGuardCore

final class ShellSafetyTests: XCTestCase {
    func testPosixQuoteEscapesSingleQuotes() {
        XCTAssertEqual(ShellSafety.posixSingleQuote("MyVPN"), "'MyVPN'")
        XCTAssertEqual(ShellSafety.posixSingleQuote("Alice's VPN"), "'Alice'\"'\"'s VPN'")
    }

    func testAppleScriptEscaping() {
        XCTAssertEqual(ShellSafety.appleScriptString(#"say "hi""#), #"say \"hi\""#)
        XCTAssertEqual(ShellSafety.appleScriptString(#"a\b"#), #"a\\b"#)
    }

    func testAllowedPmsetCommands() throws {
        let plan = try ScheduleCalculator.plan(from: .default)
        let command = ScheduleCalculator.pmsetRepeatCommand(plan: plan)
        XCTAssertTrue(ShellSafety.isAllowedPmsetCommand(command))
        XCTAssertTrue(ShellSafety.isAllowedPmsetCommand(ScheduleCalculator.pmsetCancelCommand()))
    }

    func testRejectsInjectedPmsetCommands() {
        XCTAssertFalse(ShellSafety.isAllowedPmsetCommand("/usr/bin/pmset repeat cancel; rm -rf /"))
        XCTAssertFalse(ShellSafety.isAllowedPmsetCommand("pmset repeat shutdown MTWRFSU 08:45:00 wakeorpoweron MTWRFSU 11:15:00"))
        XCTAssertFalse(ShellSafety.isAllowedPmsetCommand("/usr/bin/pmset repeat shutdown MTWRFSU 08:45:00 wakeorpoweron MTWRFSU 11:15:00 && echo pwned"))
        XCTAssertFalse(ShellSafety.isAllowedPmsetCommand("/usr/bin/pmset sleepnow"))
    }

    func testVPNNameSafetyAndPreview() {
        XCTAssertTrue(ShellSafety.isSafeVPNServiceName("MyVPN"))
        XCTAssertFalse(ShellSafety.isSafeVPNServiceName(""))
        XCTAssertFalse(ShellSafety.isSafeVPNServiceName("bad\nname"))
        XCTAssertEqual(
            ShellSafety.scutilStartPreview(serviceName: "MyVPN"),
            "/usr/sbin/scutil --nc start 'MyVPN'"
        )
        XCTAssertEqual(
            ShellSafety.scutilStatusPreview(serviceName: "Alice's VPN"),
            "/usr/sbin/scutil --nc status 'Alice'\"'\"'s VPN'"
        )
    }
}
