import AppKit
import SwiftUI

/// 将便签 NSTextView 桥接到 SwiftUI。
///
/// 正文放在 NSScrollView 里：便签窗口可以缩得很小，文字超出可见区域时仍能滚动查看与编辑。
struct PlainTextEditor: NSViewRepresentable {
    let text: String
    let rtfData: Data?
    let fontSize: Double
    /// 正文变化时一次性回调文本与 RTF，保证每次改动只写一次磁盘。
    let onChange: (String, Data?) -> Void
    /// 注册字号调节的执行者，供工具栏的放大/缩小按钮使用。
    let onFontSizeTargetReady: (FontSizeApplying) -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let textView = NoteTextView(frame: .zero)
        textView.configure(fontSize: fontSize)
        textView.delegate = context.coordinator
        textView.applyAttributedString(
            NoteTextSerializer.attributed(
                from: rtfData,
                fallbackText: text,
                fontSize: fontSize
            )
        )
        onFontSizeTargetReady(textView)
        return textView.makeScrollView()
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NoteTextView else { return }
        // 外部修改文本时重建内容；用户正在输入时保留光标和已有属性。
        if textView.string != text {
            textView.applyAttributedString(
                NoteTextSerializer.attributed(
                    from: rtfData,
                    fallbackText: text,
                    fontSize: fontSize
                )
            )
        }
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
            // 文本与 RTF 必须一起提交：分开写会先落盘一份 text 与 RTF 不匹配的数据。
            if newText != parent.text || newRTF != parent.rtfData {
                parent.onChange(newText, newRTF)
            }
        }
    }
}
