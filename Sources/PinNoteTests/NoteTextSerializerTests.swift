import XCTest
import AppKit
@testable import PinNote

final class NoteTextSerializerTests: XCTestCase {
    // MARK: - 富文本序列化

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
        let view = makeTextView("测试文本")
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
        let view = makeTextView("自定义颜色")
        view.selectedRange = NSRange(location: 0, length: (view.string as NSString).length)
        view.applyTextColor(NSColor.brown)

        let rtf = try XCTUnwrap(view.rtfData())
        let decoded = NoteTextSerializer.attributed(from: rtf, fallbackText: "", fontSize: 14)
        let color = decoded.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        XCTAssertEqual(color?.usingColorSpace(.deviceRGB), NSColor.brown.usingColorSpace(.deviceRGB))
    }

    // MARK: - 右键作用范围

    /// 右键菜单弹出后选区若被系统清除，改色只能作用于打开菜单时选中的文字。
    func testTextColorUsesSelectionCapturedWhenContextMenuOpens() throws {
        let view = makeTextView("一二三四")
        view.selectedRange = NSRange(location: 1, length: 2)

        let menu = try XCTUnwrap(view.menu(for: try rightClickEvent(atCharacter: 1, in: view)))

        // 模拟菜单交互期间 AppKit 把光标移到点击处，原选区被清空
        view.selectedRange = NSRange(location: 0, length: 0)

        view.applyTextColorAction(try colorMenuItem(in: menu, color: .red))

        assertColor(.black, at: 0, in: view)
        assertColor(.systemRed, at: 1, in: view)
        assertColor(.systemRed, at: 2, in: view)
        assertColor(.black, at: 3, in: view)
    }

    /// 无选区右键时只改所点词，不能把整篇便签一起改色。
    func testContextMenuWithoutSelectionTargetsClickedWord() throws {
        let view = makeTextView("一二三四")

        let menu = try XCTUnwrap(view.menu(for: try rightClickEvent(atCharacter: 2, in: view)))
        view.applyTextColorAction(try colorMenuItem(in: menu, color: .red))

        assertColor(.black, at: 0, in: view)
        assertColor(.systemRed, at: 1, in: view)
        assertColor(.systemRed, at: 2, in: view)
        assertColor(.black, at: 3, in: view)
    }

    /// 右键点在原选区之外时，应改所点词而不是回头改旧选区。
    func testContextMenuOutsideSelectionTargetsClickedWord() throws {
        let view = makeTextView("一二三四")
        view.selectedRange = NSRange(location: 0, length: 1)

        let menu = try XCTUnwrap(view.menu(for: try rightClickEvent(atCharacter: 3, in: view)))
        view.applyTextColorAction(try colorMenuItem(in: menu, color: .blue))

        assertColor(.black, at: 0, in: view)
        assertColor(.black, at: 1, in: view)
        assertColor(.black, at: 2, in: view)
        assertColor(.systemBlue, at: 3, in: view)
    }

    /// 右键点击正文外空白区域时不修改任何已有文字。
    func testContextMenuOnBlankAreaDoesNotChangeExistingText() throws {
        let view = makeTextView("一二三四")
        let event = try makeMouseEvent(.rightMouseDown, at: NSPoint(x: 250, y: 150), in: view)

        let menu = try XCTUnwrap(view.menu(for: event))
        view.applyTextColorAction(try colorMenuItem(in: menu, color: .red))

        for index in 0..<4 {
            assertColor(.black, at: index, in: view)
        }
    }

    // MARK: - 调色盘会话

    /// 调色盘连续多次改色时，后续回调不能回退到全文。
    func testColorPanelRepeatedChangesStayWithinSessionRange() throws {
        let view = makeTextView("一二三四")
        view.beginColorPanelSession(with: NSRange(location: 1, length: 2))
        defer { view.endColorPanelSession() }

        let panel = NSColorPanel.shared
        panel.color = .red
        view.colorFromPanel(panel)
        // 调色盘交互可能让正文失去焦点，模拟选区被清空
        view.selectedRange = NSRange(location: 0, length: 0)
        panel.color = .blue
        view.colorFromPanel(panel)

        assertColor(.black, at: 0, in: view)
        assertColor(.blue, at: 1, in: view)
        assertColor(.blue, at: 2, in: view)
        assertColor(.black, at: 3, in: view)
    }

    /// 关闭调色盘后，之前改过的文字不能被后续右键改色覆盖。
    func testPanelColorSurvivesColorChangeOnDifferentWordAfterClose() throws {
        let view = makeTextView("一二三四")
        view.beginColorPanelSession(with: NSRange(location: 1, length: 2))

        let panel = NSColorPanel.shared
        panel.color = .red
        view.colorFromPanel(panel)
        NotificationCenter.default.post(name: NSWindow.willCloseNotification, object: panel)

        // 关闭调色盘后不选文字，直接右键另一处“四”改色
        view.selectedRange = NSRange(location: 0, length: 0)
        let menu = try XCTUnwrap(view.menu(for: try rightClickEvent(atCharacter: 3, in: view)))
        view.applyTextColorAction(try colorMenuItem(in: menu, color: .blue))

        assertColor(.black, at: 0, in: view)
        assertColor(.red, at: 1, in: view)
        assertColor(.red, at: 2, in: view)
        assertColor(.systemBlue, at: 3, in: view)
    }

    /// 调色盘打开期间正文完全锁定，关闭后恢复交互和目标选区。
    func testColorPanelLocksTextInteractionUntilClose() throws {
        let view = makeTextView("一二三四")
        view.beginColorPanelSession(with: NSRange(location: 1, length: 2))

        XCTAssertFalse(view.isEditable)
        XCTAssertFalse(view.isSelectable)
        XCTAssertEqual(view.toolTip, "请先关闭调色盘，再操作正文")
        XCTAssertNil(view.menu(for: try rightClickEvent(atCharacter: 3, in: view)))

        view.insertText("新增", replacementRange: NSRange(location: 0, length: 0))
        XCTAssertEqual(view.string, "一二三四")

        NotificationCenter.default.post(
            name: NSWindow.willCloseNotification,
            object: NSColorPanel.shared
        )

        XCTAssertTrue(view.isEditable)
        XCTAssertTrue(view.isSelectable)
        XCTAssertNil(view.toolTip)
        XCTAssertEqual(view.selectedRange(), NSRange(location: 1, length: 2))
    }

    /// 外部替换正文时必须结束调色盘会话，后续回调不能再向新正文写色。
    func testApplyingExternalTextEndsColorPanelSession() {
        let view = makeTextView("一二三四")
        view.beginColorPanelSession(with: NSRange(location: 1, length: 2))

        view.applyAttributedString(
            NSAttributedString(
                string: "新",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 14),
                    .foregroundColor: NSColor.black,
                ]
            )
        )

        XCTAssertTrue(view.isEditable)
        XCTAssertTrue(view.isSelectable)

        let panel = NSColorPanel.shared
        panel.color = .red
        view.colorFromPanel(panel)
        assertColor(.black, at: 0, in: view)
    }

    /// 文本缩短后调色盘范围越界时只做边界校验，不能崩溃或改错位置。
    func testColorPanelRangeIsValidatedAfterExternalTextShrink() {
        let view = makeTextView("一二三四")
        view.beginColorPanelSession(with: NSRange(location: 1, length: 2))
        defer { view.endColorPanelSession() }

        view.textStorage?.replaceCharacters(in: NSRange(location: 0, length: 4), with: "一")

        let panel = NSColorPanel.shared
        panel.color = .red
        view.colorFromPanel(panel)

        XCTAssertEqual(view.string, "一")
        assertColor(.black, at: 0, in: view)
    }

    /// 空白处打开调色盘没有作用范围，选中的颜色只影响后续输入的文字。
    func testColorPanelWithoutRangeUpdatesDefaultTypingColor() {
        let view = makeTextView("一二三四")
        view.beginColorPanelSession(with: nil)
        defer { view.endColorPanelSession() }

        let panel = NSColorPanel.shared
        panel.color = .brown
        view.colorFromPanel(panel)

        let typing = view.typingAttributes[.foregroundColor] as? NSColor
        XCTAssertEqual(typing?.usingColorSpace(.deviceRGB), NSColor.brown.usingColorSpace(.deviceRGB))
        // 已有文字的颜色不能被改掉。
        assertColor(.black, at: 0, in: view)
    }

    /// 空白处点「调色盘…」也要能打开面板，不能毫无反应。
    func testOpenColorPickerWithoutRangeStillStartsSession() {
        let view = makeTextView("一二三四")
        view.selectedRange = NSRange(location: 0, length: 0)

        view.openColorPicker(NSMenuItem(title: "调色盘…", action: nil, keyEquivalent: ""))
        defer {
            view.endColorPanelSession()
            NSColorPanel.shared.orderOut(nil)
        }

        XCTAssertFalse(view.isEditable)
        XCTAssertEqual(view.toolTip, "请先关闭调色盘，再操作正文")
    }

    /// 字号变化后粗体与文字颜色必须保留。
    func testFontSizeChangePreservesBoldAndColor() {
        let view = makeTextView("测试文本")
        view.selectedRange = NSRange(location: 0, length: 2)
        view.applyBold()
        view.selectedRange = NSRange(location: 2, length: 2)
        view.applyTextColor(TextColor.red)

        view.selectedRange = NSRange(location: 0, length: 4)
        view.applyFontSize(24)

        let font = view.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        let traits = font.map { NSFontManager.shared.traits(of: $0) } ?? []
        XCTAssertTrue(traits.contains(.boldFontMask))
        XCTAssertEqual(font?.pointSize, 24)
        assertColor(.systemRed, at: 2, in: view)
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

    // MARK: - 测试辅助

    private func makeTextView(_ string: String, fontSize: Double = 14) -> NoteTextView {
        let view = NoteTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        view.configure(fontSize: fontSize)
        view.applyAttributedString(
            NSAttributedString(
                string: string,
                attributes: [
                    .font: NSFont.systemFont(ofSize: CGFloat(fontSize)),
                    .foregroundColor: NSColor.black,
                ]
            )
        )
        view.layoutManager?.ensureLayout(for: view.textContainer!)
        return view
    }

    private func rightClickEvent(atCharacter index: Int, in view: NoteTextView) throws -> NSEvent {
        guard let layoutManager = view.layoutManager, let container = view.textContainer else {
            throw XCTSkip("NSTextView 缺少布局管理器")
        }
        layoutManager.ensureLayout(for: container)
        let glyphRange = layoutManager.glyphRange(
            forCharacterRange: NSRange(location: index, length: 1),
            actualCharacterRange: nil
        )
        let rect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: container)
        let point = NSPoint(
            x: rect.midX + view.textContainerInset.width,
            y: rect.midY + view.textContainerInset.height
        )
        return try makeMouseEvent(.rightMouseDown, at: point, in: view)
    }

    private func makeMouseEvent(
        _ type: NSEvent.EventType,
        at point: NSPoint,
        in view: NoteTextView
    ) throws -> NSEvent {
        // 事件位置使用窗口坐标；测试视图没有窗口时由 convert 负责坐标系转换。
        let windowPoint = view.convert(point, to: nil)
        return try XCTUnwrap(
            NSEvent.mouseEvent(
                with: type,
                location: windowPoint,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 0
            )
        )
    }

    private func colorMenuItem(in menu: NSMenu, color: TextColor) throws -> NSMenuItem {
        try XCTUnwrap(
            menu.items.flatMap { $0.submenu?.items ?? [] }
                .first { ($0.representedObject as? TextColor) == color }
        )
    }

    private func assertColor(
        _ expected: NSColor,
        at index: Int,
        in view: NoteTextView,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let actual = view.textStorage?.attribute(
            .foregroundColor,
            at: index,
            effectiveRange: nil
        ) as? NSColor
        XCTAssertEqual(
            actual?.usingColorSpace(.deviceRGB),
            expected.usingColorSpace(.deviceRGB),
            file: file,
            line: line
        )
    }
}
