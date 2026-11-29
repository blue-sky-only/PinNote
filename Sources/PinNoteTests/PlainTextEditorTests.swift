import XCTest
import AppKit
@testable import PinNote

/// 正文滚动相关的回归测试：便签窗口可以缩得很小，文字超出后必须还能滚动查看。
final class PlainTextEditorTests: XCTestCase {
    /// 正文必须放在滚动视图里，否则超出窗口的文字既看不到也编辑不到。
    func testTextViewIsMountedInVerticalScrollView() {
        let view = makeTextView("测试文本")

        let scrollView = view.makeScrollView()

        XCTAssertTrue(scrollView.hasVerticalScroller)
        XCTAssertTrue(scrollView.documentView === view)
        XCTAssertTrue(view.isVerticallyResizable)
        XCTAssertFalse(view.isHorizontallyResizable)
    }

    /// 长文本必须把正文撑高，滚动视图才有可滚动的内容。
    func testLongTextGrowsTextViewBeyondVisibleHeight() throws {
        let view = makeTextView(String(repeating: "测试文本\n", count: 40))
        let container = try XCTUnwrap(view.textContainer)
        view.layoutManager?.ensureLayout(for: container)

        let usedHeight = try XCTUnwrap(view.layoutManager?.usedRect(for: container)).height
        XCTAssertGreaterThan(usedHeight, 120)
        // 正文视图高度跟随内容，滚动视图才能滚到后面的文字。
        XCTAssertGreaterThan(view.frame.height, 120)
    }

    /// 字号变化后正文高度要重新计算，否则会残留旧的排版高度。
    func testFontSizeChangeKeepsTextViewHeightConsistent() throws {
        let view = makeTextView(String(repeating: "测试文本\n", count: 20))
        let container = try XCTUnwrap(view.textContainer)
        view.layoutManager?.ensureLayout(for: container)
        let smallHeight = try XCTUnwrap(view.layoutManager?.usedRect(for: container)).height

        view.applyFontSize(28)
        view.layoutManager?.ensureLayout(for: container)
        let largeHeight = try XCTUnwrap(view.layoutManager?.usedRect(for: container)).height

        XCTAssertGreaterThan(largeHeight, smallHeight)
    }

    /// 一次输入只能回调一次，且文本与 RTF 必须一起提交：
    /// 分开提交会先落盘一份 text 与 RTF 不匹配的数据。
    func testTextChangeReportsTextAndRTFInOneCallback() throws {
        var received: [(text: String, rtf: Data?)] = []
        let editor = PlainTextEditor(
            text: "",
            rtfData: nil,
            fontSize: 14,
            onChange: { text, rtf in received.append((text, rtf)) },
            onFontSizeTargetReady: { _ in }
        )
        let coordinator = editor.makeCoordinator()
        let view = makeTextView("测试文本")

        coordinator.textDidChange(
            Notification(name: NSText.didChangeNotification, object: view)
        )

        XCTAssertEqual(received.count, 1)
        XCTAssertEqual(received.first?.text, "测试文本")
        XCTAssertNotNil(received.first?.rtf)
    }

    private func makeTextView(_ string: String) -> NoteTextView {
        let view = NoteTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 120))
        view.configure(fontSize: 14)
        view.applyAttributedString(
            NSAttributedString(
                string: string,
                attributes: [
                    .font: NSFont.systemFont(ofSize: 14),
                    .foregroundColor: NSColor.black,
                ]
            )
        )
        return view
    }
}
