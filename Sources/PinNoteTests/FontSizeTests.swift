import XCTest
import AppKit
@testable import PinNote

/// 字号调节的行为约定：
/// 选中文字时只调整选区，没有选区时调整全文；两种情况都要保留粗体与颜色。
final class FontSizeTests: XCTestCase {
    // MARK: - 正文视图

    /// 选中文字时只放大选区，其余文字保持原字号。
    func testApplyFontSizeOnlyChangesSelectedRange() throws {
        let view = makeTextView("第一行第二行第三行")
        view.selectedRange = NSRange(location: 3, length: 3)

        view.applyFontSize(20)

        XCTAssertEqual(pointSize(of: view, at: 0), 14)
        XCTAssertEqual(pointSize(of: view, at: 4), 20)
        XCTAssertEqual(pointSize(of: view, at: 6), 14)
    }

    /// 没有选区时放大全文。
    func testApplyFontSizeChangesWholeTextWithoutSelection() throws {
        let view = makeTextView("第一行第二行第三行")
        view.selectedRange = NSRange(location: 0, length: 0)

        view.applyFontSize(20)

        XCTAssertEqual(pointSize(of: view, at: 0), 20)
        XCTAssertEqual(pointSize(of: view, at: 8), 20)
    }

    /// 调整字号要保留已有的粗体与文字颜色。
    func testApplyFontSizePreservesBoldAndColor() throws {
        let view = makeTextView("第一行第二行")
        view.selectedRange = NSRange(location: 0, length: 3)
        view.applyBold()
        view.selectedRange = NSRange(location: 3, length: 3)
        view.applyTextColor(TextColor.red)

        view.selectedRange = NSRange(location: 0, length: 6)
        view.applyFontSize(24)

        let font = view.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        let traits = font.map { NSFontManager.shared.traits(of: $0) } ?? []
        XCTAssertTrue(traits.contains(.boldFontMask))
        XCTAssertEqual(font?.pointSize, 24)
        let color = view.textStorage?.attribute(.foregroundColor, at: 4, effectiveRange: nil) as? NSColor
        XCTAssertEqual(color?.usingColorSpace(.deviceRGB), NSColor.systemRed.usingColorSpace(.deviceRGB))
    }

    /// 调整字号后新输入的文字要使用新的字号。
    func testApplyFontSizeUpdatesTypingAttributes() throws {
        let view = makeTextView("第一行")
        view.selectedRange = NSRange(location: 0, length: 0)

        view.applyFontSize(20)

        let font = view.typingAttributes[.font] as? NSFont
        XCTAssertEqual(font?.pointSize, 20)
    }

    /// 选区内字号一致时，放大的基准是该字号：选一段大字不会反而变小。
    func testCurrentFontSizeFollowsSelection() {
        let view = makeMixedSizeTextView()
        // 选区内字号一致 → 取该字号
        view.selectedRange = NSRange(location: 0, length: 3)
        XCTAssertEqual(view.currentFontSize, 20)
        // 选区内字号不一致 → 退回便签的基准字号
        view.selectedRange = NSRange(location: 0, length: 6)
        XCTAssertEqual(view.currentFontSize, 14)
    }

    /// 构造一段前半 20pt、后半 14pt 的正文，基准字号为 14。
    private func makeMixedSizeTextView() -> NoteTextView {
        let view = NoteTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 120))
        view.configure(fontSize: 14)
        let attributed = NSMutableAttributedString(
            string: "第一行第二行",
            attributes: [
                .font: NSFont.systemFont(ofSize: 14),
                .foregroundColor: NSColor.black,
            ]
        )
        attributed.addAttribute(
            .font,
            value: NSFont.systemFont(ofSize: 20),
            range: NSRange(location: 0, length: 3)
        )
        view.applyAttributedString(attributed)
        return view
    }

    // MARK: - 视图模型

    /// 视图模型把新的字号交给正文视图，由它决定作用范围。
    func testViewModelForwardsFontSizeToTextView() throws {
        let store = NoteStore(directoryURL: temporaryDirectory())
        let viewModel = NoteViewModel(store: store)
        let target = FontSizeTargetSpy()
        viewModel.fontSizeTarget = target

        viewModel.adjustFontSize(by: 1)

        XCTAssertEqual(viewModel.note.fontSize, 16)
        XCTAssertEqual(target.appliedSizes, [16])
    }

    /// 放大/缩小以正文视图给出的当前字号为基准：选中大字时放大不会变小。
    func testViewModelUsesTargetCurrentFontSizeAsReference() {
        let store = NoteStore(directoryURL: temporaryDirectory())
        let viewModel = NoteViewModel(store: store)
        let target = FontSizeTargetSpy()
        target.currentFontSize = 24
        viewModel.fontSizeTarget = target

        viewModel.adjustFontSize(by: 1)

        XCTAssertEqual(viewModel.note.fontSize, 26)
        XCTAssertEqual(target.appliedSizes, [26])
    }

    /// 没有正文视图时只更新记录里的字号，不崩溃。
    func testViewModelAdjustsFontSizeWithoutTarget() {
        let store = NoteStore(directoryURL: temporaryDirectory())
        let viewModel = NoteViewModel(store: store)

        viewModel.adjustFontSize(by: -1)

        XCTAssertEqual(viewModel.note.fontSize, 12)
    }

    /// 字号到边界时不再变化，也不会把新字号下发出去。
    func testViewModelKeepsFontSizeAtLimit() {
        let store = NoteStore(directoryURL: temporaryDirectory())
        let viewModel = NoteViewModel(store: store)
        let target = FontSizeTargetSpy()
        viewModel.fontSizeTarget = target
        viewModel.adjustFontSize(by: 100)

        XCTAssertEqual(viewModel.note.fontSize, 48)
        XCTAssertEqual(target.appliedSizes, [48])
    }

    // MARK: - 辅助

    /// 记录收到的字号，验证视图模型的下发行为。
    private final class FontSizeTargetSpy: FontSizeApplying {
        var currentFontSize: Double = 14
        private(set) var appliedSizes: [Double] = []

        func applyFontSize(_ size: Double) {
            appliedSizes.append(size)
        }
    }

    private func pointSize(of view: NoteTextView, at index: Int) -> CGFloat? {
        (view.textStorage?.attribute(.font, at: index, effectiveRange: nil) as? NSFont)?.pointSize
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

    private func temporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("PinNoteFontSizeTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
