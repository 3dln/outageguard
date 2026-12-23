import Foundation

public enum DoctorSeverity: String, Equatable, Sendable, Codable {
    case ok
    case warning
    case error
}

public struct DoctorCheck: Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var detail: String
    public var severity: DoctorSeverity

    public init(id: String, title: String, detail: String, severity: DoctorSeverity) {
        self.id = id
        self.title = title
        self.detail = detail
        self.severity = severity
    }
}

public enum FileVaultParser {
    public static func isEnabled(_ output: String) -> Bool? {
        let lower = output.lowercased()
        if lower.contains("filevault is on") { return true }
        if lower.contains("filevault is off") { return false }
        return nil
    }
}

public enum ScheduleMismatch {
    public static func pmsetMatches(plan: ShutdownPlan, snapshot: PmsetScheduleSnapshot) -> Bool {
        guard let shutdown = snapshot.shutdownEvent, let wake = snapshot.wakeEvent else {
            return false
        }
        return shutdown.time == plan.pmsetShutdown && wake.time == plan.powerOn
    }
}
