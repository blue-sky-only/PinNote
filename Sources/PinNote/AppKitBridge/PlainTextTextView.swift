import AppKit

/// 便签富文本与持久化数据之间的转换，粘贴附件仍由 PasteGuard 拦截。
enum NoteTextSerializer {
    static func rtfData(from attributed: NSAttributedString) -> Data? {
        nil
    }

    static func attributed(from rtf: Data?, fallbackText: String, fontSize: Double) -> NSAttributedString {
        NSAttributedString(string: fallbackText)
    }
}

/// 只接受纯文本的文本视图：粘贴与拖拽都经过粘贴板白名单过滤。
final class PlainTextTextView: NSTextView {

    /// 由界面层在创建视图后调用，避免在 NSTextView 初始化链中做额外配置。
    func configureForPlainText() {
        isRichText = false
        importsGraphics = false
        allowsUndo = true
        isEditable = true
        isSelectable = true
        textContainerInset = NSSize(width: 12, height: 8)
        registerForDraggedTypes(
            PasteGuard.allowedTypes.sorted().map { NSPasteboard.PasteboardType($0) }
        )
    }

    /// 告诉系统本视图只能读取纯文本，富文本与附件菜单项不会出现。
    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] {
        PasteGuard.allowedTypes.sorted().map { NSPasteboard.PasteboardType($0) }
    }

    override func paste(_ sender: Any?) {
        guard let string = NSPasteboard.general.string(forType: .string) else { return }
        insertPlainText(string)
    }

    override func readSelection(from pboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        guard PasteGuard.isAllowed(type.rawValue) else { return false }
        return super.readSelection(from: pboard, type: type)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let hasPlainText = sender.draggingPasteboard.types?.contains(where: {
            PasteGuard.isAllowed($0.rawValue)
        }) == true
        return hasPlainText ? .copy : []
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let string = sender.draggingPasteboard.string(forType: .string) else { return false }
        insertPlainText(string)
        return true
    }

    private func insertPlainText(_ string: String) {
        insertText(PasteGuard.sanitize(string), replacementRange: selectedRange())
    }
}
