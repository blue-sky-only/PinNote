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

    /// 复现：右键菜单弹出后选区若被系统清除，改色只能作用于打开菜单时选中的文字。
    func testTextColorUsesSelectionCapturedWhenContextMenuOpens() throws {
        let view = NoteTextView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        view.configure(fontSize: 14)
        view.applyAttributedString(
            NSAttributedString(
                string: "一二三四",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 14),
                    .foregroundColor: NSColor.black,
                ]
            )
        )
        view.selectedRange = NSRange(location: 1, length: 2)

        let event = try XCTUnwrap(
            NSEvent.mouseEvent(
                with: .rightMouseDown,
                location: NSPoint(x: 20, y: 20),
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 0
            )
        )
        let menu = try XCTUnwrap(view.menu(for: event))

        // 模拟菜单交互期间 AppKit 把光标移到点击处，原选区被清空
        view.selectedRange = NSRange(location: 0, length: 0)

        let redItem = try XCTUnwrap(
            menu.items.flatMap { $0.submenu?.items ?? [] }
                .first { ($0.representedObject as? TextColor) == .red }
        )
        view.applyTextColorAction(redItem)

        let rtf = try XCTUnwrap(view.rtfData())
        let decoded = NoteTextSerializer.attributed(from: rtf, fallbackText: "", fontSize: 14)

        let selectedColor = decoded.attribute(.foregroundColor, at: 1, effectiveRange: nil) as? NSColor
        XCTAssertEqual(
            selectedColor?.usingColorSpace(.deviceRGB),
            NSColor.systemRed.usingColorSpace(.deviceRGB)
        )
        let outsideColor = decoded.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        XCTAssertEqual(
            outsideColor?.usingColorSpace(.deviceRGB),
            NSColor.black.usingColorSpace(.deviceRGB)
        )
    }

    /// 复现：调色盘连续多次改色时，后续回调不能回退到全文（调色盘交互会清空选区）。
    func testColorPanelRepeatedChangesStayWithinOriginalSelection() throws {
        let view = NoteTextView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        view.configure(fontSize: 14)
        view.applyAttributedString(
            NSAttributedString(
                string: "一二三四",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 14),
                    .foregroundColor: NSColor.black,
                ]
            )
        )
        view.selectedRange = NSRange(location: 1, length: 2)

        let event = try XCTUnwrap(
            NSEvent.mouseEvent(
                with: .rightMouseDown,
                location: NSPoint(x: 20, y: 20),
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 0
            )
        )
        _ = try XCTUnwrap(view.menu(for: event))

        let panel = NSColorPanel.shared
        panel.color = .red
        view.colorFromPanel(panel)
        // 调色盘面板交互会让正文失去焦点、原选区被清空
        view.selectedRange = NSRange(location: 0, length: 0)
        panel.color = .blue
        view.colorFromPanel(panel)

        let rtf = try XCTUnwrap(view.rtfData())
        let decoded = NoteTextSerializer.attributed(from: rtf, fallbackText: "", fontSize: 14)

        let untouchedColor = decoded.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        XCTAssertEqual(
            untouchedColor?.usingColorSpace(.deviceRGB),
            NSColor.black.usingColorSpace(.deviceRGB)
        )
        let selectedColor = decoded.attribute(.foregroundColor, at: 1, effectiveRange: nil) as? NSColor
        XCTAssertEqual(
            selectedColor?.usingColorSpace(.deviceRGB),
            NSColor.blue.usingColorSpace(.deviceRGB)
        )
    }

    /// 复现：关闭调色盘后，冻结的旧选区必须释放，否则改其他文字会覆盖之前调色盘改过的文字。
    func testColorPanelColorSurvivesColorChangeOnDifferentSelection() throws {
        let view = NoteTextView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        view.configure(fontSize: 14)
        view.applyAttributedString(
            NSAttributedString(
                string: "一二三四",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 14),
                    .foregroundColor: NSColor.black,
                ]
            )
        )

        let event = try XCTUnwrap(
            NSEvent.mouseEvent(
                with: .rightMouseDown,
                location: NSPoint(x: 20, y: 20),
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 0
            )
        )
        // 先选中「二三」用调色盘改成红色
        view.selectedRange = NSRange(location: 1, length: 2)
        let menu = try XCTUnwrap(view.menu(for: event))
        let blueItem = try XCTUnwrap(
            menu.items.flatMap { $0.submenu?.items ?? [] }
                .first { ($0.representedObject as? TextColor) == .blue }
        )
        let panel = NSColorPanel.shared
        panel.color = .red
        view.colorFromPanel(panel)

        // 关闭调色盘
        NotificationCenter.default.post(name: NSColorPanel.willCloseNotification, object: panel)

        // 再选中「四」点击蓝色
        view.selectedRange = NSRange(location: 3, length: 1)
        _ = try XCTUnwrap(view.menu(for: event))
        view.applyTextColorAction(blueItem)

        let rtf = try XCTUnwrap(view.rtfData())
        let decoded = NoteTextSerializer.attributed(from: rtf, fallbackText: "", fontSize: 14)

        let panelColor = decoded.attribute(.foregroundColor, at: 1, effectiveRange: nil) as? NSColor
        XCTAssertEqual(
            panelColor?.usingColorSpace(.deviceRGB),
            NSColor.red.usingColorSpace(.deviceRGB)
        )
        let menuColor = decoded.attribute(.foregroundColor, at: 3, effectiveRange: nil) as? NSColor
        XCTAssertEqual(
            menuColor?.usingColorSpace(.deviceRGB),
            NSColor.systemBlue.usingColorSpace(.deviceRGB)
        )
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
