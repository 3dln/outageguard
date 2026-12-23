import Foundation

public enum TimeoutBehavior: String, Codable, Sendable, CaseIterable {
    /// Launch gated apps even if the VPN did not connect (safer for remote access).
    case openAppsAnyway
    /// Do not launch gated apps if the VPN did not connect.
    case keepWaiting
}

public enum AppLanguage: String, Codable, Sendable, CaseIterable {
    case system
    case en
    case fa
}

public struct ScheduleConfig: Equatable, Codable, Sendable {
    public var enabled: Bool
    public var outageStart: TimeOfDay
    public var outageEnd: TimeOfDay
    public var desiredShutdown: TimeOfDay
    public var powerOn: TimeOfDay
    public var daysOfWeek: WeekdayMask
    /// Minutes subtracted from `desiredShutdown` because `pmset repeat shutdown`
    /// shows a countdown warning before powering off. Default is 10 on macOS.
    public var macosWarningLeadMinutes: Int
    /// How many minutes before the warning AI tools should stop risky writes.
    public var preStopMinutes: Int

    public init(
        enabled: Bool = true,
        outageStart: TimeOfDay = TimeOfDay(hour: 9, minute: 0)!,
        outageEnd: TimeOfDay = TimeOfDay(hour: 11, minute: 0)!,
        desiredShutdown: TimeOfDay = TimeOfDay(hour: 8, minute: 55)!,
        powerOn: TimeOfDay = TimeOfDay(hour: 11, minute: 15)!,
        daysOfWeek: WeekdayMask = .everyday,
        macosWarningLeadMinutes: Int = 10,
        preStopMinutes: Int = 15
    ) {
        self.enabled = enabled
        self.outageStart = outageStart
        self.outageEnd = outageEnd
        self.desiredShutdown = desiredShutdown
        self.powerOn = powerOn
        self.daysOfWeek = daysOfWeek
        self.macosWarningLeadMinutes = macosWarningLeadMinutes
        self.preStopMinutes = preStopMinutes
    }

    public static let `default` = ScheduleConfig()
}

public struct VPNConfig: Equatable, Codable, Sendable {
    public var enabled: Bool
    public var serviceName: String
    public var fallbackAppPath: String
    public var networkWaitTimeoutSeconds: Int
    public var vpnWaitTimeoutSeconds: Int
    public var settleDelaySeconds: Int
    public var retryIntervalSeconds: Int
    public var fallbackLaunchAfterSeconds: Int
    public var timeoutBehavior: TimeoutBehavior

    public init(
        enabled: Bool = true,
        serviceName: String = "MyVPN",
        fallbackAppPath: String = "",
        networkWaitTimeoutSeconds: Int = 60,
        vpnWaitTimeoutSeconds: Int = 90,
        settleDelaySeconds: Int = 3,
        retryIntervalSeconds: Int = 5,
        fallbackLaunchAfterSeconds: Int = 8,
        timeoutBehavior: TimeoutBehavior = .openAppsAnyway
    ) {
        self.enabled = enabled
        self.serviceName = serviceName
        self.fallbackAppPath = fallbackAppPath
        self.networkWaitTimeoutSeconds = networkWaitTimeoutSeconds
        self.vpnWaitTimeoutSeconds = vpnWaitTimeoutSeconds
        self.settleDelaySeconds = settleDelaySeconds
        self.retryIntervalSeconds = retryIntervalSeconds
        self.fallbackLaunchAfterSeconds = fallbackLaunchAfterSeconds
        self.timeoutBehavior = timeoutBehavior
    }

    public static let `default` = VPNConfig()
}

public struct StartupApp: Equatable, Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var bundlePath: String
    public var enabled: Bool
    public var launchHidden: Bool

    public init(
        id: String = UUID().uuidString,
        name: String,
        bundlePath: String,
        enabled: Bool = true,
        launchHidden: Bool = false
    ) {
        self.id = id
        self.name = name
        self.bundlePath = bundlePath
        self.enabled = enabled
        self.launchHidden = launchHidden
    }
}

