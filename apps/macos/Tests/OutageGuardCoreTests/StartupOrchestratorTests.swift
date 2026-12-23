import XCTest
@testable import OutageGuardCore

final class StartupOrchestratorTests: XCTestCase {
    func testAlreadyConnectedLaunchesAppsInOrder() async {
        let env = TestEnvironment()
        env.vpn.state = .connected
        env.config.startupApps = [
            StartupApp(id: "1", name: "Editor", bundlePath: "/Applications/Editor.app", launchHidden: false),
            StartupApp(id: "2", name: "Agent", bundlePath: "/Applications/Agent.app", launchHidden: true),
            StartupApp(id: "3", name: "Off", bundlePath: "/Applications/Off.app", enabled: false)
        ]
        let report = await env.orchestrator().run()
        XCTAssertEqual(report.outcome, .completed)
        XCTAssertEqual(report.launchedApps, ["/Applications/Editor.app", "/Applications/Agent.app"])
        XCTAssertEqual(env.apps.launches.map(\.hidden), [false, true])
        XCTAssertTrue(env.vpn.startCalls.isEmpty)
        XCTAssertTrue(env.bootGuard.done)
    }

    func testConnectsOnRetry() async {
        let env = TestEnvironment()
        env.vpn.state = .disconnected
        env.vpn.connectAfterStarts = 2
        env.config.vpn.fallbackAppPath = ""
        env.config.vpn.retryIntervalSeconds = 1
        env.config.startupApps = [
            StartupApp(id: "1", name: "Editor", bundlePath: "/Applications/Editor.app")
        ]
        let report = await env.orchestrator().run()
        XCTAssertEqual(report.outcome, .completed)
        XCTAssertTrue(report.vpnConnected)
        XCTAssertGreaterThanOrEqual(env.vpn.startCalls.count, 2)
        XCTAssertEqual(report.launchedApps, ["/Applications/Editor.app"])
    }

    func testTriggersFallbackApp() async {
        let env = TestEnvironment()
        env.vpn.state = .disconnected
        env.vpn.connectAfterStarts = 100
        env.vpn.connectWhenFallbackLaunched = true
        env.config.vpn.fallbackAppPath = "/Applications/MyVPN.app"
        env.config.vpn.fallbackLaunchAfterSeconds = 2
        env.config.vpn.retryIntervalSeconds = 1
        env.config.vpn.vpnWaitTimeoutSeconds = 20
        let report = await env.orchestrator().run()
        XCTAssertTrue(report.launchedFallbackApp)
        XCTAssertTrue(env.apps.launches.contains { $0.path == "/Applications/MyVPN.app" && $0.hidden })
        XCTAssertTrue(report.vpnConnected)
        XCTAssertEqual(report.outcome, .completed)
    }

    func testTimeoutFailOpenLaunchesApps() async {
        let env = TestEnvironment()
        env.vpn.state = .disconnected
        env.vpn.connectAfterStarts = 100
        env.config.vpn.fallbackAppPath = ""
        env.config.vpn.vpnWaitTimeoutSeconds = 3
        env.config.vpn.retryIntervalSeconds = 1
        env.config.vpn.timeoutBehavior = .openAppsAnyway
        env.config.startupApps = [
            StartupApp(id: "1", name: "Editor", bundlePath: "/Applications/Editor.app")
        ]
        let report = await env.orchestrator().run()
        XCTAssertEqual(report.outcome, .completedVPNTimedOutFailOpen)
        XCTAssertEqual(report.launchedApps, ["/Applications/Editor.app"])
        XCTAssertFalse(env.notifier.messages.isEmpty)
    }

    func testTimeoutFailClosedDoesNotLaunchApps() async {
        let env = TestEnvironment()
        env.vpn.state = .disconnected
        env.vpn.connectAfterStarts = 100
        env.config.vpn.fallbackAppPath = ""
        env.config.vpn.vpnWaitTimeoutSeconds = 3
        env.config.vpn.retryIntervalSeconds = 1
        env.config.vpn.timeoutBehavior = .keepWaiting
        env.config.startupApps = [
            StartupApp(id: "1", name: "Editor", bundlePath: "/Applications/Editor.app")
        ]
        let report = await env.orchestrator().run()
        XCTAssertEqual(report.outcome, .abortedVPNTimedOutFailClosed)
        XCTAssertTrue(report.launchedApps.isEmpty)
        XCTAssertTrue(env.apps.launches.isEmpty)
        XCTAssertFalse(env.bootGuard.done)
    }

