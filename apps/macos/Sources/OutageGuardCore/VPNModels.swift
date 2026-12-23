import Foundation

public enum VPNConnectionState: String, Equatable, Sendable, Codable {
    case invalid
    case disconnected
    case connecting
    case connected
    case disconnecting
    case unknown

    public init(parsing raw: String) {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "invalid": self = .invalid
        case "disconnected": self = .disconnected
        case "connecting": self = .connecting
        case "connected": self = .connected
        case "disconnecting": self = .disconnecting
        default: self = .unknown
        }
    }

    public var isConnected: Bool { self == .connected }
}

public struct VPNService: Equatable, Sendable, Identifiable {
    public var id: String { uuid.isEmpty ? name : uuid }
    public var name: String
    public var uuid: String
    public var type: String
    public var state: VPNConnectionState
    public var enabled: Bool

    public init(
        name: String,
        uuid: String,
        type: String,
        state: VPNConnectionState,
        enabled: Bool
    ) {
        self.name = name
        self.uuid = uuid
        self.type = type
        self.state = state
        self.enabled = enabled
    }
}
