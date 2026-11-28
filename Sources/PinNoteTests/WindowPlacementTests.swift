import XCTest
@testable import PinNote

/// 窗口位置恢复策略：保存的位置完全落在可见区域之外时要把窗口移回屏幕内。
final class WindowPlacementTests: XCTestCase {
    /// 主屏可见区域（屏幕坐标原点左下）。
    private let primary = NSRect(x: 0, y: 0, width: 1512, height: 944)
    /// 左侧外接显示器。
    private let secondary = NSRect(x: -1920, y: 0, width: 1920, height: 1080)

    func testPositionInsideVisibleFrameIsKept() {
        let saved = NoteFrame(x: 300, y: 400, width: 320, height: 360)

        let resolved = WindowPlacement.resolve(saved: saved, visibleFrames: [primary])

        XCTAssertEqual(resolved, saved)
    }

    func testPositionOnSecondaryDisplayIsKept() {
        let saved = NoteFrame(x: -1500, y: 300, width: 320, height: 360)

        let resolved = WindowPlacement.resolve(saved: saved, visibleFrames: [primary, secondary])

        XCTAssertEqual(resolved, saved)
    }

    /// 外接显示器被拔掉后，窗口不能留在屏幕外。
    func testPositionOnDisconnectedDisplayIsMovedBack() {
        let saved = NoteFrame(x: -1500, y: 300, width: 320, height: 360)

        let resolved = WindowPlacement.resolve(saved: saved, visibleFrames: [primary])

        XCTAssertNotEqual(resolved.x, saved.x)
        XCTAssertTrue(primary.contains(NSRect(x: resolved.x, y: resolved.y, width: resolved.width, height: resolved.height)))
    }

    /// 标题栏被遮住时同样视为不可见，窗口要能被用户找到。
    func testPositionWhoseTitleBarIsOffscreenIsMovedBack() {
        // 窗口顶部高于屏幕可见区域，只剩底部落在屏幕内，标题栏点不到。
        let saved = NoteFrame(x: 300, y: 800, width: 320, height: 360)

        let resolved = WindowPlacement.resolve(saved: saved, visibleFrames: [primary])

        XCTAssertNotEqual(resolved.y, saved.y)
        XCTAssertTrue(primary.contains(NSRect(x: resolved.x, y: resolved.y, width: resolved.width, height: resolved.height)))
    }

    /// 窗口比屏幕还大时要收敛到可见尺寸，避免标题栏在屏幕外。
    func testOversizedWindowIsShrunkToVisibleFrame() {
        let saved = NoteFrame(x: 100, y: 100, width: 3000, height: 2000)

        let resolved = WindowPlacement.resolve(saved: saved, visibleFrames: [primary])

        XCTAssertLessThanOrEqual(resolved.width, Double(primary.width))
        XCTAssertLessThanOrEqual(resolved.height, Double(primary.height))
    }

    /// 没有任何可见区域时保持原样，交由系统决定。
    func testNoVisibleFrameKeepsSavedPosition() {
        let saved = NoteFrame(x: 300, y: 400, width: 320, height: 360)

        XCTAssertEqual(WindowPlacement.resolve(saved: saved, visibleFrames: []), saved)
    }
}
