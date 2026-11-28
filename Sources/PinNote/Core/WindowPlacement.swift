import Foundation

/// 窗口位置收敛策略：把持久化的窗口位置限制在可见屏幕区域内。
///
/// 外接显示器拔掉、分辨率变化或系统重置布局后，之前保存的位置可能完全落在
/// 所有可见区域之外，恢复时会把便签放到用户找不到的地方，甚至误以为内容丢失。
enum WindowPlacement {
    /// 用标题栏区域判断窗口是否可见：正文可见但标题栏在屏幕外时用户同样无法操作。
    private static let titleBarProbeHeight: CGFloat = 30
    /// 移回屏幕时与边缘保持的间距。
    private static let margin: CGFloat = 40
    /// 窗口最小可用尺寸，避免把窗口缩到无法操作。
    private static let minimumSize: CGFloat = 160

    /// 根据当前可见区域计算应当恢复的窗口位置。
    /// - Parameters:
    ///   - saved: 持久化的窗口位置与尺寸。
    ///   - visibleFrames: 各屏幕的可见区域（屏幕坐标系）。
    /// - Returns: 收敛后的窗口位置。
    static func resolve(saved: NoteFrame, visibleFrames: [NSRect]) -> NoteFrame {
        guard let primary = visibleFrames.first else { return saved }

        let rect = NSRect(x: saved.x, y: saved.y, width: saved.width, height: saved.height)
        let probe = NSRect(
            x: rect.minX,
            y: rect.maxY - titleBarProbeHeight,
            width: rect.width,
            height: titleBarProbeHeight
        )
        let isReachable = visibleFrames.contains { $0.intersects(probe) }

        let size = clampedSize(saved, within: primary)
        guard !isReachable else {
            return NoteFrame(x: saved.x, y: saved.y, width: size.width, height: size.height)
        }

        // 标题栏完全不可见：把窗口移回主屏可见区域的左上角。
        return NoteFrame(
            x: Double(primary.minX + margin),
            y: Double(primary.maxY - size.height - margin),
            width: size.width,
            height: size.height
        )
    }

    /// 窗口尺寸超过可见区域时收敛到可见尺寸。
    private static func clampedSize(_ saved: NoteFrame, within visible: NSRect) -> (width: Double, height: Double) {
        let maxWidth = max(minimumSize, Double(visible.width) - margin)
        let maxHeight = max(minimumSize, Double(visible.height) - margin)
        return (
            width: min(saved.width, maxWidth),
            height: min(saved.height, maxHeight)
        )
    }
}
