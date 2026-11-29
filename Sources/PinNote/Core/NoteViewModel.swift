import Foundation
import Combine

/// 便签界面状态与持久化的桥接，所有修改都会即时写回本地配置。
final class NoteViewModel: ObservableObject {
    @Published var note: Note

    private let store: NoteStore

    /// 字号调节的执行者，由正文视图注册。
    /// 弱引用避免正文视图与视图模型互相持有。
    weak var fontSizeTarget: FontSizeApplying?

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

    /// 调整字号：选中文字时只调整选区，没有选区时调整全文。
    ///
    /// 以当前作用范围的字号为基准：选中一段大字时，放大才不会反而变小。
    /// 新的字号先记入便签（作为后续输入的默认字号），再交给正文视图落到具体范围。
    func adjustFontSize(by steps: Int) {
        let reference = fontSizeTarget?.currentFontSize ?? note.fontSize
        let newValue = FontSizePolicy.adjust(reference, by: steps)
        guard newValue != reference else { return }
        note.fontSize = newValue
        commit()
        fontSizeTarget?.applyFontSize(newValue)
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
