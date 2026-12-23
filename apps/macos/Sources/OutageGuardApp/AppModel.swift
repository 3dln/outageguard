import AppKit
import Foundation
import OutageGuardCore
import OutageGuardMacOS
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
    @Published var config: OutageGuardConfig
    @Published var vpnServices: [VPNService] = []
    @Published var vpnState: VPNConnectionState = .unknown
    @Published var nextShutdownSummary: String = "—"
    @Published var doctorChecks: [DoctorCheck] = []
    @Published var logText: String = ""
    @Published var statusMessage: String = ""
    @Published var promptPreview: String = ""
    @Published var markerPreview: String = ""
    @Published var loginItemDuplicates: [LoginItem] = []
    @Published var launchAgentStatus = LaunchAgentStatus(
        installed: false,
        loaded: false,
        plistPath: "",
        programPath: nil
    )
    @Published var lastError: String?

    private let store = ConfigStore()
    private let pmset = PmsetService()
    private let vpn = MacVPNClient()
    private let doctor = DoctorService()
    private let launchAgent = LaunchAgentManager()
    private let logger = FileStartupLogger()

    init() {
        self.config = (try? store.load()) ?? .default
        L10n.language = config.general.language
        refreshPromptPreview()
    }

    var resolvedLanguage: AppLanguage { L10n.resolvedLanguage() }

    func t(_ key: String) -> String { L10n.t(key) }

    func save() {
        do {
            try config.validate()
            try store.save(config)
            L10n.language = config.general.language
            refreshPromptPreview()
            statusMessage = t("status.saved")
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    func refreshLiveStatus() {
        vpnServices = (try? vpn.listServices()) ?? []
        if config.vpn.enabled, !config.vpn.serviceName.isEmpty {
            vpnState = (try? vpn.statusSync(serviceName: config.vpn.serviceName)) ?? .unknown
        } else {
            vpnState = .unknown
        }
        nextShutdownSummary = computeNextShutdownSummary()
        launchAgentStatus = launchAgent.status()
        loginItemDuplicates = LoginItemsService.duplicates(of: config.startupApps)
        refreshPromptPreview()
    }

    func refreshDoctor() {
        doctorChecks = doctor.run(config: config)
        refreshLiveStatus()
    }

    func refreshLogs() {
        logText = logger.read()
    }

    func clearLogs() {
        logger.clear()
        refreshLogs()
    }

    func revealLogs() {
        let url = ConfigPaths.startupLogURL()
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func copyLogs() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(logText, forType: .string)
        statusMessage = t("status.copied")
    }

    func applySchedule() {
        save()
        do {
            if config.schedule.enabled {
                let plan = try ScheduleCalculator.plan(from: config.schedule)
                try pmset.apply(plan: plan)
                statusMessage = t("status.scheduleApplied")
            } else {
                try pmset.cancel()
                statusMessage = t("status.scheduleCancelled")
            }
            lastError = nil
            refreshLiveStatus()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func cancelSchedule() {
        do {
            try pmset.cancel()
            statusMessage = t("status.scheduleCancelled")
            lastError = nil
            refreshLiveStatus()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func connectVPN() {
        do {
            try vpn.startSync(serviceName: config.vpn.serviceName)
            refreshLiveStatus()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func disconnectVPN() {
        do {
            try vpn.stopSync(serviceName: config.vpn.serviceName)
            refreshLiveStatus()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func runStartupCheck(force: Bool = true) {
        Task {
            let report = await LiveStartup.run(force: force)
            await MainActor.run {
                self.statusMessage = "\(self.t("status.startupFinished")) \(report.outcome)"
                self.refreshLiveStatus()
                self.refreshLogs()
            }
        }
    }

    func copyPrompt() {
        refreshPromptPreview()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(promptPreview, forType: .string)
        statusMessage = t("status.copied")
    }

    func previewMarkerSync() {
        do {
            let target = primarySyncTarget()
            let result = try MarkerSync.applyToFile(url: target, body: renderedPrompt(), action: .preview)
            markerPreview = result.updated
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    func syncPrompt() {
        save()
        do {
            for raw in config.aiPrompt.syncTargets {
                let url = URL(fileURLWithPath: ConfigPaths.expandTilde(raw))
                _ = try MarkerSync.applyToFile(url: url, body: renderedPrompt(), action: .upsert)
            }
            statusMessage = t("status.promptSynced")
            lastError = nil
            previewMarkerSync()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func removePromptBlocks() {
        do {
            for raw in config.aiPrompt.syncTargets {
                let url = URL(fileURLWithPath: ConfigPaths.expandTilde(raw))
                _ = try MarkerSync.applyToFile(url: url, body: "", action: .remove)
            }
            statusMessage = t("status.promptRemoved")
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    func addStartupApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let name = url.deletingPathExtension().lastPathComponent
        config.startupApps.append(
            StartupApp(name: name, bundlePath: url.path, enabled: true, launchHidden: false)
        )
        save()
        refreshLiveStatus()
    }

    func removeStartupApp(_ app: StartupApp) {
        config.startupApps.removeAll { $0.id == app.id }
        save()
    }

    func moveStartupApp(from offsets: IndexSet, to destination: Int) {
        config.startupApps.move(fromOffsets: offsets, toOffset: destination)
        save()
    }

    func chooseFallbackApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        config.vpn.fallbackAppPath = url.path
        save()
    }

    func removeLoginItem(_ item: LoginItem) {
        do {
            try LoginItemsService.remove(named: item.name)
            refreshLiveStatus()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func installLaunchAgent() {
        do {
            let binary = currentBinaryPath()
            try launchAgent.install(binaryPath: binary)
            statusMessage = t("status.agentInstalled")
            refreshLiveStatus()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func uninstallLaunchAgent() {
        do {
            try launchAgent.uninstall()
            statusMessage = t("status.agentRemoved")
            refreshLiveStatus()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func schedulePreview() -> String {
        (try? ScheduleCalculator.plan(from: config.schedule)).map {
            ScheduleCalculator.pmsetRepeatCommand(plan: $0)
        } ?? ""
    }

    func refreshPromptPreview() {
        promptPreview = renderedPrompt()
    }

    private func renderedPrompt() -> String {
        let variables = (try? PromptVariables.from(config: config))
            ?? PromptVariables(
                outageStart: config.schedule.outageStart.formatted,
                outageEnd: config.schedule.outageEnd.formatted,
                shutdownWarning: config.schedule.desiredShutdown.formatted,
                shutdownAt: config.schedule.desiredShutdown.formatted,
                powerOnAt: config.schedule.powerOn.formatted,
                timezone: TimeZone.current.identifier,
                preStopMinutes: String(config.schedule.preStopMinutes),
                vpnName: config.vpn.serviceName
            )
        return PromptTemplate.render(config.aiPrompt.template, variables: variables)
    }

    private func primarySyncTarget() -> URL {
        let raw = config.aiPrompt.syncTargets.first ?? "~/.claude/CLAUDE.md"
        return URL(fileURLWithPath: ConfigPaths.expandTilde(raw))
    }

    private func computeNextShutdownSummary() -> String {
        guard config.schedule.enabled else { return t("status.scheduleOff") }
        guard let snapshot = try? pmset.currentSchedule() else { return "—" }
        guard let date = PmsetScheduleParser.nextDesiredShutdown(
            from: snapshot,
            warningLeadMinutes: config.schedule.macosWarningLeadMinutes,
            now: Date()
        ) else {
            return t("status.noSchedule")
        }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        let remaining = max(0, Int(date.timeIntervalSinceNow / 60))
        return "\(formatter.string(from: date)) · \(remaining)m"
    }

    private func currentBinaryPath() -> String {
        if let executable = Bundle.main.executablePath, FileManager.default.isExecutableFile(atPath: executable) {
            return executable
        }
        return CommandLine.arguments[0]
    }
}
