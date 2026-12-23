import Foundation
import OutageGuardCore

public struct FileBootGuard: BootGuarding, Sendable {
    public var path: String

    public init(path: String = ConfigPaths.bootGuardPath) {
        self.path = path
    }

    public func isDone() async -> Bool {
        FileManager.default.fileExists(atPath: path)
    }

    public func markDone() async {
        markDoneSync()
    }

    public func markDoneSync() {
        FileManager.default.createFile(atPath: path, contents: Data("done\n".utf8))
    }

    public func clear() {
        try? FileManager.default.removeItem(atPath: path)
    }
}
