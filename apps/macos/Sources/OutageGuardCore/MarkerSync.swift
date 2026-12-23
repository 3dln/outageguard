import Foundation

public enum MarkerSyncError: Error, Equatable, LocalizedError {
    case unmatchedStart
    case unmatchedEnd
    case endBeforeStart
    case multipleBlocks
    case emptyBlock

    public var errorDescription: String? {
        switch self {
        case .unmatchedStart:
            return "Found <!-- outageguard:start --> without a matching end marker."
        case .unmatchedEnd:
            return "Found <!-- outageguard:end --> without a matching start marker."
        case .endBeforeStart:
            return "The OutageGuard end marker appears before the start marker."
        case .multipleBlocks:
            return "Multiple OutageGuard marker blocks were found; refusing to edit."
        case .emptyBlock:
            return "The replacement block is empty."
        }
    }
}

public enum MarkerSyncAction: String, Sendable {
    case preview
    case upsert
    case remove
}

public struct MarkerSyncResult: Equatable, Sendable {
    public var original: String
    public var updated: String
    public var changed: Bool
    public var hadExistingBlock: Bool

    public init(original: String, updated: String, changed: Bool, hadExistingBlock: Bool) {
        self.original = original
        self.updated = updated
        self.changed = changed
        self.hadExistingBlock = hadExistingBlock
    }
}

public enum MarkerSync {
    public static let startMarker = "<!-- outageguard:start -->"
    public static let endMarker = "<!-- outageguard:end -->"

    public static func wrap(_ body: String) -> String {
        let trimmed = body.trimmingCharacters(in: .newlines)
        return "\(startMarker)\n\(trimmed)\n\(endMarker)"
    }

    public static func apply(
        content: String,
        body: String,
        action: MarkerSyncAction
    ) throws -> MarkerSyncResult {
        let location = try locateBlock(in: content)

        switch action {
        case .preview, .upsert:
            let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedBody.isEmpty else { throw MarkerSyncError.emptyBlock }
            let block = wrap(trimmedBody)
            let updated: String
            if let location {
                updated = replace(content: content, location: location, with: block)
            } else {
                updated = append(block: block, to: content)
            }
            return MarkerSyncResult(
                original: content,
                updated: updated,
                changed: updated != content,
                hadExistingBlock: location != nil
            )

        case .remove:
            guard let location else {
                return MarkerSyncResult(
                    original: content,
                    updated: content,
                    changed: false,
                    hadExistingBlock: false
                )
            }
            let updated = replace(content: content, location: location, with: "")
                .replacingOccurrences(of: "\n\n\n", with: "\n\n")
            return MarkerSyncResult(
                original: content,
                updated: updated,
                changed: updated != content,
                hadExistingBlock: true
            )
        }
    }

    public static func applyToFile(
        url: URL,
        body: String,
        action: MarkerSyncAction,
        fileManager: FileManager = .default
    ) throws -> MarkerSyncResult {
        let original: String
        if fileManager.fileExists(atPath: url.path) {
            original = try String(contentsOf: url, encoding: .utf8)
        } else {
            original = ""
        }
        let result = try apply(content: original, body: body, action: action)
        if action != .preview && result.changed {
            let directory = url.deletingLastPathComponent()
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try result.updated.write(to: url, atomically: true, encoding: .utf8)
        }
        return result
    }

    private struct BlockLocation {
        var start: String.Index
        var end: String.Index
    }

    private static func locateBlock(in content: String) throws -> BlockLocation? {
        let starts = ranges(of: startMarker, in: content)
        let ends = ranges(of: endMarker, in: content)

        if starts.isEmpty && ends.isEmpty {
            return nil
        }
        if starts.count > 1 || ends.count > 1 {
            throw MarkerSyncError.multipleBlocks
        }
        if starts.count == 1 && ends.isEmpty {
            throw MarkerSyncError.unmatchedStart
        }
        if starts.isEmpty && ends.count == 1 {
            throw MarkerSyncError.unmatchedEnd
        }
        let start = starts[0]
        let end = ends[0]
        if end.lowerBound < start.lowerBound {
            throw MarkerSyncError.endBeforeStart
        }
        return BlockLocation(start: start.lowerBound, end: end.upperBound)
    }

    private static func ranges(of marker: String, in content: String) -> [Range<String.Index>] {
        var result: [Range<String.Index>] = []
        var search = content.startIndex..<content.endIndex
        while let found = content.range(of: marker, range: search) {
            result.append(found)
            search = found.upperBound..<content.endIndex
        }
        return result
    }

    private static func replace(content: String, location: BlockLocation, with replacement: String) -> String {
        var updated = content
        updated.replaceSubrange(location.start..<location.end, with: replacement)
        return updated
    }

    private static func append(block: String, to content: String) -> String {
        if content.isEmpty {
            return block + "\n"
        }
        if content.hasSuffix("\n\n") {
            return content + block + "\n"
        }
        if content.hasSuffix("\n") {
            return content + "\n" + block + "\n"
        }
        return content + "\n\n" + block + "\n"
    }
}
