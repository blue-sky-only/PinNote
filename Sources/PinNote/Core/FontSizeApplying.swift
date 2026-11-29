import Foundation

/// 字号调节的执行者。
///
/// 界面只负责给出「放大/缩小」的动作，具体作用到选区还是全文由正文视图判断：
/// 选中文字时只调整选区，没有选区时调整全文。
protocol FontSizeApplying: AnyObject {
    /// 当前作用范围的字号：选区内字号一致时取该字号，否则取便签的基准字号。
    ///
    /// 放大/缩小以它为基准，选中一段大字时放大才不会反而变小。
    var currentFontSize: Double { get }

    /// 应用新的字号。
    /// - Parameter size: 新的字号（磅）。
    func applyFontSize(_ size: Double)
}
