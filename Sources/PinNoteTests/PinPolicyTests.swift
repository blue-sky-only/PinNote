import XCTest
@testable import PinNote

final class PinPolicyTests: XCTestCase {
    func testToggle() {
        XCTAssertTrue(PinPolicy.toggle(false))
        XCTAssertFalse(PinPolicy.toggle(true))
    }

    func testToggleTwiceReturnsOriginalValue() {
        XCTAssertFalse(PinPolicy.toggle(PinPolicy.toggle(false)))
        XCTAssertTrue(PinPolicy.toggle(PinPolicy.toggle(true)))
    }

    func testLayerMapping() {
        XCTAssertEqual(PinPolicy.layer(isPinned: false), .normal)
        XCTAssertEqual(PinPolicy.layer(isPinned: true), .floating)
    }
}
