import Foundation

public protocol NetworkChecking: Sendable {
    func hasDefaultRoute() async -> Bool
}

public protocol VPNControlling: Sendable {
    func status(serviceName: String) async -> VPNConnectionState
    func start(serviceName: String) async throws
}

public protocol AppLaunching: Sendable {
    func launchApp(bundlePath: String, hidden: Bool) async throws
}

public protocol StartupClock: Sendable {
    func now() -> Date
    func sleep(seconds: TimeInterval) async
}

public protocol StartupLogging: Sendable {
    func log(_ message: String) async
}

public protocol StartupNotifying: Sendable {
    func notify(title: String, body: String) async
}

public protocol BootGuarding: Sendable {
    func isDone() async -> Bool
    func markDone() async
}

public struct SystemStartupClock: StartupClock {
    public init() {}

    public func now() -> Date { Date() }

    public func sleep(seconds: TimeInterval) async {
        let nanos = UInt64(max(0, seconds) * 1_000_000_000)
        try? await Task.sleep(nanoseconds: nanos)
    }
}

public struct StartupOptions: Equatable, Sendable {
    public var force: Bool

    public init(force: Bool = false) {
        self.force = force
    }
}

public enum StartupOutcome: Equatable, Sendable {
    case skippedAlreadyDone
    case completed
    case completedVPNTimedOutFailOpen
    case abortedVPNTimedOutFailClosed
    case abortedNetworkTimedOutFailClosed
}

public struct StartupReport: Equatable, Sendable {
    public var outcome: StartupOutcome
    public var launchedApps: [String]
    public var launchedFallbackApp: Bool
    public var vpnConnected: Bool
    public var networkReady: Bool

    public init(
        outcome: StartupOutcome,
        launchedApps: [String],
        launchedFallbackApp: Bool,
        vpnConnected: Bool,
        networkReady: Bool
    ) {
        self.outcome = outcome
        self.launchedApps = launchedApps
        self.launchedFallbackApp = launchedFallbackApp
        self.vpnConnected = vpnConnected
        self.networkReady = networkReady
    }
}

public struct StartupOrchestrator: Sendable {
    public var config: OutageGuardConfig
    public var network: any NetworkChecking
    public var vpn: any VPNControlling
    public var apps: any AppLaunching
    public var clock: any StartupClock
    public var logger: any StartupLogging
    public var notifier: any StartupNotifying
    public var bootGuard: any BootGuarding

    public init(
        config: OutageGuardConfig,
        network: any NetworkChecking,
        vpn: any VPNControlling,
        apps: any AppLaunching,
        clock: any StartupClock,
        logger: any StartupLogging,
        notifier: any StartupNotifying,
        bootGuard: any BootGuarding
    ) {
        self.config = config
        self.network = network
        self.vpn = vpn
        self.apps = apps
        self.clock = clock
        self.logger = logger
        self.notifier = notifier
        self.bootGuard = bootGuard
    }

    public func run(options: StartupOptions = StartupOptions()) async -> StartupReport {
        if await bootGuard.isDone() && !options.force {
            await logger.log("Startup already completed for this boot session; skipping. Pass --force to override.")
            return StartupReport(
                outcome: .skippedAlreadyDone,
                launchedApps: [],
                launchedFallbackApp: false,
                vpnConnected: false,
                networkReady: false
            )
        }

        await logger.log("OutageGuard startup gate starting.")

        let networkReady = await waitForNetwork()
        if !networkReady {
            await logger.log("Default network route was not ready before the timeout.")
            await notifier.notify(
                title: "OutageGuard",
                body: "Network was not ready before the timeout."
            )
            if config.vpn.timeoutBehavior == .keepWaiting {
                await logger.log("Fail-closed: not launching gated apps.")
                return StartupReport(
                    outcome: .abortedNetworkTimedOutFailClosed,
                    launchedApps: [],
                    launchedFallbackApp: false,
                    vpnConnected: false,
                    networkReady: false
                )
            }
        }

        var vpnConnected = !config.vpn.enabled
        var launchedFallback = false
        if config.vpn.enabled {
            let vpnResult = await waitForVPN()
            vpnConnected = vpnResult.connected
            launchedFallback = vpnResult.launchedFallback
            if !vpnConnected {
                await logger.log("VPN '\(config.vpn.serviceName)' did not reach Connected before the timeout.")
                await notifier.notify(
                    title: "OutageGuard",
                    body: "VPN \(config.vpn.serviceName) did not connect before the timeout."
                )
                if config.vpn.timeoutBehavior == .keepWaiting {
                    await logger.log("Fail-closed: not launching gated apps.")
                    return StartupReport(
                        outcome: .abortedVPNTimedOutFailClosed,
                        launchedApps: [],
                        launchedFallbackApp: launchedFallback,
                        vpnConnected: false,
                        networkReady: networkReady
                    )
                }
                await logger.log("Fail-open: launching gated apps anyway.")
            } else if config.vpn.settleDelaySeconds > 0 {
                await logger.log("VPN connected; settling for \(config.vpn.settleDelaySeconds)s.")
                await clock.sleep(seconds: TimeInterval(config.vpn.settleDelaySeconds))
            }
        }

        let launched = await launchGatedApps()
        await bootGuard.markDone()
        await logger.log("Startup gate finished. Launched \(launched.count) app(s).")

        let outcome: StartupOutcome
        if config.vpn.enabled && !vpnConnected {
            outcome = .completedVPNTimedOutFailOpen
        } else {
            outcome = .completed
        }

        return StartupReport(
            outcome: outcome,
            launchedApps: launched,
            launchedFallbackApp: launchedFallback,
            vpnConnected: vpnConnected,
            networkReady: networkReady
        )
    }

