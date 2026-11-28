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

    func testFormatMenuActionsProduceBoldAndColoredRTF() throws {
        let view = NoteTextView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        view.configure(fontSize: 14)
        view.applyAttributedString(NSAttributedString(string: "测试文本"))

        view.selectedRange = NSRange(location: 0, length: 2)
        view.applyBold()
        view.selectedRange = NSRange(location: 2, length: 2)
        view.applyTextColor(TextColor.red)

        let rtf = try XCTUnwrap(view.rtfData())
        let decoded = NoteTextSerializer.attributed(from: rtf, fallbackText: "", fontSize: 14)

        let boldFont = decoded.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        let traits = boldFont.map { NSFontManager.shared.traits(of: $0) } ?? []
        XCTAssertTrue(traits.contains(.boldFontMask))
        let color = decoded.attribute(.foregroundColor, at: 2, effectiveRange: nil) as? NSColor
        XCTAssertEqual(color?.usingColorSpace(.deviceRGB), NSColor.systemRed.usingColorSpace(.deviceRGB))
    }

    func testBlackTextColorOptionExists() {
        XCTAssertTrue(TextColor.allCases.map(\.displayName).contains("黑色"))
        let black = TextColor.allCases.first { $0.displayName == "黑色" }
        XCTAssertNotNil(black)
    }

    func testDefaultColorOptionIsRemoved() {
        XCTAssertFalse(TextColor.allCases.map(\.displayName).contains("默认"))
    }

    func testCustomColorFromPickerRoundTrips() throws {
        let view = NoteTextView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        view.configure(fontSize: 14)
        view.applyAttributedString(NSAttributedString(string: "自定义颜色"))
        view.applyTextColor(NSColor.brown)

        let rtf = try XCTUnwrap(view.rtfData())
        let decoded = NoteTextSerializer.attributed(from: rtf, fallbackText: "", fontSize: 14)
        let color = decoded.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        XCTAssertEqual(color?.usingColorSpace(.deviceRGB), NSColor.brown.usingColorSpace(.deviceRGB))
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
