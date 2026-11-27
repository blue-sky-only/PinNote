import Foundation

/// 置顶状态对应的窗口层级，由 AppKit 桥接层转换为 NSWindow.Level。
enum WindowLayer: String, Codable, Equatable {
    case normal
    case floating
}

/// 图钉置顶的纯业务逻辑。
enum PinPolicy {
    static func toggle(_ current: Bool) -> Bool {
        current
    }

    static func layer(isPinned: Bool) -> WindowLayer {
        .normal
    }
}
