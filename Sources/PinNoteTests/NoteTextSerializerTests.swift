import XCTest
import AppKit
@testable import PinNote

final class NoteTextSerializerTests: XCTestCase {
    func testRTFRoundTripPreservesBoldAndColor() throws {
        let attributed = NSMutableAttributedString(string: "测试文本")
        let bold = try XCTUnwrap(
            NSFontManager.shared.convert(
                NSFont.systemFont(ofSize: 14),
                toHaveTrait: .boldFontMask
            )
        )
        attributed.addAttribute(.font, value: bold, range: NSRange(location: 0, length: 2))
        attributed.addAttribute(
            .foregroundColor,
            value: NSColor.red,
            range: NSRange(location: 2, length: 2)
        )

        let data = try XCTUnwrap(NoteTextSerializer.rtfData(from: attributed))
        let decoded = NoteTextSerializer.attributed(from: data, fallbackText: "", fontSize: 14)

        XCTAssertEqual(decoded.string, "测试文本")
        let font = decoded.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        let traits = font.map { NSFontManager.shared.traits(of: $0) } ?? []
        XCTAssertTrue(traits.contains(.boldFontMask))
        let color = decoded.attribute(.foregroundColor, at: 2, effectiveRange: nil) as? NSColor
        XCTAssertEqual(color?.usingColorSpace(.deviceRGB), NSColor.red.usingColorSpace(.deviceRGB))
    }

    func testFallbackUsesPlainTextAndFontSize() {
        let attributed = NoteTextSerializer.attributed(
            from: nil,
            fallbackText: "纯文本",
            fontSize: 20
        )

        XCTAssertEqual(attributed.string, "纯文本")
        let font = attributed.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        XCTAssertEqual(font?.pointSize, 20)
    }
}
