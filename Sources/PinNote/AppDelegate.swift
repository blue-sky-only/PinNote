import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: NoteStore!
    private var viewModel: NoteViewModel!
    private var windowController: NoteWindowController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 单元测试以当前应用为宿主，测试期间不创建真实窗口。
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }

        let supportDirectory = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0].appendingPathComponent("PinNote", isDirectory: true)

        store = NoteStore(directoryURL: supportDirectory)
        viewModel = NoteViewModel(store: store)
        windowController = NoteWindowController(viewModel: viewModel)
        windowController.show()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    /// 退出前把防抖中的窗口位置立即落盘。
    func applicationWillTerminate(_ notification: Notification) {
        windowController?.flushPendingFrameSave()
    }
}
