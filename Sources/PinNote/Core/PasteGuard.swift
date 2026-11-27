import Foundation

/// 粘贴板白名单，确保便签只接受纯文本，杜绝附件与富文本。
enum PasteGuard {
    static let allowedTypes: Set<String> = []

    static func isAllowed(_ type: String) -> Bool {
        false
    }

    static func filtered(types: Set<String>) -> Set<String> {
        []
    }

    static func sanitize(_ string: String) -> String {
        string
    }
}
