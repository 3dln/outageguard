import Foundation

/// Days of week using the `pmset` letter set: `M T W R F S U`.
public struct WeekdayMask: Equatable, Hashable, Codable, Sendable {
    public static let canonicalOrder: [Character] = ["M", "T", "W", "R", "F", "S", "U"]
    public static let everyday = WeekdayMask(unchecked: "MTWRFSU")

    /// Canonical unique letters in `MTWRFSU` order.
    public private(set) var raw: String

    public init?(parsing raw: String) {
        let upper = raw.uppercased().filter { !$0.isWhitespace && $0 != "," }
        guard !upper.isEmpty else { return nil }
        var seen = Set<Character>()
        for character in upper {
            guard Self.canonicalOrder.contains(character) else { return nil }
            seen.insert(character)
        }
        self.raw = String(Self.canonicalOrder.filter { seen.contains($0) })
    }

    private init(unchecked raw: String) {
        self.raw = raw
    }

    public var pmsetString: String { raw }

    public var isEveryday: Bool { raw == Self.everyday.raw }

    /// Rotates every selected day one day backward (Monday → Sunday, Sunday → Saturday).
    public func rotatedBackwardOneDay() -> WeekdayMask {
        let previous: [Character: Character] = [
            "M": "U", "T": "M", "W": "T", "R": "W", "F": "R", "S": "F", "U": "S"
        ]
        let rotated = raw.compactMap { previous[$0] }
        return WeekdayMask(parsing: String(rotated))!
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let value = WeekdayMask(parsing: raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid weekday mask: \(raw)"
            )
        }
        self = value
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(raw)
    }
}
