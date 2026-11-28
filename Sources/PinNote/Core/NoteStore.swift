import Foundation

/// 便签本地持久化，测试时注入临时目录即可隔离文件系统。
struct NoteStore {
    let directoryURL: URL

    private var fileURL: URL {
        directoryURL.appendingPathComponent("note.json", isDirectory: false)
    }

    /// 读取配置；文件不存在时回退到默认便签。
    ///
    /// 文件存在但内容损坏时先备份原文件再回退：直接丢弃会让用户数据被默认值覆盖后无法找回。
    func load() -> Note {
        guard let data = try? Data(contentsOf: fileURL) else {
            return Note()
        }
        guard let note = try? JSONDecoder().decode(Note.self, from: data) else {
            backupCorruptedFile()
            return Note()
        }
        return note
    }

    /// 把损坏的配置文件另存一份，便于用户找回内容。
    private func backupCorruptedFile() {
        let backupURL = directoryURL.appendingPathComponent("note.json.corrupted", isDirectory: false)
        try? FileManager.default.removeItem(at: backupURL)
        do {
            try FileManager.default.copyItem(at: fileURL, to: backupURL)
        } catch {
            NSLog("PinNote 备份损坏配置失败: \(error.localizedDescription)")
        }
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
