import XCTest
@testable import OutageGuardCore

final class PromptTemplateTests: XCTestCase {
    func testRendersAllKnownVariables() throws {
        var config = OutageGuardConfig.default
        config.vpn.serviceName = "MyVPN"
        let variables = try PromptVariables.from(
            config: config,
            timezone: TimeZone(identifier: "Asia/Tehran")!
        )
        let rendered = PromptTemplate.render(PromptTemplate.defaultTemplate, variables: variables)
        XCTAssertTrue(rendered.contains("09:00"))
        XCTAssertTrue(rendered.contains("11:00"))
        XCTAssertTrue(rendered.contains("08:45")) // warning = 08:55 - 10m
        XCTAssertTrue(rendered.contains("08:55"))
        XCTAssertTrue(rendered.contains("11:15"))
        XCTAssertTrue(rendered.contains("Asia/Tehran"))
        XCTAssertTrue(rendered.contains("15"))
        XCTAssertTrue(rendered.contains("MyVPN"))
        XCTAssertTrue(PromptTemplate.unresolvedPlaceholders(in: rendered).isEmpty)
        XCTAssertTrue(rendered.contains("WIP checkpoint"))
        XCTAssertTrue(rendered.contains("modal dialogs"))
        XCTAssertTrue(rendered.contains("`date`"))
    }

    func testLeavesUnknownPlaceholdersVisible() {
        let variables = PromptVariables(
            outageStart: "09:00",
            outageEnd: "11:00",
            shutdownWarning: "08:45",
            shutdownAt: "08:55",
            powerOnAt: "11:15",
            timezone: "UTC",
            preStopMinutes: "15",
            vpnName: "MyVPN"
        )
        let rendered = PromptTemplate.render("Hello {{VPN_NAME}} {{UNKNOWN_KEY}}", variables: variables)
        XCTAssertEqual(rendered, "Hello MyVPN {{UNKNOWN_KEY}}")
        XCTAssertEqual(PromptTemplate.unresolvedPlaceholders(in: rendered), ["UNKNOWN_KEY"])
    }
}
