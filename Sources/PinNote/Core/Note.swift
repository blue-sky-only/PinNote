import Foundation

/// 便签背景可选颜色。原始值用于本地持久化。
enum NoteColor: String, Codable, CaseIterable, Identifiable {
    case yellow
    case pink
    case blue
    case green
    case gray

    var id: String { rawValue }
}

/// 便签窗口的位置与尺寸，使用屏幕坐标保存。
struct NoteFrame: Codable, Equatable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    static let `default` = NoteFrame(x: 120, y: 120, width: 320, height: 360)
}

/// 单个便签的完整状态。
struct Note: Codable, Equatable {
    var text: String
    var fontSize: Double
    var color: NoteColor
    var isPinned: Bool
    var frame: NoteFrame

    init(
        text: String = "",
        fontSize: Double = 14,
        color: NoteColor = .yellow,
        isPinned: Bool = false,
        frame: NoteFrame = .default
    ) {
        self.text = text
        self.fontSize = fontSize
        self.color = color
        self.isPinned = isPinned
        self.frame = frame
    }
}
