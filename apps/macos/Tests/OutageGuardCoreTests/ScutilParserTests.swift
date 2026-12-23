import XCTest
@testable import OutageGuardCore

final class ScutilParserTests: XCTestCase {
    func testParsesListWithMultipleServices() {
        let output = """
        Available network connection services in the current set (*=enabled):
        * (Disconnected)   11111111-2222-3333-4444-555555555555 PPP --> VPN "MyVPN"                    [PPP:L2TP]
        * (Connected)      AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE VPN (com.example.vpn) "Office VPN"     [VPN:com.example.vpn]
          (Invalid)        99999999-8888-7777-6666-555555555555 IPSec "Legacy"                        [IPSec]
        """
        let services = ScutilParser.parseList(output)
        XCTAssertEqual(services.count, 3)
        XCTAssertEqual(services[0].name, "MyVPN")
        XCTAssertEqual(services[0].state, .disconnected)
        XCTAssertEqual(services[0].uuid, "11111111-2222-3333-4444-555555555555")
        XCTAssertTrue(services[0].enabled)
        XCTAssertEqual(services[1].name, "Office VPN")
        XCTAssertEqual(services[1].state, .connected)
        XCTAssertEqual(services[1].type, "VPN:com.example.vpn")
        XCTAssertEqual(services[2].name, "Legacy")
        XCTAssertFalse(services[2].enabled)
        XCTAssertEqual(services[2].state, .invalid)
    }

    func testEmptyList() {
        let output = "Available network connection services in the current set (*=enabled):\n"
        XCTAssertTrue(ScutilParser.parseList(output).isEmpty)
    }

    func testParsesConnectedStatus() {
        let output = """
        Connected
        Extended Status <dictionary> {
          Status : 2
        }
        """
        XCTAssertEqual(ScutilParser.parseStatus(output), .connected)
    }

    func testParsesDisconnectedAndConnecting() {
        XCTAssertEqual(ScutilParser.parseStatus("Disconnected\n"), .disconnected)
        XCTAssertEqual(ScutilParser.parseStatus("Connecting\n"), .connecting)
        XCTAssertEqual(ScutilParser.parseStatus("Disconnecting\n"), .disconnecting)
        XCTAssertEqual(ScutilParser.parseStatus(""), .unknown)
    }
}
