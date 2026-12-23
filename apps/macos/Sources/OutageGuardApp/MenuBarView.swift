import AppKit
import OutageGuardCore
import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: iconName)
                    .foregroundStyle(iconColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.t("app.name"))
                        .font(.headline)
                    Text(model.t("app.subtitle"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(model.vpnState.rawValue.capitalized)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(badgeColor.opacity(0.15))
                    .clipShape(Capsule())
            }

            Divider()

            labeled(model.t("menu.vpn"), model.config.vpn.enabled ? model.config.vpn.serviceName : model.t("menu.disabled"))
            labeled(model.t("menu.nextShutdown"), model.nextShutdownSummary)

            if let error = model.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !model.statusMessage.isEmpty {
                Text(model.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Button(model.t("menu.runStartup")) { model.runStartupCheck() }
            Button(model.vpnState == .connected ? model.t("menu.disconnectVPN") : model.t("menu.connectVPN")) {
                if model.vpnState == .connected {
                    model.disconnectVPN()
                } else {
                    model.connectVPN()
                }
            }
            Button(model.t("menu.copyPrompt")) { model.copyPrompt() }
            Button(model.t("menu.openSettings")) { openSettings() }
            Divider()
            Button(model.t("menu.quit")) { NSApp.terminate(nil) }
        }
        .padding(14)
        .frame(width: 320)
        .environment(\.layoutDirection, L10n.isRTL ? .rightToLeft : .leftToRight)
        .onAppear { model.refreshLiveStatus() }
    }

    private var iconName: String {
        if model.config.schedule.enabled {
            return "bolt.horizontal.circle.fill"
        }
        return "bolt.horizontal.circle"
    }

    private var iconColor: Color {
        model.vpnState == .connected ? .green : .orange
    }

    private var badgeColor: Color {
        switch model.vpnState {
        case .connected: return .green
        case .connecting: return .yellow
        default: return .orange
        }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
        }
        .font(.callout)
    }

    private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        if #available(macOS 14.0, *) {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        } else {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }
}
