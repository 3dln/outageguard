import OutageGuardCore
import OutageGuardMacOS
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        TabView {
            ScheduleTab()
                .tabItem { Label(model.t("tab.schedule"), systemImage: "clock") }
            VPNStartupTab()
                .tabItem { Label(model.t("tab.vpn"), systemImage: "network") }
            AppsTab()
                .tabItem { Label(model.t("tab.apps"), systemImage: "square.stack.3d.up") }
            PromptTab()
                .tabItem { Label(model.t("tab.prompt"), systemImage: "text.badge.checkmark") }
            ReadinessTab()
                .tabItem { Label(model.t("tab.readiness"), systemImage: "stethoscope") }
            GeneralTab()
                .tabItem { Label(model.t("tab.general"), systemImage: "gearshape") }
        }
        .padding(16)
        .frame(minWidth: 720, minHeight: 520)
        .environment(\.layoutDirection, L10n.isRTL ? .rightToLeft : .leftToRight)
        .onAppear {
            model.refreshLiveStatus()
            model.refreshDoctor()
            model.refreshLogs()
        }
    }
}

private struct ScheduleTab: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Toggle(model.t("schedule.enabled"), isOn: $model.config.schedule.enabled)
            timeField(model.t("schedule.outageStart"), text: timeBinding(\.schedule.outageStart))
            timeField(model.t("schedule.outageEnd"), text: timeBinding(\.schedule.outageEnd))
            timeField(model.t("schedule.desiredShutdown"), text: timeBinding(\.schedule.desiredShutdown))
            timeField(model.t("schedule.powerOn"), text: timeBinding(\.schedule.powerOn))
            TextField(model.t("schedule.days"), text: daysBinding)
            Stepper(
                "\(model.t("schedule.warningLead")): \(model.config.schedule.macosWarningLeadMinutes)",
                value: $model.config.schedule.macosWarningLeadMinutes,
                in: 0...30
            )
            Stepper(
                "\(model.t("schedule.preStop")): \(model.config.schedule.preStopMinutes)",
                value: $model.config.schedule.preStopMinutes,
                in: 0...60
            )
            Text(model.t("schedule.offsetHelp"))
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(model.schedulePreview())
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
            HStack {
                Button(model.t("schedule.apply")) { model.applySchedule() }
                Button(model.t("schedule.cancel")) { model.cancelSchedule() }
                Button(model.t("action.save")) { model.save() }
            }
            statusFooter
        }
    }

    private var daysBinding: Binding<String> {
        Binding(
            get: { model.config.schedule.daysOfWeek.raw },
            set: { if let mask = WeekdayMask(parsing: $0) { model.config.schedule.daysOfWeek = mask } }
        )
    }

    private func timeBinding(_ keyPath: WritableKeyPath<OutageGuardConfig, TimeOfDay>) -> Binding<String> {
        Binding(
            get: { model.config[keyPath: keyPath].formatted },
            set: { if let time = TimeOfDay(parsing: $0) { model.config[keyPath: keyPath] = time } }
        )
    }

    private func timeField(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text)
    }
}

private struct VPNStartupTab: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Toggle(model.t("vpn.enabled"), isOn: $model.config.vpn.enabled)
            Picker(model.t("vpn.service"), selection: $model.config.vpn.serviceName) {
                Text(model.config.vpn.serviceName).tag(model.config.vpn.serviceName)
                ForEach(model.vpnServices) { service in
                    Text("\(service.name) (\(service.state.rawValue))").tag(service.name)
                }
            }
            TextField(model.t("vpn.serviceManual"), text: $model.config.vpn.serviceName)
            HStack {
                TextField(model.t("vpn.fallback"), text: $model.config.vpn.fallbackAppPath)
                Button(model.t("action.choose")) { model.chooseFallbackApp() }
            }
            Stepper("\(model.t("vpn.networkTimeout")): \(model.config.vpn.networkWaitTimeoutSeconds)s", value: $model.config.vpn.networkWaitTimeoutSeconds, in: 5...300)
            Stepper("\(model.t("vpn.vpnTimeout")): \(model.config.vpn.vpnWaitTimeoutSeconds)s", value: $model.config.vpn.vpnWaitTimeoutSeconds, in: 5...600)
            Stepper("\(model.t("vpn.settle")): \(model.config.vpn.settleDelaySeconds)s", value: $model.config.vpn.settleDelaySeconds, in: 0...30)
            Picker(model.t("vpn.timeoutBehavior"), selection: $model.config.vpn.timeoutBehavior) {
                Text(model.t("vpn.failOpen")).tag(TimeoutBehavior.openAppsAnyway)
                Text(model.t("vpn.failClosed")).tag(TimeoutBehavior.keepWaiting)
            }
            Text(model.t("vpn.help"))
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Button(model.t("action.save")) { model.save() }
                Button(model.t("menu.connectVPN")) { model.connectVPN() }
                Button(model.t("menu.runStartup")) { model.runStartupCheck() }
            }
            statusFooter
        }
    }
}

