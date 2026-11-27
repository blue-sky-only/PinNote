import Foundation

/// 置顶状态对应的窗口层级，由 AppKit 桥接层转换为 NSWindow.Level。
enum WindowLayer: String, Codable, Equatable {
    case normal
    case floating
}

/// 图钉置顶的纯业务逻辑。
enum PinPolicy {
    /// 点击图钉切换置顶状态。
    static func toggle(_ current: Bool) -> Bool {
        !current
    }

    /// 置顶时使用 floating 层级，位于所有普通应用窗口之上，但不遮挡菜单栏与系统弹窗。
    static func layer(isPinned: Bool) -> WindowLayer {
        isPinned ? .floating : .normal
    }
}
