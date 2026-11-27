import Foundation

/// 粘贴板白名单，确保便签只接受纯文本，杜绝附件与富文本。
enum PasteGuard {
    /// 仅放行纯文本类型，图片、文件 URL、富文本（rtf/rtfd）全部拒绝。
    static let allowedTypes: Set<String> = [
        "public.utf8-plain-text",
        "public.plain-text",
        "com.apple.traditional-mac-plain-text",
    ]

    static func isAllowed(_ type: String) -> Bool {
        allowedTypes.contains(type)
    }

    static func filtered(types: Set<String>) -> Set<String> {
        types.filter(isAllowed)
    }

    /// 移除富文本粘贴时常见的附件占位符，避免残留不可见对象。
    static func sanitize(_ string: String) -> String {
        string.replacingOccurrences(of: "\u{FFFC}", with: "")
    }
}
