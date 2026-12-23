import Foundation

public struct PromptVariables: Equatable, Sendable {
    public var outageStart: String
    public var outageEnd: String
    public var shutdownWarning: String
    public var shutdownAt: String
    public var powerOnAt: String
    public var timezone: String
    public var preStopMinutes: String
    public var vpnName: String

    public init(
        outageStart: String,
        outageEnd: String,
        shutdownWarning: String,
        shutdownAt: String,
        powerOnAt: String,
        timezone: String,
        preStopMinutes: String,
        vpnName: String
    ) {
        self.outageStart = outageStart
        self.outageEnd = outageEnd
        self.shutdownWarning = shutdownWarning
        self.shutdownAt = shutdownAt
        self.powerOnAt = powerOnAt
        self.timezone = timezone
        self.preStopMinutes = preStopMinutes
        self.vpnName = vpnName
    }

    public static func from(config: OutageGuardConfig, timezone: TimeZone = .current) throws -> PromptVariables {
        let plan = try ScheduleCalculator.plan(from: config.schedule)
        return PromptVariables(
            outageStart: config.schedule.outageStart.formatted,
            outageEnd: config.schedule.outageEnd.formatted,
            shutdownWarning: plan.shutdownWarning.formatted,
            shutdownAt: config.schedule.desiredShutdown.formatted,
            powerOnAt: config.schedule.powerOn.formatted,
            timezone: timezone.identifier,
            preStopMinutes: String(config.schedule.preStopMinutes),
            vpnName: config.vpn.serviceName
        )
    }

    public var dictionary: [String: String] {
        [
            "OUTAGE_START": outageStart,
            "OUTAGE_END": outageEnd,
            "SHUTDOWN_WARNING": shutdownWarning,
            "SHUTDOWN_AT": shutdownAt,
            "POWER_ON_AT": powerOnAt,
            "TIMEZONE": timezone,
            "PRE_STOP_MINUTES": preStopMinutes,
            "VPN_NAME": vpnName
        ]
    }
}

public enum PromptTemplate {
    public static let defaultTemplate = """
    ## OutageGuard — scheduled power outage

    Timezone: {{TIMEZONE}}
    Outage window: {{OUTAGE_START}}–{{OUTAGE_END}}
    Stop risky work {{PRE_STOP_MINUTES}} minutes before the shutdown warning.
    Shutdown warning: {{SHUTDOWN_WARNING}}
    Actual shutdown: {{SHUTDOWN_AT}}
    Power-on: {{POWER_ON_AT}}
    VPN after boot: {{VPN_NAME}}

    ### Before the outage
    - Stop writes that can corrupt state: package installs, database migrations, in-progress commits, large file saves, and model downloads.
    - Write a short WIP checkpoint: what you were doing, current branch, failing tests, next command, and any running servers.
    - Do not leave modal dialogs, unsaved editors, or password prompts open.
    - Prefer finishing the current atomic step over starting a new long task.

    ### After power returns
    - Run `date` and compare it with the checkpoint. If the machine just booted, assume the previous session ended at {{SHUTDOWN_AT}}.
    - Read the WIP checkpoint before editing files.
    - Restart only the dev processes you need (servers, watchers, tunnels). Do not assume they survived.
    - If the network or VPN is not ready, wait and retry instead of hammering remotes.
    """

    public static let knownKeys: Set<String> = [
        "OUTAGE_START",
        "OUTAGE_END",
        "SHUTDOWN_WARNING",
        "SHUTDOWN_AT",
        "POWER_ON_AT",
        "TIMEZONE",
        "PRE_STOP_MINUTES",
        "VPN_NAME"
    ]

    public static func render(_ template: String, variables: PromptVariables) -> String {
        var output = template
        for (key, value) in variables.dictionary {
            output = output.replacingOccurrences(of: "{{\(key)}}", with: value)
        }
        return output
    }

    public static func unresolvedPlaceholders(in rendered: String) -> [String] {
        let pattern = #"\{\{([A-Z0-9_]+)\}\}"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(rendered.startIndex..<rendered.endIndex, in: rendered)
        return regex.matches(in: rendered, range: range).compactMap { match in
            guard let swiftRange = Range(match.range(at: 1), in: rendered) else { return nil }
            return String(rendered[swiftRange])
        }
    }
}
