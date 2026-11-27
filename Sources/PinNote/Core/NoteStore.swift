import Foundation

/// 便签本地持久化，测试时注入临时目录即可隔离文件系统。
struct NoteStore {
    let directoryURL: URL

    private var fileURL: URL {
        directoryURL.appendingPathComponent("note.json", isDirectory: false)
    }

    func load() -> Note {
        Note()
    }

    func save(_ note: Note) {
        // 桩实现：红灯阶段暂不写入。
    }
}
