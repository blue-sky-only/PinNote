import Foundation

/// 便签本地持久化，测试时注入临时目录即可隔离文件系统。
struct NoteStore {
    let directoryURL: URL

    private var fileURL: URL {
        directoryURL.appendingPathComponent("note.json", isDirectory: false)
    }

    /// 读取配置；文件不存在、损坏或字段不合法时回退到默认便签。
    func load() -> Note {
        guard let data = try? Data(contentsOf: fileURL),
              let note = try? JSONDecoder().decode(Note.self, from: data)
        else {
            return Note()
        }
        return note
    }

    /// 原子写入配置；失败时保留内存状态，不中断便签使用。
    func save(_ note: Note) {
        do {
            try FileManager.default.createDirectory(
                at: directoryURL,
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(note)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("PinNote 保存配置失败: \(error.localizedDescription)")
        }
    }
}