public struct AIPromptConfig: Equatable, Codable, Sendable {
    public var template: String
    public var syncTargets: [String]

    public init(
        template: String = PromptTemplate.defaultTemplate,
        syncTargets: [String] = ["~/.claude/CLAUDE.md"]
    ) {
        self.template = template
        self.syncTargets = syncTargets
    }

    public static let `default` = AIPromptConfig()
}

public struct GeneralConfig: Equatable, Codable, Sendable {
    public var language: AppLanguage
    public var interAppLaunchDelaySeconds: Int

    public init(
        language: AppLanguage = .system,
        interAppLaunchDelaySeconds: Int = 2
    ) {
        self.language = language
        self.interAppLaunchDelaySeconds = interAppLaunchDelaySeconds
    }

    public static let `default` = GeneralConfig()
}

/// Portable configuration shared by the macOS app and future platform ports.
public struct OutageGuardConfig: Equatable, Codable, Sendable {
    public var schemaVersion: Int
    public var schedule: ScheduleConfig
    public var vpn: VPNConfig
    public var startupApps: [StartupApp]
    public var aiPrompt: AIPromptConfig
    public var general: GeneralConfig

    public init(
        schemaVersion: Int = 1,
        schedule: ScheduleConfig = .default,
        vpn: VPNConfig = .default,
        startupApps: [StartupApp] = [],
        aiPrompt: AIPromptConfig = .default,
        general: GeneralConfig = .default
    ) {
        self.schemaVersion = schemaVersion
        self.schedule = schedule
        self.vpn = vpn
        self.startupApps = startupApps
        self.aiPrompt = aiPrompt
        self.general = general
    }

    public static let `default` = OutageGuardConfig()

    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    public static let decoder = JSONDecoder()

    public func jsonData() throws -> Data {
        try Self.encoder.encode(self)
    }

    public static func decode(from data: Data) throws -> OutageGuardConfig {
        var config = try decoder.decode(OutageGuardConfig.self, from: data)
        try config.validate()
        return config
    }

    public mutating func validate() throws {
        if schemaVersion < 1 {
            throw ConfigError.unsupportedSchema(schemaVersion)
        }
        if schedule.macosWarningLeadMinutes < 0 || schedule.macosWarningLeadMinutes > 120 {
            throw ConfigError.invalidWarningLead(schedule.macosWarningLeadMinutes)
        }
        if schedule.preStopMinutes < 0 || schedule.preStopMinutes > 180 {
            throw ConfigError.invalidPreStop(schedule.preStopMinutes)
        }
        if vpn.networkWaitTimeoutSeconds < 1 || vpn.vpnWaitTimeoutSeconds < 1 {
            throw ConfigError.invalidTimeout
        }
        if vpn.settleDelaySeconds < 0 || vpn.retryIntervalSeconds < 1 {
            throw ConfigError.invalidTimeout
        }
        if general.interAppLaunchDelaySeconds < 0 {
            throw ConfigError.invalidTimeout
        }
        if vpn.enabled && vpn.serviceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw ConfigError.missingVPNName
        }
        if vpn.serviceName.contains(where: { $0.isNewline }) {
            throw ConfigError.unsafeVPNName
        }
    }
}

public enum ConfigError: Error, Equatable, LocalizedError {
    case unsupportedSchema(Int)
    case invalidWarningLead(Int)
    case invalidPreStop(Int)
    case invalidTimeout
    case missingVPNName
    case unsafeVPNName

    public var errorDescription: String? {
        switch self {
        case .unsupportedSchema(let version):
            return "Unsupported config schema version \(version)."
        case .invalidWarningLead(let value):
            return "macOS warning lead minutes must be between 0 and 120 (got \(value))."
        case .invalidPreStop(let value):
            return "Pre-stop minutes must be between 0 and 180 (got \(value))."
        case .invalidTimeout:
            return "Timeouts and delays are out of range."
        case .missingVPNName:
            return "VPN is enabled but no service name is set."
        case .unsafeVPNName:
            return "VPN service name contains invalid characters."
        }
    }
}
