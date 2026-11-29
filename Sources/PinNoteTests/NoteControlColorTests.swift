import XCTest
import AppKit
@testable import PinNote

/// 便签控件配色契约：齿轮、字号按钮、图钉等控件必须在所有便签背景上清晰可见，
/// 且不能随系统深浅模式漂移——便签背景固定是浅色，控件变浅就会糊在背景里。
final class NoteControlColorTests: XCTestCase {
    /// 回归问题：默认灰色语义色在浅色便签上对比度不足，放大后几乎看不见。
    func testControlColorIsReadableOnEveryNoteBackground() {
        for color in NoteColor.allCases {
            let ratio = contrastRatio(NSColor.noteControl, color.nsColor)
            XCTAssertGreaterThanOrEqual(
                ratio, 4.5,
                "控件色在\(color.displayName)背景上的对比度只有 \(ratio)，低于 4.5"
            )
        }
    }

    /// 置顶状态用蓝色区分，但同样不能因为系统切到深色模式就变浅。
    func testPinnedControlColorIsReadableOnEveryNoteBackground() {
        for color in NoteColor.allCases {
            let ratio = contrastRatio(NSColor.notePinnedControl, color.nsColor)
            XCTAssertGreaterThanOrEqual(
                ratio, 3.0,
                "置顶蓝色在\(color.displayName)背景上的对比度只有 \(ratio)，低于 3.0"
            )
        }
    }

    /// 控件色必须是固定 sRGB，不能像语义色那样随外观变成浅色。
    func testControlColorDoesNotFollowSystemAppearance() {
        let light = components(of: .noteControl)
        let previous = NSApp.appearance
        NSApp.appearance = NSAppearance(named: .darkAqua)
        defer { NSApp.appearance = previous }
        let dark = components(of: .noteControl)

        XCTAssertEqual(light.0, dark.0, accuracy: 0.001)
        XCTAssertEqual(light.1, dark.1, accuracy: 0.001)
        XCTAssertEqual(light.2, dark.2, accuracy: 0.001)
    }

    // MARK: - 辅助

    private func components(of color: NSColor) -> (CGFloat, CGFloat, CGFloat) {
        guard let srgb = color.usingColorSpace(.sRGB) else {
            XCTFail("颜色无法转换到 sRGB")
            return (0, 0, 0)
        }
        return (srgb.redComponent, srgb.greenComponent, srgb.blueComponent)
    }

    private func contrastRatio(_ foreground: NSColor, _ background: NSColor) -> Double {
        let a = luminance(foreground)
        let b = luminance(background)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private func luminance(_ color: NSColor) -> Double {
        guard let srgb = color.usingColorSpace(.sRGB) else {
            XCTFail("颜色无法转换到 sRGB")
            return 0
        }
        let linear = [srgb.redComponent, srgb.greenComponent, srgb.blueComponent].map { component -> Double in
            let value = Double(component)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
}
