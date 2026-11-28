import AppKit
import Combine
import SwiftUI

extension WindowLayer {
    /// floating 层级位于所有普通应用窗口之上，同时不遮挡菜单栏与系统弹窗。
    var nsWindowLevel: NSWindow.Level {
        switch self {
        case .normal:
            return .normal
        case .floating:
            return .floating
        }
    }
}

/// 管理便签窗口：标题栏图钉、层级、拖动、缩放，以及位置尺寸的防抖持久化。
final class NoteWindowController: NSObject, NSWindowDelegate {
    private let viewModel: NoteViewModel
    private let window: NSWindow
    private let hostingController: NSHostingController<NoteView>
    private let pinButton = NSButton(frame: NSRect(x: 4, y: 4, width: 28, height: 24))
    private var pinAccessory: NSTitlebarAccessoryViewController?
    private var saveWorkItem: DispatchWorkItem?
    private var noteObserver: AnyCancellable?

    init(viewModel: NoteViewModel) {
        self.viewModel = viewModel

        let note = viewModel.note
        let contentRect = NSRect(
            x: note.frame.x,
            y: note.frame.y,
            width: note.frame.width,
            height: note.frame.height
        )

        self.window = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        let hostingController = NSHostingController(rootView: NoteView(viewModel: viewModel))
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        self.hostingController = hostingController

        super.init()

        window.title = "PinNote"
        window.isRestorable = false
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = note.color.nsColor
        window.level = PinPolicy.layer(isPinned: note.isPinned).nsWindowLevel
        window.delegate = self
        installTitlebarPin(isPinned: note.isPinned)

        // 用普通容器承载 SwiftUI 视图，避免 hosting 视图的 fitting size 改写窗口尺寸。
        let container = NSView(frame: contentRect)
        container.wantsLayer = true
        hostingController.view.frame = container.bounds
        hostingController.view.autoresizingMask = [.width, .height]
        container.addSubview(hostingController.view)
        window.contentView = container
        window.contentMinSize = NSSize(width: 280, height: 240)

        noteObserver = viewModel.$note.sink { [weak self] note in
            guard let self else { return }
            self.window.backgroundColor = note.color.nsColor
            self.window.level = PinPolicy.layer(isPinned: note.isPinned).nsWindowLevel
            self.updatePinButton(isPinned: note.isPinned)
        }
    }

    private func installTitlebarPin(isPinned: Bool) {
        pinButton.bezelStyle = .inline
        pinButton.isBordered = false
        pinButton.imagePosition = .imageOnly
        pinButton.target = self
        pinButton.action = #selector(togglePin)
        updatePinButton(isPinned: isPinned)

        let accessory = NSTitlebarAccessoryViewController()
        let wrapper = NSView(frame: NSRect(x: 0, y: 0, width: 160, height: 32))
        wrapper.addSubview(pinButton)
        pinButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            pinButton.centerXAnchor.constraint(equalTo: wrapper.centerXAnchor),
            pinButton.centerYAnchor.constraint(equalTo: wrapper.centerYAnchor),
        ])
        accessory.view = wrapper
        accessory.layoutAttribute = .left
        window.addTitlebarAccessoryViewController(accessory)
        pinAccessory = accessory
        updatePinAccessoryWidth()
    }

    /// 让图钉在标题栏水平居中：accessory 从红黄绿按钮之后开始，宽度取剩余空间的对称值。
    private func updatePinAccessoryWidth() {
        guard let accessory = pinAccessory else { return }
        // 红黄绿按钮所在的标题栏容器是 accessory 的排布参照系。
        let zoomButton = window.standardWindowButton(.zoomButton)
        guard let reference = zoomButton?.superview ?? window.contentView else { return }
        let trafficRight = zoomButton.map { $0.convert($0.bounds, to: reference).maxX } ?? 72
        let accessoryOrigin = trafficRight + 8
        let center = reference.bounds.width / 2
        // 起点到窗口中点的距离决定 accessory 宽度，图钉才会正好落在窗口中心。
        let width = max(36, 2 * (center - accessoryOrigin))
        accessory.view.frame.size.width = width
    }

    private func updatePinButton(isPinned: Bool) {
        pinButton.image = NSImage(
            systemSymbolName: isPinned ? "pin.fill" : "pin",
            accessibilityDescription: isPinned ? "取消置顶" : "置顶"
        )
        pinButton.contentTintColor = isPinned ? .systemBlue : .secondaryLabelColor
        pinButton.toolTip = isPinned ? "取消置顶" : "置顶于所有普通窗口之上"
    }

    @objc private func togglePin() {
        viewModel.togglePin()
    }

    func show() {
        let frame = resolvedFrame()
        window.setFrame(frame, display: false)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // SwiftUI 首轮布局可能改写窗口尺寸，布局结束后恢复持久化的位置与尺寸。
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.window.setFrame(self.resolvedFrame(), display: true)
        }
    }

    /// 恢复窗口位置：把持久化的位置收敛到当前可见屏幕内，避免便签开到屏幕外。
    private func resolvedFrame() -> NSRect {
        let saved = viewModel.note.frame
        let placement = WindowPlacement.resolve(
            saved: saved,
            visibleFrames: NSScreen.screens.map(\.visibleFrame)
        )
        return NSRect(
            x: placement.x,
            y: placement.y,
            width: placement.width,
            height: placement.height
        )
    }

    func windowDidMove(_ notification: Notification) {
        scheduleFrameSave()
    }

    func windowDidResize(_ notification: Notification) {
        updatePinAccessoryWidth()
        scheduleFrameSave()
    }

    /// 窗口关闭前立即落盘，避免防抖窗口内丢失位置。
    func windowWillClose(_ notification: Notification) {
        flushPendingFrameSave()
    }

    /// 应用退出前立即落盘。
    func flushPendingFrameSave() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        persistFrame()
    }

    private func scheduleFrameSave() {
        // 最小化时窗口框会变成 Dock 上的迷你矩形，不能把它当成真实位置写回。
        guard !window.isMiniaturized else { return }
        saveWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.persistFrame()
        }
        saveWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: workItem)
    }

    private func persistFrame() {
        guard !window.isMiniaturized else { return }
        let frame = window.frame
        viewModel.updateFrame(
            NoteFrame(
                x: Double(frame.origin.x),
                y: Double(frame.origin.y),
                width: Double(frame.width),
                height: Double(frame.height)
            )
        )
    }
}
