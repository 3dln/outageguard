import XCTest
@testable import OutageGuardCore

final class MarkerSyncTests: XCTestCase {
    func testFreshEmptyFileInsertsBlock() throws {
        let result = try MarkerSync.apply(content: "", body: "Pause at 08:45", action: .upsert)
        XCTAssertTrue(result.updated.contains(MarkerSync.startMarker))
        XCTAssertTrue(result.updated.contains("Pause at 08:45"))
        XCTAssertTrue(result.updated.contains(MarkerSync.endMarker))
        XCTAssertFalse(result.hadExistingBlock)
        XCTAssertTrue(result.changed)
    }

    func testExistingFileWithoutMarkersAppendsBlock() throws {
        let original = "# Alice notes\n\nKeep this paragraph.\n"
        let result = try MarkerSync.apply(content: original, body: "Outage block", action: .upsert)
        XCTAssertTrue(result.updated.hasPrefix("# Alice notes"))
        XCTAssertTrue(result.updated.contains("Keep this paragraph."))
        XCTAssertTrue(result.updated.contains("Outage block"))
        XCTAssertFalse(result.hadExistingBlock)
    }

    func testUpdatingExistingBlockLeavesSurroundingContent() throws {
        let original = """
        # Notes

        Keep me.

        <!-- outageguard:start -->
        old prompt
        <!-- outageguard:end -->

        Also keep me.
        """
        let result = try MarkerSync.apply(content: original, body: "new prompt", action: .upsert)
        XCTAssertTrue(result.hadExistingBlock)
        XCTAssertTrue(result.updated.contains("Keep me."))
        XCTAssertTrue(result.updated.contains("Also keep me."))
        XCTAssertTrue(result.updated.contains("new prompt"))
        XCTAssertFalse(result.updated.contains("old prompt"))
    }

    func testRemovingBlockLeavesSurroundingContent() throws {
        let original = """
        before
        <!-- outageguard:start -->
        managed
        <!-- outageguard:end -->
        after
        """
        let result = try MarkerSync.apply(content: original, body: "", action: .remove)
        XCTAssertTrue(result.hadExistingBlock)
        XCTAssertTrue(result.updated.contains("before"))
        XCTAssertTrue(result.updated.contains("after"))
        XCTAssertFalse(result.updated.contains("managed"))
        XCTAssertFalse(result.updated.contains(MarkerSync.startMarker))
    }

    func testUnmatchedStartIsRefused() {
        XCTAssertThrowsError(
            try MarkerSync.apply(
                content: "<!-- outageguard:start -->\nno end\n",
                body: "x",
                action: .upsert
            )
        ) { error in
            XCTAssertEqual(error as? MarkerSyncError, .unmatchedStart)
        }
    }

    func testUnmatchedEndIsRefused() {
        XCTAssertThrowsError(
            try MarkerSync.apply(
                content: "no start\n<!-- outageguard:end -->\n",
                body: "x",
                action: .upsert
            )
        ) { error in
            XCTAssertEqual(error as? MarkerSyncError, .unmatchedEnd)
        }
    }

    func testEndBeforeStartIsRefused() {
        XCTAssertThrowsError(
            try MarkerSync.apply(
                content: "<!-- outageguard:end -->\n<!-- outageguard:start -->\n",
                body: "x",
                action: .upsert
            )
        ) { error in
            XCTAssertEqual(error as? MarkerSyncError, .endBeforeStart)
        }
    }

    func testMultipleBlocksAreRefused() {
        let content = """
        <!-- outageguard:start -->
        one
        <!-- outageguard:end -->
        <!-- outageguard:start -->
        two
        <!-- outageguard:end -->
        """
        XCTAssertThrowsError(
            try MarkerSync.apply(content: content, body: "x", action: .upsert)
        ) { error in
            XCTAssertEqual(error as? MarkerSyncError, .multipleBlocks)
        }
    }

    func testPreviewDoesNotWriteFile() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("og-marker-\(UUID().uuidString).md")
        try "hello\n".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        let result = try MarkerSync.applyToFile(url: url, body: "block", action: .preview)
        XCTAssertTrue(result.changed)
        let onDisk = try String(contentsOf: url, encoding: .utf8)
        XCTAssertEqual(onDisk, "hello\n")
    }
}
