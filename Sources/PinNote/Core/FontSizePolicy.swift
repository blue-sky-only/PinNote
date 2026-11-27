import Foundation

/// 字号调节的纯业务逻辑，不依赖任何 UI 框架。
enum FontSizePolicy {
    static let min = 12.0
    static let max = 48.0
    static let step = 2.0

    static func clamp(_ value: Double) -> Double {
        value
    }

    static func adjust(_ value: Double, by steps: Int) -> Double {
        value
    }
}
