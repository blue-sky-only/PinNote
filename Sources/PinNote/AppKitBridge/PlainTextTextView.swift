import AppKit

/// 便签富文本与持久化数据之间的转换，粘贴附件仍由 PasteGuard 拦截。
enum NoteTextSerializer {
    static func rtfData(from attributed: NSAttributedString) -> Data? {
        attributed.rtf(
            from: NSRange(location: 0, length: attributed.length),
            documentAttributes: [:]
        )
    }

    static func attributed(from rtf: Data?, fallbackText: String, fontSize: Double) -> NSAttributedString {
        if let rtf, let decoded = NSAttributedString(rtf: rtf, documentAttributes: nil) {
            return decoded
        }
        return NSAttributedString(
            string: fallbackText,
            attributes: [
                .font: NSFont.systemFont(ofSize: CGFloat(fontSize)),
                .foregroundColor: NSColor.black,
            ]
        )
    }
}

/// 右键菜单可设置的文字颜色。
enum TextColor: String, CaseIterable {
    case black
    case red
    case blue
    case green
    case orange
    case purple

    var displayName: String {
        switch self {
        case .black: return "黑色"
        case .red: return "红色"
        case .blue: return "蓝色"
        case .green: return "绿色"
        case .orange: return "橙色"
        case .purple: return "紫色"
        }
    }

    var nsColor: NSColor {
        switch self {
        case .black: return .black
        case .red: return .systemRed
        case .blue: return .systemBlue
        case .green: return .systemGreen
        case .orange: return .systemOrange
        case .purple: return .systemPurple
        }
    }
}

