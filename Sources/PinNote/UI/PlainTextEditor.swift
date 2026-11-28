import AppKit
import SwiftUI

/// 将便签 NSTextView 桥接到 SwiftUI。
struct PlainTextEditor: NSViewRepresentable {
    @Binding var text: String
    @Binding var rtfData: Data?
    let fontSize: Double

    func makeNSView(context: Context) -> NoteTextView {
        let view = NoteTextView(frame: .zero)
        view.configure(fontSize: fontSize)
        view.delegate = context.coordinator
        view.applyAttributedString(
            NoteTextSerializer.attributed(
                from: rtfData,
                fallbackText: text,
                fontSize: fontSize
            )
        )
        return view
    }

    func updateNSView(_ nsView: NoteTextView, context: Context) {
        // 外部修改文本时重建内容；用户正在输入时保留光标和已有属性。
        if nsView.string != text {
            nsView.applyAttributedString(
                NoteTextSerializer.attributed(
                    from: rtfData,
                    fallbackText: text,
                    fontSize: fontSize
                )
            )
        }
        nsView.updateFontSize(fontSize)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        private let parent: PlainTextEditor

        init(_ parent: PlainTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NoteTextView else { return }
            let newText = view.string
            let newRTF = view.rtfData()
            if newText != parent.text {
                parent.text = newText
            }
            if newRTF != parent.rtfData {
                parent.rtfData = newRTF
            }
        }
    }
}