    func testBootGuardSkipsUnlessForced() async {
        let env = TestEnvironment()
        env.bootGuard.done = true
        env.vpn.state = .connected
        env.config.startupApps = [
            StartupApp(id: "1", name: "Editor", bundlePath: "/Applications/Editor.app")
        ]
        let skipped = await env.orchestrator().run()
        XCTAssertEqual(skipped.outcome, .skippedAlreadyDone)
        XCTAssertTrue(env.apps.launches.isEmpty)

        let forced = await env.orchestrator().run(options: StartupOptions(force: true))
        XCTAssertEqual(forced.outcome, .completed)
        XCTAssertEqual(forced.launchedApps, ["/Applications/Editor.app"])
    }

    func testNetworkTimeoutFailClosed() async {
        let env = TestEnvironment()
        env.network.ready = false
        env.config.vpn.networkWaitTimeoutSeconds = 2
        env.config.vpn.timeoutBehavior = .keepWaiting
        let report = await env.orchestrator().run()
        XCTAssertEqual(report.outcome, .abortedNetworkTimedOutFailClosed)
        XCTAssertTrue(env.apps.launches.isEmpty)
    }
}

private final class TestEnvironment: @unchecked Sendable {
    var config = OutageGuardConfig.default
    let network = MockNetwork()
    let vpn = MockVPN()
    let apps = MockApps()
    let clock = MockClock()
    let logger = MockLogger()
    let notifier = MockNotifier()
    let bootGuard = MockBootGuard()

    init() {
        config.vpn.settleDelaySeconds = 0
        config.general.interAppLaunchDelaySeconds = 0
        config.vpn.serviceName = "MyVPN"
        apps.vpn = vpn
    }

    func orchestrator() -> StartupOrchestrator {
        StartupOrchestrator(
            config: config,
            network: network,
            vpn: vpn,
            apps: apps,
            clock: clock,
            logger: logger,
            notifier: notifier,
            bootGuard: bootGuard
        )
    }
}

private final class MockNetwork: NetworkChecking, @unchecked Sendable {
    var ready = true
    func hasDefaultRoute() async -> Bool { ready }
}

private final class MockVPN: VPNControlling, @unchecked Sendable {
    var state: VPNConnectionState = .disconnected
    var startCalls: [String] = []
    var connectAfterStarts = 1
    var connectWhenFallbackLaunched = false

    func status(serviceName: String) async -> VPNConnectionState { state }

    func start(serviceName: String) async throws {
        startCalls.append(serviceName)
        if startCalls.count >= connectAfterStarts {
            state = .connected
        } else {
            state = .connecting
        }
    }
}

private final class MockApps: AppLaunching, @unchecked Sendable {
    struct Launch: Equatable {
        var path: String
        var hidden: Bool
    }

    var launches: [Launch] = []
    var vpn: MockVPN?

    func launchApp(bundlePath: String, hidden: Bool) async throws {
        launches.append(Launch(path: bundlePath, hidden: hidden))
        if vpn?.connectWhenFallbackLaunched == true {
            vpn?.state = .connected
        }
    }
}

private final class MockClock: StartupClock, @unchecked Sendable {
    var current = Date(timeIntervalSince1970: 1_800_000_000)

    func now() -> Date { current }

    func sleep(seconds: TimeInterval) async {
        current = current.addingTimeInterval(seconds)
    }
}

private final class MockLogger: StartupLogging, @unchecked Sendable {
    var lines: [String] = []
    func log(_ message: String) async { lines.append(message) }
}

private final class MockNotifier: StartupNotifying, @unchecked Sendable {
    var messages: [String] = []
    func notify(title: String, body: String) async { messages.append("\(title): \(body)") }
}

private final class MockBootGuard: BootGuarding, @unchecked Sendable {
    var done = false
    func isDone() async -> Bool { done }
    func markDone() async { done = true }
}