/// 便签文本视图：粘贴与拖拽只接受纯文本，但允许通过右键设置粗体和文字颜色。
final class NoteTextView: NSTextView {
    private var baseFontSize: Double = 14
    /// 右键菜单与调色盘交互期间冻结的作用范围，避免系统清空选区后误改全文。
    private var frozenSelectionRange: NSRange?

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    func configure(fontSize: Double) {
        baseFontSize = fontSize
        isRichText = true
        allowsUndo = true
        isEditable = true
        isSelectable = true
        drawsBackground = false
        isVerticallyResizable = false
        isHorizontallyResizable = false
        textContainer?.widthTracksTextView = true
        textContainer?.heightTracksTextView = false
        textContainer?.size = NSSize(width: 0, height: 10_000_000)
        textContainerInset = NSSize(width: 10, height: 6)
        typingAttributes = [
            .font: NSFont.systemFont(ofSize: CGFloat(fontSize)),
            .foregroundColor: NSColor.black,
        ]
        registerForDraggedTypes([NSPasteboard.PasteboardType.string])
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(colorPanelDidClose(_:)),
            name: NSColorPanel.willCloseNotification,
            object: nil
        )
    }

    /// 调色盘关闭后释放冻结范围，避免影响后续的其他格式操作。
    @objc private func colorPanelDidClose(_ notification: Notification) {
        clearFrozenSelection()
    }

    func applyAttributedString(_ attributed: NSAttributedString) {
        textStorage?.setAttributedString(attributed)
    }

    func rtfData() -> Data? {
        guard let storage = textStorage else { return nil }
        return NoteTextSerializer.rtfData(from: storage)
    }

    /// 字号变化时保留已有文字的粗体与颜色，只调整字体大小。
    func updateFontSize(_ fontSize: Double) {
        guard fontSize != baseFontSize, let storage = textStorage else { return }
        baseFontSize = fontSize
        let range = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.enumerateAttribute(.font, in: range, options: []) { value, subRange, _ in
            let oldFont = value as? NSFont ?? NSFont.systemFont(ofSize: CGFloat(fontSize))
            let newFont = NSFontManager.shared.convert(oldFont, toSize: CGFloat(fontSize))
            storage.addAttribute(.font, value: newFont, range: subRange)
        }
        storage.endEditing()
        typingAttributes[.font] = NSFont.systemFont(ofSize: CGFloat(fontSize))
        notifyChange()
    }

    // MARK: - 附件拦截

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
        let text = NSAttributedString(
            string: PasteGuard.sanitize(string),
            attributes: typingAttributes
        )
        insertText(text, replacementRange: selectedRange())
    }

    // MARK: - 右键格式菜单

    override func rightMouseDown(with event: NSEvent) {
        // 每次右键都重新冻结，避免上次未完成的菜单交互残留旧范围。
        frozenSelectionRange = currentSelectionRange
        super.rightMouseDown(with: event)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        freezeSelectionIfNeeded()
        let menu = NSMenu()

        let boldTitle = isSelectedTextBold() ? "取消加粗" : "加粗"
        let boldItem = menu.addItem(
            withTitle: boldTitle,
            action: #selector(toggleBold(_:)),
            keyEquivalent: ""
        )
        boldItem.target = self

        let colorItem = menu.addItem(withTitle: "文字颜色", action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        for textColor in TextColor.allCases {
            let item = NSMenuItem(
                title: textColor.displayName,
                action: #selector(applyTextColorAction(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = textColor
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        let pickerItem = NSMenuItem(
            title: "调色盘…",
            action: #selector(openColorPicker(_:)),
            keyEquivalent: ""
        )
        pickerItem.target = self
        submenu.addItem(pickerItem)
        colorItem.submenu = submenu

        menu.addItem(.separator())
        for (title, action) in [
            ("拷贝", #selector(copy(_:))),
            ("粘贴", #selector(paste(_:))),
            ("全选", #selector(selectAll(_:))),
        ] {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
        }
        return menu
    }

    /// 当前选区：有选中文字时用选区，否则作用于全文。
    private var currentSelectionRange: NSRange {
        let selected = selectedRange()
        if selected.length > 0 { return selected }
        return NSRange(location: 0, length: textStorage?.length ?? 0)
    }

    /// 右键菜单作用范围：交互期间优先使用冻结的范围。
    private var targetRange: NSRange {
        frozenSelectionRange ?? currentSelectionRange
    }

    /// 在右键或调色盘交互开始时冻结当前选区，避免交互期间选区被系统清空。
    private func freezeSelectionIfNeeded() {
        guard frozenSelectionRange == nil else { return }
        frozenSelectionRange = currentSelectionRange
    }

    private func clearFrozenSelection() {
        frozenSelectionRange = nil
    }

    /// 切换文字的粗体，供右键菜单与测试直接调用。
    func applyBold() {
        let range = targetRange
        guard range.length > 0, let storage = textStorage else { return }
        let regular = NSFont.systemFont(ofSize: CGFloat(baseFontSize))
        let bold = NSFontManager.shared.convert(regular, toHaveTrait: .boldFontMask)
        let current = storage.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont
        let isBold = current.map { NSFontManager.shared.traits(of: $0).contains(.boldFontMask) } ?? false
        storage.addAttribute(.font, value: isBold ? regular : bold, range: range)
        clearFrozenSelection()
        notifyChange()
    }

    /// 设置文字颜色，供右键菜单与测试直接调用。
    func applyTextColor(_ textColor: TextColor) {
        applyTextColor(textColor.nsColor)
    }

    /// 应用任意颜色（调色盘选择的自定义颜色也经由此处写入 RTF）。
    func applyTextColor(_ color: NSColor) {
        applyTextColor(color, clearFrozenRange: true)
    }

    private func applyTextColor(_ color: NSColor, clearFrozenRange: Bool) {
        let range = targetRange
        guard range.length > 0, let storage = textStorage else { return }
        storage.addAttribute(.foregroundColor, value: color, range: range)
        if clearFrozenRange { clearFrozenSelection() }
        notifyChange()
    }

    @objc(toggleBold:) func toggleBold(_ sender: Any) {
        applyBold()
    }

    @objc(applyTextColorAction:) func applyTextColorAction(_ sender: Any) {
        guard let textColor = (sender as? NSMenuItem)?.representedObject as? TextColor else { return }
        applyTextColor(textColor)
    }

    /// 打开系统调色盘，选中的颜色通过 colorFromPanel: 写回正文。
    @objc(openColorPicker:) func openColorPicker(_ sender: Any) {
        freezeSelectionIfNeeded()
        let panel = NSColorPanel.shared
        panel.setAction(NSSelectorFromString("colorFromPanel:"))
        panel.setTarget(self)
        panel.showsAlpha = false
        panel.isContinuous = false
        panel.orderFrontRegardless()
    }

    @objc(colorFromPanel:) func colorFromPanel(_ panel: NSColorPanel) {
        // 调色盘可能多次回调，作用范围必须保持为打开面板时冻结的选区。
        applyTextColor(panel.color, clearFrozenRange: false)
    }

    private func isSelectedTextBold() -> Bool {
        let range = targetRange
        guard range.length > 0,
              let font = textStorage?.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont
        else { return false }
        return NSFontManager.shared.traits(of: font).contains(.boldFontMask)
    }

    private func notifyChange() {
        delegate?.textDidChange?(Notification(name: NSText.didChangeNotification, object: self))
    }
}
