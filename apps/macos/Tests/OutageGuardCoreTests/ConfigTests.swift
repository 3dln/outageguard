import XCTest
@testable import OutageGuardCore

final class ConfigTests: XCTestCase {
    func testDefaultRoundTrip() throws {
        let original = OutageGuardConfig.default
        let data = try original.jsonData()
        let decoded = try OutageGuardConfig.decode(from: data)
        XCTAssertEqual(decoded.schemaVersion, 1)
        XCTAssertEqual(decoded.schedule.desiredShutdown.formatted, "08:55")
        XCTAssertEqual(decoded.schedule.macosWarningLeadMinutes, 10)
        XCTAssertEqual(decoded.vpn.serviceName, "MyVPN")
        XCTAssertEqual(decoded.vpn.timeoutBehavior, .openAppsAnyway)
        XCTAssertEqual(decoded.vpn.networkWaitTimeoutSeconds, 60)
        XCTAssertEqual(decoded.vpn.vpnWaitTimeoutSeconds, 90)
        XCTAssertEqual(decoded.vpn.settleDelaySeconds, 3)
        XCTAssertEqual(decoded, original)
    }

    func testExampleJSONDecodes() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("config.example.json")
        let data = try Data(contentsOf: url)
        let config = try OutageGuardConfig.decode(from: data)
        XCTAssertEqual(config.startupApps.count, 2)
        XCTAssertEqual(config.startupApps[1].launchHidden, true)
        XCTAssertEqual(config.aiPrompt.syncTargets, ["~/.claude/CLAUDE.md"])
    }

    func testValidationRejectsEmptyVPNNameWhenEnabled() {
        var config = OutageGuardConfig.default
        config.vpn.serviceName = "  "
        XCTAssertThrowsError(try config.validate())
    }

    func testStoreSaveAndLoad() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("outageguard-config-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = ConfigStore(fileURL: directory.appendingPathComponent("config.json"))
        var config = OutageGuardConfig.default
        config.vpn.serviceName = "MyVPN"
        config.startupApps = [
            StartupApp(id: "1", name: "Example", bundlePath: "/Applications/Example.app")
        ]
        try store.save(config)
        let loaded = try store.load()
        XCTAssertEqual(loaded, config)
    }

    func testMissingFileLoadsDefaults() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString).json")
        let store = ConfigStore(fileURL: url)
        XCTAssertEqual(try store.load(), .default)
    }

    func testTildeExpansion() {
        XCTAssertEqual(ConfigPaths.expandTilde("~/Documents", home: "/Users/Alice"), "/Users/Alice/Documents")
        XCTAssertEqual(ConfigPaths.expandTilde("~", home: "/Users/Alice"), "/Users/Alice")
    }
}
