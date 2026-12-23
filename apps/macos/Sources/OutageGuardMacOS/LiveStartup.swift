import Foundation
import OutageGuardCore

public enum LiveStartup {
    public static func run(force: Bool) async -> StartupReport {
        let store = ConfigStore()
        let config = (try? store.load()) ?? .default
        let logger = FileStartupLogger()
        let orchestrator = StartupOrchestrator(
            config: config,
            network: MacNetworkChecker(),
            vpn: MacVPNClient(),
            apps: MacAppLauncher(),
            clock: SystemStartupClock(),
            logger: logger,
            notifier: MacNotifier(),
            bootGuard: FileBootGuard()
        )
        return await orchestrator.run(options: StartupOptions(force: force))
    }
}
