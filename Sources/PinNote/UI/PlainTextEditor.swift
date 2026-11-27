import AppKit
import SwiftUI

/// 将纯文本 NSTextView 桥接到 SwiftUI。
struct PlainTextEditor: NSViewRepresentable {
    @Binding var text: String
    let fontSize: Double

    func makeNSView(context: Context) -> PlainTextTextView {
        let view = PlainTextTextView(frame: .zero)
        view.configureForPlainText()
        view.delegate = context.coordinator
        view.string = text
        view.font = NSFont.systemFont(ofSize: CGFloat(fontSize))
        view.textColor = NSColor.labelColor
        view.drawsBackground = false
        return view
    }

    func updateNSView(_ nsView: PlainTextTextView, context: Context) {
        if nsView.string != text {
            nsView.string = text
        }
        let font = NSFont.systemFont(ofSize: CGFloat(fontSize))
        if nsView.font != font {
            nsView.font = font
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
            guard let view = notification.object as? NSTextView else { return }
            if view.string != parent.text {
                parent.text = view.string
            }
        }
    }
}
