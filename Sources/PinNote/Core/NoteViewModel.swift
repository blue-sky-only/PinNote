import Foundation
import Combine

/// 便签界面状态与持久化的桥接，所有修改都会即时写回本地配置。
final class NoteViewModel: ObservableObject {
    @Published var note: Note

    private let store: NoteStore

    init(store: NoteStore) {
        self.store = store
        self.note = store.load()
    }

    func setText(_ text: String, rtf: Data?) {
        guard note.text != text || note.textRTF != rtf else { return }
        note.text = text
        note.textRTF = rtf
        commit()
    }

    func togglePin() {
        note.isPinned = PinPolicy.toggle(note.isPinned)
        commit()
    }

    func adjustFontSize(by steps: Int) {
        let newValue = FontSizePolicy.adjust(note.fontSize, by: steps)
        guard newValue != note.fontSize else { return }
        note.fontSize = newValue
        commit()
    }

    func setColor(_ color: NoteColor) {
        guard note.color != color else { return }
        note.color = color
        commit()
    }

    func updateFrame(_ frame: NoteFrame) {
        guard note.frame != frame else { return }
        note.frame = frame
        commit()
    }

    private func commit() {
        store.save(note)
    }
}
