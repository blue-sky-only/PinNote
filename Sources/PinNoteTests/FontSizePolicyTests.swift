import XCTest
@testable import PinNote

final class FontSizePolicyTests: XCTestCase {
    func testClampLowerBound() {
        XCTAssertEqual(FontSizePolicy.clamp(6), 12)
    }

    func testClampUpperBound() {
        XCTAssertEqual(FontSizePolicy.clamp(99), 48)
    }

    func testClampKeepsValidValue() {
        XCTAssertEqual(FontSizePolicy.clamp(20), 20)
    }

    func testAdjustIncrease() {
        XCTAssertEqual(FontSizePolicy.adjust(14, by: 1), 16)
    }

    func testAdjustDecrease() {
        XCTAssertEqual(FontSizePolicy.adjust(20, by: -2), 16)
    }

    func testAdjustRespectsUpperBound() {
        XCTAssertEqual(FontSizePolicy.adjust(47, by: 5), 48)
    }

    func testAdjustRespectsLowerBound() {
        XCTAssertEqual(FontSizePolicy.adjust(13, by: -5), 12)
    }
}
