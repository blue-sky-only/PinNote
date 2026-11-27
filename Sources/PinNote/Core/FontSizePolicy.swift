import Foundation

/// 字号调节的纯业务逻辑，不依赖任何 UI 框架。
enum FontSizePolicy {
    static let min = 12.0
    static let max = 48.0
    static let step = 2.0

    static func clamp(_ value: Double) -> Double {
        Swift.min(Swift.max(value, min), max)
    }

    /// 按步数增减字号，结果始终被钳制在允许范围内。
    static func adjust(_ value: Double, by steps: Int) -> Double {
        clamp(value + Double(steps) * step)
    }
}
