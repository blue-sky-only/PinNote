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
    /// 本次右键菜单的作用范围，菜单动作执行或关闭后清除。
    private var menuTargetRange: NSRange?
    /// 是否处于右键菜单会话；用于区分“作用范围为 nil”和“没有打开菜单”。
    private var isMenuSessionActive = false
    /// 本次调色盘会话的作用范围，可能为空（空白处打开调色盘时只影响后续输入）。
    private var colorPanelTargetRange: NSRange?
    /// 调色盘会话是否处于激活状态；作用范围为空时会话依然成立。
    private var isColorPanelSessionActive = false
    /// 调色盘锁定正文前的交互状态，关闭调色盘后恢复。
    private var interactionStateBeforeColorPanel: (isEditable: Bool, isSelectable: Bool)?
    private var toolTipBeforeColorPanel: String?
    /// 当前接收调色盘回调的视图，避免共享调色盘把颜色写到旧视图。
    private static weak var activeColorPanelTarget: NoteTextView?

    deinit {
        NotificationCenter.default.removeObserver(self)
        if Self.activeColorPanelTarget === self {
            Self.activeColorPanelTarget = nil
            let panel = NSColorPanel.shared
            panel.setTarget(nil)
            panel.setAction(nil)
        }
    }

    func configure(fontSize: Double) {
        baseFontSize = fontSize
        isRichText = true
        allowsUndo = true
        isEditable = true
        isSelectable = true
        drawsBackground = false
        // 正文随内容增高，滚动交给外层 NSScrollView；否则超出窗口的文字无法查看。
        isVerticallyResizable = true
        isHorizontallyResizable = false
        autoresizingMask = [.width]
        textContainer?.widthTracksTextView = true
        // 容器高度必须脱离正文视图高度，否则排版会被视图高度截断，正文撑不高。
        textContainer?.heightTracksTextView = false
        // 容器高度取一个足够大的有限值：用极大值会让排版出现精度问题，字形可能错位。
        textContainer?.containerSize = NSSize(width: 0, height: 10_000_000)
        // 顶部留白让开右上角的设置按钮，避免压住正文第一行。
        textContainerInset = NSSize(width: 10, height: 20)
        typingAttributes = [
            .font: NSFont.systemFont(ofSize: CGFloat(fontSize)),
            .foregroundColor: NSColor.black,
        ]
        registerForDraggedTypes([NSPasteboard.PasteboardType.string])
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(colorPanelDidClose(_:)),
            name: NSWindow.willCloseNotification,
            object: NSColorPanel.shared
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidResignActive),
            name: NSApplication.didResignActiveNotification,
            object: nil
        )
    }

    /// 应用失去焦点时若调色盘已被隐藏，必须解锁正文，否则回来后无法输入。
    @objc private func applicationDidResignActive() {
        guard isColorPanelSessionActive else { return }
        guard !NSColorPanel.shared.isVisible else { return }
        endColorPanelSession()
    }

    /// 正文装配成滚动视图。
    ///
    /// 便签窗口可以缩得很小，正文必须放在滚动视图里：否则超出可见区域的文字
    /// 既看不到也编辑不到。
    func makeScrollView() -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.documentView = self
        return scrollView
    }

    /// 调色盘关闭后恢复正文交互并清除会话范围。
    @objc private func colorPanelDidClose(_ notification: Notification) {
        endColorPanelSession()
    }

    func applyAttributedString(_ attributed: NSAttributedString) {
        // 外部替换正文时旧范围已失效，先关闭调色盘会话，避免继续向错误位置写色。
        if isColorPanelSessionActive {
            NSColorPanel.shared.orderOut(nil)
            endColorPanelSession()
        }
        textStorage?.setAttributedString(attributed)
    }

    func rtfData() -> Data? {
        guard let storage = textStorage else { return nil }
        return NoteTextSerializer.rtfData(from: storage)
    }

    /// 把指定范围的字号改成新的字号，保留粗体等其它属性。
    private func applyFontSize(_ size: Double, to range: NSRange) {
        guard let storage = textStorage, range.length > 0 else { return }
        // 先收集再统一改写：枚举属性时修改同一属性会导致部分片段被跳过。
        var updates: [(range: NSRange, font: NSFont)] = []
        storage.enumerateAttribute(.font, in: range, options: []) { value, subRange, _ in
            let oldFont = value as? NSFont ?? NSFont.systemFont(ofSize: CGFloat(size))
            updates.append((subRange, NSFontManager.shared.convert(oldFont, toSize: CGFloat(size))))
        }
        storage.beginEditing()
        for update in updates {
            storage.addAttribute(.font, value: update.font, range: update.range)
        }
        storage.endEditing()
        invalidateDisplay(of: range)
        notifyChange()
    }

    /// 让排版与显示失效并重绘，避免残留旧字形（残影）。
    private func invalidateDisplay(of range: NSRange) {
        layoutManager?.invalidateDisplay(forCharacterRange: range)
        // 先让排版完成，正文高度与字形位置才是最新的。
        layoutManager?.ensureLayout(for: textContainer!)
        setNeedsDisplay(bounds)
        // 高度变化发生在下一轮，届时再整块重绘一次，避免残留旧字形。
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.needsDisplay = true
            self.setNeedsDisplay(self.bounds)
        }
    }

    /// 全文范围。
    private func wholeTextRange() -> NSRange {
        NSRange(location: 0, length: textStorage?.length ?? 0)
    }

    // MARK: - 附件拦截

    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] {
        PasteGuard.allowedTypes.sorted().map { NSPasteboard.PasteboardType($0) }
    }

    override func paste(_ sender: Any?) {
        guard !isColorPanelSessionActive,
              let string = NSPasteboard.general.string(forType: .string) else { return }
        insertPlainText(string)
    }

    override func readSelection(from pboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        guard !isColorPanelSessionActive, PasteGuard.isAllowed(type.rawValue) else { return false }
        return super.readSelection(from: pboard, type: type)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !isColorPanelSessionActive else { return [] }
        let hasPlainText = sender.draggingPasteboard.types?.contains(where: {
            PasteGuard.isAllowed($0.rawValue)
        }) == true
        return hasPlainText ? .copy : []
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard !isColorPanelSessionActive,
              let string = sender.draggingPasteboard.string(forType: .string) else { return false }
        insertPlainText(string)
        return true
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        // 调色盘打开期间禁止通过输入法或程序化插入绕过锁定。
        guard !isColorPanelSessionActive else { return }
        super.insertText(insertString, replacementRange: replacementRange)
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
        // 调色盘打开期间正文完全锁定；若面板已被系统隐藏则先恢复再处理本次右键。
        guard canInteractWithText() else { return }
        menuTargetRange = formattingRange(for: event)
        super.rightMouseDown(with: event)
    }

    override func mouseDown(with event: NSEvent) {
        guard canInteractWithText() else { return }
        // 新的交互说明上一次右键会话已经结束，避免沿用失效的作用范围。
        finishMenuSession()
        super.mouseDown(with: event)
    }

    override func keyDown(with event: NSEvent) {
        guard canInteractWithText() else { return }
        finishMenuSession()
        // 应用没有编辑菜单，系统不会把 Cmd+C / Cmd+V 翻译成 copy: / paste: 动作，
        // 必须在正文里直接处理，否则右键菜单可用而快捷键无效。
        switch Self.editingShortcut(for: event) {
        case .copy:
            copy(nil)
        case .paste:
            paste(nil)
        case nil:
            super.keyDown(with: event)
        }
    }

    private enum EditingShortcut {
        case copy
        case paste
    }

    private static func editingShortcut(for event: NSEvent) -> EditingShortcut? {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
              let character = event.charactersIgnoringModifiers?.lowercased()
        else { return nil }
        switch character {
        case "c": return .copy
        case "v": return .paste
        default: return nil
        }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard !isColorPanelSessionActive else { return nil }
        isMenuSessionActive = true
        if menuTargetRange == nil {
            menuTargetRange = formattingRange(for: event)
        }
        let menu = NSMenu()
        menu.delegate = self

        let hasTarget = menuTargetRange != nil
        let boldTitle = isBold(in: menuTargetRange) ? "取消加粗" : "加粗"
        let boldItem = menu.addItem(
            withTitle: boldTitle,
            action: #selector(toggleBold(_:)),
            keyEquivalent: ""
        )
        boldItem.target = self
        boldItem.isEnabled = hasTarget

        let colorItem = menu.addItem(withTitle: "文字颜色", action: nil, keyEquivalent: "")
        colorItem.isEnabled = hasTarget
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

    /// 程序化改色或缺少点击位置时，使用当前选区或光标所在词，不再回退到全文。
    private func resolvedCurrentRange() -> NSRange? {
        let selection = selectedRange()
        if selection.length > 0 { return clampedRange(selection) }
        guard let length = textStorage?.length, length > 0 else { return nil }
        let index = min(max(selection.location, 0), length - 1)
        return wordRange(containing: index)
    }

    /// 菜单动作必须严格使用打开菜单时确定的范围；空白点击时范围为空，不能回退。
    private func actionRange() -> NSRange? {
        if isMenuSessionActive {
            return clampedRange(menuTargetRange)
        }
        return clampedRange(menuTargetRange ?? resolvedCurrentRange())
    }

    private func finishMenuSession() {
        isMenuSessionActive = false
        menuTargetRange = nil
    }

    /// 右键作用范围：点在选区内沿用选区，否则作用于所点词。
    private func formattingRange(for event: NSEvent) -> NSRange? {
        let point = convert(event.locationInWindow, from: nil)
        guard let index = clickedCharacterIndex(at: point) else { return nil }
        let selection = selectedRange()
        if selection.length > 0,
           index >= selection.location,
           index < NSMaxRange(selection) {
            return clampedRange(selection)
        }
        return wordRange(containing: index)
    }

    /// 点击位置对应的字符下标；点击正文外的空白区域时返回 nil。
    private func clickedCharacterIndex(at point: NSPoint) -> Int? {
        guard let layoutManager, let container = textContainer,
              let length = textStorage?.length, length > 0 else { return nil }
        let containerPoint = NSPoint(
            x: point.x - textContainerInset.width,
            y: point.y - textContainerInset.height
        )
        // 用光标所在行的实际使用区域判断，避免点在某行右侧空白处时误改该行末尾文字。
        let glyphIndex = layoutManager.glyphIndex(for: containerPoint, in: container)
        let lineRect = layoutManager.lineFragmentUsedRect(forGlyphAt: glyphIndex, effectiveRange: nil)
        guard lineRect.contains(containerPoint) else { return nil }
        var fraction: CGFloat = 0
        let index = layoutManager.characterIndex(
            for: containerPoint,
            in: container,
            fractionOfDistanceBetweenInsertionPoints: &fraction
        )
        guard index >= 0, index < length else { return nil }
        return index
    }

    /// 点击位置所在的词；标点和空白退化为一个完整字符，避免拆开组合字符。
    private func wordRange(containing index: Int) -> NSRange? {
        guard let storage = textStorage, storage.length > 0 else { return nil }
        let string = storage.string as NSString
        let target = min(max(index, 0), string.length - 1)
        var result: NSRange?
        string.enumerateSubstrings(
            in: NSRange(location: 0, length: string.length),
            options: [.byWords, .substringNotRequired]
        ) { _, range, _, stop in
            if target >= range.location, target < NSMaxRange(range) {
                result = range
                stop.pointee = true
            }
        }
        if let result {
            return clampedRange(result)
        }
        return clampedRange(string.rangeOfComposedCharacterSequence(at: target))
    }

    /// 将范围裁剪到当前正文长度内，文本被外部修改后也不会越界。
    private func clampedRange(_ range: NSRange?) -> NSRange? {
        guard let range, let length = textStorage?.length, length > 0 else { return nil }
        let location = min(max(range.location, 0), length)
        let maxLength = length - location
        let clampedLength = min(max(range.length, 0), maxLength)
        guard clampedLength > 0 else { return nil }
        return NSRange(location: location, length: clampedLength)
    }

    private func isBold(in range: NSRange?) -> Bool {
        guard let range = clampedRange(range),
              let font = textStorage?.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont
        else { return false }
        return NSFontManager.shared.traits(of: font).contains(.boldFontMask)
    }

    /// 切换文字的粗体，供右键菜单与测试直接调用。
    func applyBold() {
        defer { finishMenuSession() }
        guard let range = actionRange(), let storage = textStorage else { return }
        let regular = NSFont.systemFont(ofSize: CGFloat(baseFontSize))
        let bold = NSFontManager.shared.convert(regular, toHaveTrait: .boldFontMask)
        let current = storage.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont
        let isBold = current.map { NSFontManager.shared.traits(of: $0).contains(.boldFontMask) } ?? false
        storage.addAttribute(.font, value: isBold ? regular : bold, range: range)
        notifyChange()
    }

    /// 设置文字颜色，供右键菜单与测试直接调用。
    func applyTextColor(_ textColor: TextColor) {
        applyTextColor(textColor.nsColor)
    }

    /// 应用任意颜色；没有可作用文字时只更新后续输入的默认颜色。
    func applyTextColor(_ color: NSColor) {
        defer { finishMenuSession() }
        guard let range = actionRange() else {
            typingAttributes[.foregroundColor] = color
            return
        }
        applyColor(color, to: range)
    }

    private func applyColor(_ color: NSColor, to range: NSRange) {
        guard range.length > 0, let storage = textStorage else { return }
        storage.addAttribute(.foregroundColor, value: color, range: range)
        notifyChange()
    }

    @objc(toggleBold:) func toggleBold(_ sender: Any) {
        applyBold()
    }

    @objc(applyTextColorAction:) func applyTextColorAction(_ sender: Any) {
        defer { finishMenuSession() }
        guard let textColor = (sender as? NSMenuItem)?.representedObject as? TextColor,
              let range = actionRange() else { return }
        applyColor(textColor.nsColor, to: range)
    }

    /// 打开系统调色盘，选中的颜色通过 colorFromPanel: 写回正文。
    @objc(openColorPicker:) func openColorPicker(_ sender: Any) {
        if isColorPanelSessionActive {
            NSColorPanel.shared.orderFrontRegardless()
            return
        }
        defer { finishMenuSession() }
        // 没有作用范围时也打开调色盘，选中的颜色作为后续输入的默认颜色。
        let range = actionRange()
        beginColorPanelSession(with: range)

        let panel = NSColorPanel.shared
        panel.hidesOnDeactivate = false
        panel.setAction(NSSelectorFromString("colorFromPanel:"))
        panel.setTarget(self)
        panel.showsAlpha = false
        panel.isContinuous = false
        if let range,
           let color = textStorage?.attribute(.foregroundColor, at: range.location, effectiveRange: nil) as? NSColor {
            panel.color = color
        }
        panel.orderFrontRegardless()
    }

    @objc(colorFromPanel:) func colorFromPanel(_ panel: NSColorPanel) {
        // 调色盘可能多次回调，作用范围始终保持为打开面板时确定的范围。
        guard Self.activeColorPanelTarget === self else { return }
        if let range = clampedRange(colorPanelTargetRange) {
            applyColor(panel.color, to: range)
        } else {
            // 没有作用范围：只改后续输入的默认颜色。
            typingAttributes[.foregroundColor] = panel.color
        }
    }

    // MARK: - 调色盘会话

    /// 进入调色盘会话：锁定正文，直到调色盘关闭。
    /// - Parameter range: 作用范围；为空表示只改后续输入的默认颜色。
    func beginColorPanelSession(with range: NSRange?) {
        if interactionStateBeforeColorPanel == nil {
            interactionStateBeforeColorPanel = (isEditable: isEditable, isSelectable: isSelectable)
            toolTipBeforeColorPanel = toolTip
        }
        colorPanelTargetRange = range.flatMap { clampedRange($0) }
        isColorPanelSessionActive = true
        Self.activeColorPanelTarget = self
        isEditable = false
        isSelectable = false
        toolTip = "请先关闭调色盘，再操作正文"
    }

    /// 结束调色盘会话，恢复正文交互并清除本次范围。
    func endColorPanelSession() {
        guard isColorPanelSessionActive || interactionStateBeforeColorPanel != nil else { return }
        let targetRange = clampedRange(colorPanelTargetRange)
        colorPanelTargetRange = nil
        isColorPanelSessionActive = false

        if let state = interactionStateBeforeColorPanel {
            isEditable = state.isEditable
            isSelectable = state.isSelectable
        }
        interactionStateBeforeColorPanel = nil
        toolTip = toolTipBeforeColorPanel
        toolTipBeforeColorPanel = nil

        if Self.activeColorPanelTarget === self {
            Self.activeColorPanelTarget = nil
            let panel = NSColorPanel.shared
            panel.setTarget(nil)
            panel.setAction(nil)
        }

        if let targetRange {
            selectedRange = targetRange
        }
    }

    /// 调色盘已打开时禁止正文交互；若面板已被系统隐藏则恢复后再继续。
    private func canInteractWithText() -> Bool {
        guard isColorPanelSessionActive else { return true }
        guard !NSColorPanel.shared.isVisible else { return false }
        endColorPanelSession()
        return true
    }

    private func notifyChange() {
        delegate?.textDidChange?(Notification(name: NSText.didChangeNotification, object: self))
    }
}

