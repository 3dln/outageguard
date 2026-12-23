import Foundation
import OutageGuardCore

public enum MacVPNError: Error, LocalizedError {
    case unsafeName
    case commandFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unsafeName:
            return "VPN service name is empty or unsafe."
        case .commandFailed(let message):
            return message
        }
    }
}

public struct MacVPNClient: VPNControlling, Sendable {
    public init() {}

    public func listServices() throws -> [VPNService] {
        let result = try ProcessRunner.run("/usr/sbin/scutil", arguments: ["--nc", "list"])
        return ScutilParser.parseList(result.stdout)
    }

    public func status(serviceName: String) async -> VPNConnectionState {
        (try? statusSync(serviceName: serviceName)) ?? .unknown
    }

    public func statusSync(serviceName: String) throws -> VPNConnectionState {
        guard ShellSafety.isSafeVPNServiceName(serviceName) else {
            throw MacVPNError.unsafeName
        }
        let result = try ProcessRunner.run("/usr/sbin/scutil", arguments: ["--nc", "status", serviceName])
        return ScutilParser.parseStatus(result.stdout)
    }

    public func start(serviceName: String) async throws {
        try startSync(serviceName: serviceName)
    }

    public func startSync(serviceName: String) throws {
        guard ShellSafety.isSafeVPNServiceName(serviceName) else {
            throw MacVPNError.unsafeName
        }
        let result = try ProcessRunner.run("/usr/sbin/scutil", arguments: ["--nc", "start", serviceName])
        if !result.succeeded && !result.stderr.isEmpty {
            throw MacVPNError.commandFailed(result.stderr.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    public func stopSync(serviceName: String) throws {
        guard ShellSafety.isSafeVPNServiceName(serviceName) else {
            throw MacVPNError.unsafeName
        }
        _ = try ProcessRunner.run("/usr/sbin/scutil", arguments: ["--nc", "stop", serviceName])
    }
}
