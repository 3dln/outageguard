import Foundation
import OutageGuardCore

public struct MacNetworkChecker: NetworkChecking, Sendable {
    public init() {}

    public func hasDefaultRoute() async -> Bool {
        hasDefaultRouteSync()
    }

    public func hasDefaultRouteSync() -> Bool {
        guard let result = try? ProcessRunner.run("/sbin/route", arguments: ["-n", "get", "default"]) else {
            return false
        }
        return result.succeeded && result.stdout.contains("gateway:")
    }
}