private struct AppsTab: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.t("apps.help"))
                .font(.caption)
                .foregroundStyle(.secondary)
            List {
                ForEach($model.config.startupApps) { $app in
                    HStack {
                        Toggle("", isOn: $app.enabled)
                            .labelsHidden()
                        VStack(alignment: .leading) {
                            Text(app.name)
                            Text(app.bundlePath)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle(model.t("apps.hidden"), isOn: $app.launchHidden)
                        Button(model.t("action.remove")) { model.removeStartupApp(app) }
                    }
                }
                .onMove(perform: model.moveStartupApp)
            }
            Stepper(
                "\(model.t("apps.delay")): \(model.config.general.interAppLaunchDelaySeconds)s",
                value: $model.config.general.interAppLaunchDelaySeconds,
                in: 0...30
            )
            if !model.loginItemDuplicates.isEmpty {
                Text(model.t("apps.duplicates"))
                    .foregroundStyle(.orange)
                ForEach(model.loginItemDuplicates) { item in
                    HStack {
                        Text(item.name)
                        Spacer()
                        Button(model.t("apps.removeLoginItem")) { model.removeLoginItem(item) }
                    }
                }
            }
            HStack {
                Button(model.t("apps.add")) { model.addStartupApp() }
                Button(model.t("action.save")) { model.save() }
            }
            statusFooter
        }
    }
}

private struct PromptTab: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.t("prompt.help"))
                .font(.caption)
                .foregroundStyle(.secondary)
            TextEditor(text: $model.config.aiPrompt.template)
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 160)
            Text(model.t("prompt.preview"))
                .font(.headline)
            ScrollView {
                Text(model.promptPreview)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(minHeight: 100)
            TextField(model.t("prompt.targets"), text: targetsBinding)
            HStack {
                Button(model.t("menu.copyPrompt")) { model.copyPrompt() }
                Button(model.t("prompt.previewSync")) { model.previewMarkerSync() }
                Button(model.t("prompt.sync")) { model.syncPrompt() }
                Button(model.t("prompt.remove")) { model.removePromptBlocks() }
                Button(model.t("action.save")) { model.save() }
            }
            if !model.markerPreview.isEmpty {
                ScrollView {
                    Text(model.markerPreview)
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(minHeight: 80)
            }
            statusFooter
        }
        .onChange(of: model.config.aiPrompt.template) { _ in
            model.refreshPromptPreview()
        }
    }

    private var targetsBinding: Binding<String> {
        Binding(
            get: { model.config.aiPrompt.syncTargets.joined(separator: ", ") },
            set: {
                model.config.aiPrompt.syncTargets = $0
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
            }
        )
    }
}

private struct ReadinessTab: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button(model.t("doctor.refresh")) { model.refreshDoctor() }
                Button(model.t("agent.install")) { model.installLaunchAgent() }
                Button(model.t("agent.uninstall")) { model.uninstallLaunchAgent() }
            }
            ForEach(model.doctorChecks) { check in
                HStack(alignment: .top) {
                    Circle()
                        .fill(color(for: check.severity))
                        .frame(width: 10, height: 10)
                        .padding(.top, 5)
                    VStack(alignment: .leading) {
                        Text(check.title).font(.headline)
                        Text(check.detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Divider()
            HStack {
                Text(model.t("logs.title")).font(.headline)
                Spacer()
                Button(model.t("logs.refresh")) { model.refreshLogs() }
                Button(model.t("logs.copy")) { model.copyLogs() }
                Button(model.t("logs.clear")) { model.clearLogs() }
                Button(model.t("logs.reveal")) { model.revealLogs() }
            }
            ScrollView {
                Text(model.logText.isEmpty ? model.t("logs.empty") : model.logText)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            statusFooter
        }
    }

    private func color(for severity: DoctorSeverity) -> Color {
        switch severity {
        case .ok: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}

private struct GeneralTab: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Picker(model.t("general.language"), selection: $model.config.general.language) {
                Text(model.t("general.system")).tag(AppLanguage.system)
                Text("English").tag(AppLanguage.en)
                Text("فارسی").tag(AppLanguage.fa)
            }
            Text(model.t("general.about"))
                .foregroundStyle(.secondary)
            Link("https://github.com/3dln/outageguard", destination: URL(string: "https://github.com/3dln/outageguard")!)
            Button(model.t("action.save")) { model.save() }
            statusFooter
        }
    }
}

private var statusFooter: some View {
    StatusFooter()
}

private struct StatusFooter: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if let error = model.lastError {
            Text(error).foregroundStyle(.red).font(.caption)
        } else if !model.statusMessage.isEmpty {
            Text(model.statusMessage).foregroundStyle(.secondary).font(.caption)
        }
    }
}
