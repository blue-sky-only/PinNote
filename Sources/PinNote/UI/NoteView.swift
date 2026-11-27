import AppKit
import SwiftUI

extension NoteColor {
    /// 不透明的便签背景色，使用 sRGB 保证不同显示器上观感一致。
    var nsColor: NSColor {
        switch self {
        case .yellow:
            return NSColor(srgbRed: 1.00, green: 0.94, blue: 0.72, alpha: 1)
        case .pink:
            return NSColor(srgbRed: 1.00, green: 0.82, blue: 0.86, alpha: 1)
        case .blue:
            return NSColor(srgbRed: 0.78, green: 0.89, blue: 1.00, alpha: 1)
        case .green:
            return NSColor(srgbRed: 0.80, green: 0.94, blue: 0.80, alpha: 1)
        case .gray:
            return NSColor(srgbRed: 0.90, green: 0.90, blue: 0.90, alpha: 1)
        }
    }

    var displayName: String {
        switch self {
        case .yellow: return "黄色"
        case .pink: return "粉色"
        case .blue: return "蓝色"
        case .green: return "绿色"
        case .gray: return "灰色"
        }
    }
}

struct NoteView: View {
    @ObservedObject var viewModel: NoteViewModel
    @State private var showingSettings = false

    var body: some View {
        VStack(spacing: 0) {
            header
            separator
            PlainTextEditor(
                text: Binding(
                    get: { viewModel.note.text },
                    set: { viewModel.setText($0) }
                ),
                fontSize: viewModel.note.fontSize
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            separator
            toolbar
        }
        .background(Color.clear)
    }

    private var separator: some View {
        Rectangle()
            .fill(Color.black.opacity(0.08))
            .frame(height: 1)
    }

    /// 顶部正中的图钉，右侧是设置入口。
    private var header: some View {
        ZStack {
            HStack {
                Spacer(minLength: 0)
                Button {
                    viewModel.togglePin()
                } label: {
                    Image(systemName: viewModel.note.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(viewModel.note.isPinned ? .blue : .secondary)
                        .frame(width: 28, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(viewModel.note.isPinned ? "取消置顶" : "置顶于所有普通窗口之上")
                Spacer(minLength: 0)
            }

            HStack {
                Spacer()
                Button {
                    showingSettings.toggle()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("设置")
                .popover(isPresented: $showingSettings, arrowEdge: .bottom) {
                    settingsPopover
                }
            }
            .padding(.trailing, 12)
        }
        .frame(height: 32)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Button {
                viewModel.adjustFontSize(by: -1)
            } label: {
                Text("A-")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 26, height: 22)
            }
            .buttonStyle(.plain)
            .help("缩小字号")

            Button {
                viewModel.adjustFontSize(by: 1)
            } label: {
                Text("A+")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 26, height: 22)
            }
            .buttonStyle(.plain)
            .help("放大字号")

            Spacer()

            HStack(spacing: 8) {
                ForEach(NoteColor.allCases) { color in
                    Button {
                        viewModel.setColor(color)
                    } label: {
                        Circle()
                            .fill(Color(nsColor: color.nsColor))
                            .frame(width: 16, height: 16)
                            .overlay(
                                Circle()
                                    .stroke(
                                        viewModel.note.color == color ? Color.primary : Color.clear,
                                        lineWidth: 2
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .help(color.displayName)
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 34)
    }

    private var settingsPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("便签设置")
                .font(.headline)
            Toggle(
                "开机自启动",
                isOn: Binding(
                    get: { LoginItemService.shared.isEnabled() },
                    set: { enabled in
                        do {
                            try LoginItemService.shared.setEnabled(enabled)
                        } catch {
                            NSLog("PinNote 设置开机自启动失败: \(error.localizedDescription)")
                        }
                    }
                )
            )
        }
        .padding(16)
        .frame(width: 220)
    }
}
