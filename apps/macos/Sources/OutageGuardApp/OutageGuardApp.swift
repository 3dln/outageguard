import AppKit
import OutageGuardCore
import OutageGuardMacOS
import SwiftUI

@main
enum OutageGuardMain {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        if args.contains("--help") || args.contains("-h") {
            print(helpText)
            return
        }
        if let index = args.firstIndex(of: "--validate-config") {
            let path = args.indices.contains(index + 1) ? args[index + 1] : "config.example.json"
            validateConfig(path: path)
            return
        }
        if args.contains("--run-startup") {
            let force = args.contains("--force")
            let semaphore = DispatchSemaphore(value: 0)
            Task {
                let report = await LiveStartup.run(force: force)
                FileHandle.standardOutput.write(Data("OutageGuard startup: \(report.outcome)\n".utf8))
                semaphore.signal()
            }
            semaphore.wait()
            return
        }

        OutageGuardApp.main()
    }

    private static func validateConfig(path: String) {
        let url = URL(fileURLWithPath: ConfigPaths.expandTilde(path))
        do {
            let data = try Data(contentsOf: url)
            _ = try OutageGuardConfig.decode(from: data)
            print("Config OK: \(url.path)")
        } catch {
            fputs("Config invalid: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static let helpText = """
    OutageGuard — scheduled outage helper

    Usage:
      OutageGuard                     Launch the menu bar app
      OutageGuard --run-startup       Run the VPN-first startup gate
      OutageGuard --run-startup --force
      OutageGuard --validate-config <path>
      OutageGuard --help
    """
}

struct OutageGuardApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(model)
        } label: {
            Image(systemName: model.config.schedule.enabled ? "bolt.horizontal.circle.fill" : "bolt.horizontal.circle")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}
