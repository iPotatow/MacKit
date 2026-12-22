import Foundation
import XCTest
@testable import PortMonitor

final class PortMonitorTests: XCTestCase {
    func testPassiveCable() throws {
        let cable = try XCTUnwrap(Hardware.decode([Data(), Data(), Data(), Data([1, 0x20, 0, 0])], type: 3))
        XCTAssertEqual(cable.bps, 5e9)
        XCTAssertEqual(cable.watts, 60)
        XCTAssertEqual(cable.metres, 1)
        XCTAssertFalse(cable.active)
    }

    func testActiveEPRCable() throws {
        let cable = try XCTUnwrap(Hardware.decode([Data(), Data(), Data(), Data([0x43, 0x26, 0, 0])], type: 4))
        XCTAssertEqual(cable.bps, 4e10)
        XCTAssertEqual(cable.watts, 240)
        XCTAssertTrue(cable.active)
        XCTAssertNil(cable.metres)
    }

    func testInvalidData() {
        XCTAssertNil(Hardware.decode([], type: 3))
        XCTAssertNil(Hardware.decode([Data(), Data(), Data(), Data([1])], type: 3))
        XCTAssertNil(Hardware.decode([Data(), Data(), Data(), Data([7, 0, 0, 0])], type: 3))
    }

    func testLinkRateUnits() {
        XCTAssertEqual(PortState.fmt(480e6), "480 Mb/s")
        XCTAssertEqual(PortState.fmt(10e9), "10 Gb/s")
    }
}