    private func waitForNetwork() async -> Bool {
        let timeout = TimeInterval(config.vpn.networkWaitTimeoutSeconds)
        let start = clock.now()
        await logger.log("Waiting up to \(Int(timeout))s for a default network route.")
        while true {
            if await network.hasDefaultRoute() {
                await logger.log("Default network route is ready.")
                return true
            }
            if clock.now().timeIntervalSince(start) >= timeout {
                return false
            }
            await clock.sleep(seconds: 1)
        }
    }

    private func waitForVPN() async -> (connected: Bool, launchedFallback: Bool) {
        let name = config.vpn.serviceName
        let timeout = TimeInterval(config.vpn.vpnWaitTimeoutSeconds)
        let retry = TimeInterval(max(1, config.vpn.retryIntervalSeconds))
        let fallbackAfter = TimeInterval(max(0, config.vpn.fallbackLaunchAfterSeconds))
        let start = clock.now()
        var launchedFallback = false
        var lastStartAttempt: Date?

        await logger.log("Waiting up to \(Int(timeout))s for VPN '\(name)'.")

        while true {
            let state = await vpn.status(serviceName: name)
            await logger.log("VPN '\(name)' state: \(state.rawValue).")
            if state.isConnected {
                return (true, launchedFallback)
            }

            let elapsed = clock.now().timeIntervalSince(start)
            if elapsed >= timeout {
                return (false, launchedFallback)
            }

            if state != .disconnecting {
                let shouldStart = lastStartAttempt == nil
                    || clock.now().timeIntervalSince(lastStartAttempt!) >= retry
                if shouldStart {
                    do {
                        try await vpn.start(serviceName: name)
                        lastStartAttempt = clock.now()
                        await logger.log("Requested VPN start for '\(name)'.")
                    } catch {
                        lastStartAttempt = clock.now()
                        await logger.log("VPN start failed: \(error.localizedDescription)")
                    }
                }
            }

            if !launchedFallback,
               !config.vpn.fallbackAppPath.isEmpty,
               elapsed >= fallbackAfter {
                do {
                    try await apps.launchApp(bundlePath: config.vpn.fallbackAppPath, hidden: true)
                    launchedFallback = true
                    await logger.log("Opened fallback VPN app in the background.")
                } catch {
                    launchedFallback = true
                    await logger.log("Fallback VPN app launch failed: \(error.localizedDescription)")
                }
            }

            await clock.sleep(seconds: retry)
        }
    }

    private func launchGatedApps() async -> [String] {
        var launched: [String] = []
        let enabled = config.startupApps.filter(\.enabled)
        for (index, app) in enabled.enumerated() {
            do {
                try await apps.launchApp(bundlePath: app.bundlePath, hidden: app.launchHidden)
                launched.append(app.bundlePath)
                await logger.log("Launched \(app.name) hidden=\(app.launchHidden).")
            } catch {
                await logger.log("Failed to launch \(app.name): \(error.localizedDescription)")
            }
            if index < enabled.count - 1, config.general.interAppLaunchDelaySeconds > 0 {
                await clock.sleep(seconds: TimeInterval(config.general.interAppLaunchDelaySeconds))
            }
        }
        return launched
    }
}
