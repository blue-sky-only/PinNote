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
        let trafficRight = window.standardWindowButton(.zoomButton)?.frame.maxX ?? 72
        let width = max(36, window.frame.width - 2 * trafficRight)
        pinAccessory?.view.frame.size.width = width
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
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // SwiftUI 首轮布局可能改写窗口尺寸，布局结束后恢复持久化的位置与尺寸。
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let frame = self.viewModel.note.frame
            self.window.setFrame(
                NSRect(
                    x: frame.x,
                    y: frame.y,
                    width: frame.width,
                    height: frame.height
                ),
                display: true
            )
        }
    }

    func windowDidMove(_ notification: Notification) {
        scheduleFrameSave()
    }

    func windowDidResize(_ notification: Notification) {
        updatePinAccessoryWidth()
        scheduleFrameSave()
    }

    private func scheduleFrameSave() {
        saveWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let frame = self.window.frame
            self.viewModel.updateFrame(
                NoteFrame(
                    x: Double(frame.origin.x),
                    y: Double(frame.origin.y),
                    width: Double(frame.width),
                    height: Double(frame.height)
                )
            )
        }
        saveWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: workItem)
    }
}
