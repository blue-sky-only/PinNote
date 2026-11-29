import XCTest
import AppKit
@testable import PinNote

/// 快捷键回归：便签正文必须响应系统标准的复制与粘贴键，不能只在右键菜单里提供入口。
final class PasteShortcutTests: XCTestCase {
    private var window: NSWindow!
    private var textView: NoteTextView!

    override func setUp() {
        super.setUp()
        NSPasteboard.general.clearContents()

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        let textView = NoteTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 160))
        textView.configure(fontSize: 14)
        window.contentView = textView
        self.window = window
        self.textView = textView
    }

    override func tearDown() {
        window.orderOut(nil)
        window = nil
        textView = nil
        NSPasteboard.general.clearContents()
        super.tearDown()
    }

    /// Cmd+V 必须把剪贴板里的纯文本插入正文。
    func testCommandVPastesPlainTextIntoNote() {
        NSPasteboard.general.setString("剪贴板内容", forType: .string)

        textView.keyDown(with: commandKeyEvent(character: "v"))

        XCTAssertEqual(textView.string, "剪贴板内容")
    }

    /// Cmd+C 必须把选中的文字复制到剪贴板。
    func testCommandCCopiesSelectedTextToPasteboard() {
        textView.insertText(
            NSAttributedString(string: "选中这段文字", attributes: [.font: NSFont.systemFont(ofSize: 14)]),
            replacementRange: NSRange(location: 0, length: 0)
        )
        textView.setSelectedRange(NSRange(location: 0, length: 2))

        textView.keyDown(with: commandKeyEvent(character: "c"))

        XCTAssertEqual(NSPasteboard.general.string(forType: .string), "选中")
    }

    private func commandKeyEvent(character: String) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command],
            timestamp: 0,
            windowNumber: window.windowNumber,
            context: nil,
            characters: character,
            charactersIgnoringModifiers: character,
            isARepeat: false,
            keyCode: character == "v" ? 9 : 8
        )!
    }
}
