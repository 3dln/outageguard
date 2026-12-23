import XCTest
@testable import OutageGuardCore

final class FileVaultParserTests: XCTestCase {
    func testParsesOnAndOff() {
        XCTAssertEqual(FileVaultParser.isEnabled("FileVault is On.\n"), true)
        XCTAssertEqual(FileVaultParser.isEnabled("FileVault is Off.\n"), false)
        XCTAssertNil(FileVaultParser.isEnabled("unknown"))
    }
}
