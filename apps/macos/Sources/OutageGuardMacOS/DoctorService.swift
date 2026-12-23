import Foundation
import OutageGuardCore

public struct DoctorService: Sendable {
    public init() {}

    public func run(config: OutageGuardConfig) -> [DoctorCheck] {
        var checks: [DoctorCheck] = []
        checks.append(fileVaultCheck())
        checks.append(contentsOf: scheduleChecks(config: config))
        checks.append(contentsOf: vpnChecks(config: config))
        checks.append(launchAgentCheck())
        checks.append(loginItemsCheck(config: config))
        return checks
    }

    public func fileVaultEnabled() -> Bool? {
        guard let result = try? ProcessRunner.run("/usr/bin/fdesetup", arguments: ["status"]) else {
            return nil
        }
        return FileVaultParser.isEnabled(result.stdout + result.stderr)
    }

    private func fileVaultCheck() -> DoctorCheck {
        switch fileVaultEnabled() {
        case true:
            return DoctorCheck(
                id: "filevault",
                title: "FileVault",
                detail: "FileVault is On. Automatic login is unavailable, so the Mac will stop at the lock screen after a scheduled power-on. A UPS can keep the Mac awake through short outages instead.",
                severity: .warning
            )
        case false:
            return DoctorCheck(
                id: "filevault",
                title: "FileVault",
                detail: "FileVault is Off. Auto-login can be enabled if you want unattended boot after an outage.",
                severity: .ok
            )
        case nil:
            return DoctorCheck(
                id: "filevault",
                title: "FileVault",
                detail: "Could not read FileVault status.",
                severity: .warning
            )
        }
    }

    private func scheduleChecks(config: OutageGuardConfig) -> [DoctorCheck] {
        do {
            let snapshot = try PmsetService().currentSchedule()
            if !config.schedule.enabled {
                if snapshot.shutdownEvent != nil {
                    return [
                        DoctorCheck(
                            id: "pmset",
                            title: "Power schedule",
                            detail: "Schedule is disabled in OutageGuard, but pmset still has a repeating shutdown.",
                            severity: .warning
                        )
                    ]
                }
                return [
                    DoctorCheck(
                        id: "pmset",
                        title: "Power schedule",
                        detail: "Repeating shutdown is disabled.",
                        severity: .ok
                    )
                ]
            }
            let plan = try ScheduleCalculator.plan(from: config.schedule)
            if ScheduleMismatch.pmsetMatches(plan: plan, snapshot: snapshot) {
                return [
                    DoctorCheck(
                        id: "pmset",
                        title: "Power schedule",
                        detail: "pmset matches the saved plan (trigger \(plan.pmsetShutdown.formatted), wake \(plan.powerOn.formatted)).",
                        severity: .ok
                    )
                ]
            }
            let live = snapshot.shutdownEvent.map { $0.time.formatted } ?? "none"
            return [
                DoctorCheck(
                    id: "pmset",
                    title: "Power schedule",
                    detail: "Saved plan expects pmset shutdown at \(plan.pmsetShutdown.formatted), but the live trigger is \(live). Re-apply the schedule.",
                    severity: .error
                )
            ]
        } catch {
            return [
                DoctorCheck(
                    id: "pmset",
                    title: "Power schedule",
                    detail: error.localizedDescription,
                    severity: .error
                )
            ]
        }
    }

    private func vpnChecks(config: OutageGuardConfig) -> [DoctorCheck] {
        guard config.vpn.enabled else {
            return [
                DoctorCheck(
                    id: "vpn",
                    title: "VPN",
                    detail: "VPN-first startup is disabled.",
                    severity: .ok
                )
            ]
        }
        do {
            let services = try MacVPNClient().listServices()
            guard let match = services.first(where: { $0.name == config.vpn.serviceName }) else {
                return [
                    DoctorCheck(
                        id: "vpn",
                        title: "VPN",
                        detail: "No macOS VPN service named '\(config.vpn.serviceName)' was found. Add it in System Settings first.",
                        severity: .error
                    )
                ]
            }
            let live = (try? MacVPNClient().statusSync(serviceName: config.vpn.serviceName)) ?? match.state
            let severity: DoctorSeverity = live == .connected ? .ok : .warning
            return [
                DoctorCheck(
                    id: "vpn",
                    title: "VPN",
                    detail: "Service '\(match.name)' is \(live.rawValue).",
                    severity: severity
                )
            ]
        } catch {
            return [
                DoctorCheck(
                    id: "vpn",
                    title: "VPN",
                    detail: error.localizedDescription,
                    severity: .error
                )
            ]
        }
    }

    private func launchAgentCheck() -> DoctorCheck {
        let status = LaunchAgentManager().status()
        if status.installed && status.loaded {
            return DoctorCheck(
                id: "launchagent",
                title: "LaunchAgent",
                detail: "Installed and loaded at \(status.plistPath).",
                severity: .ok
            )
        }
        if status.installed {
            return DoctorCheck(
                id: "launchagent",
                title: "LaunchAgent",
                detail: "Plist is installed but not loaded.",
                severity: .warning
            )
        }
        return DoctorCheck(
            id: "launchagent",
            title: "LaunchAgent",
            detail: "Startup LaunchAgent is not installed.",
            severity: .warning
        )
    }

    private func loginItemsCheck(config: OutageGuardConfig) -> DoctorCheck {
        let duplicates = LoginItemsService.duplicates(of: config.startupApps)
        if duplicates.isEmpty {
            return DoctorCheck(
                id: "loginitems",
                title: "Login Items",
                detail: "No gated startup app is duplicated in macOS Login Items.",
                severity: .ok
            )
        }
        let names = duplicates.map(\.name).joined(separator: ", ")
        return DoctorCheck(
            id: "loginitems",
            title: "Login Items",
            detail: "These gated apps are also Login Items and may launch before the VPN: \(names).",
            severity: .warning
        )
    }
}