extension NoteTextView: FontSizeApplying {
    /// 当前作用范围的字号：选区内字号一致时取该字号，否则取基准字号。
    var currentFontSize: Double {
        let selection = selectedRange()
        guard selection.length > 0, let storage = textStorage else { return baseFontSize }
        var sizes: Set<CGFloat> = []
        storage.enumerateAttribute(.font, in: selection, options: []) { value, _, _ in
            if let font = value as? NSFont {
                sizes.insert(font.pointSize)
            }
        }
        guard sizes.count == 1, let size = sizes.first else { return baseFontSize }
        return Double(size)
    }

    /// 字号调节的落点：选中文字时只改选区，没有选区时改全文。
    ///
    /// 改完必须让排版与显示一起失效：只改属性不清屏，屏幕上会残留上一次的字形。
    func applyFontSize(_ size: Double) {
        baseFontSize = size
        typingAttributes[.font] = NSFont.systemFont(ofSize: CGFloat(size))
        let selection = selectedRange()
        let range = selection.length > 0 ? selection : wholeTextRange()
        guard range.length > 0 else { return }
        applyFontSize(size, to: range)
    }
}

extension NoteTextView: NSMenuDelegate {
    func menuDidClose(_ menu: NSMenu) {
        finishMenuSession()
    }
}
