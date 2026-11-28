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

    init(x: Double = 120, y: Double = 120, width: Double = 320, height: Double = 360) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        x = try container.decodeIfPresent(Double.self, forKey: .x) ?? Self.default.x
        y = try container.decodeIfPresent(Double.self, forKey: .y) ?? Self.default.y
        width = try container.decodeIfPresent(Double.self, forKey: .width) ?? Self.default.width
        height = try container.decodeIfPresent(Double.self, forKey: .height) ?? Self.default.height
    }
}

/// 单个便签的完整状态。
struct Note: Codable, Equatable {
    var text: String
    /// 带字号、粗体与文字颜色属性的 RTF 数据；旧配置没有该字段时为 nil。
    var textRTF: Data?
    var fontSize: Double
    var color: NoteColor
    var isPinned: Bool
    var frame: NoteFrame

    init(
        text: String = "",
        textRTF: Data? = nil,
        fontSize: Double = 14,
        color: NoteColor = .yellow,
        isPinned: Bool = false,
        frame: NoteFrame = .default
    ) {
        self.text = text
        self.textRTF = textRTF
        self.fontSize = fontSize
        self.color = color
        self.isPinned = isPinned
        self.frame = frame
    }

    /// 兼容缺少字段的旧配置文件：缺失字段回退到默认值。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
        textRTF = try container.decodeIfPresent(Data.self, forKey: .textRTF)
        fontSize = FontSizePolicy.clamp(
            try container.decodeIfPresent(Double.self, forKey: .fontSize) ?? 14
        )
        color = try container.decodeIfPresent(NoteColor.self, forKey: .color) ?? .yellow
        isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        frame = try container.decodeIfPresent(NoteFrame.self, forKey: .frame) ?? .default
    }
}
