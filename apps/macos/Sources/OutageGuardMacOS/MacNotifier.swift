import Foundation
import OutageGuardCore
import UserNotifications

public struct MacNotifier: StartupNotifying, Sendable {
    public init() {}

    public func notify(title: String, body: String) async {
        notifySync(title: title, body: body)
    }

    public func notifySync(title: String, body: String) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(
            identifier: "io.outageguard.\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        center.add(request, withCompletionHandler: nil)

        // Fallback for CLI / LaunchAgent contexts where the notification center may be unavailable.
        let script = "display notification \"\(ShellSafety.appleScriptString(body))\" with title \"\(ShellSafety.appleScriptString(title))\""
        _ = try? ProcessRunner.run("/usr/bin/osascript", arguments: ["-e", script])
    }
}
