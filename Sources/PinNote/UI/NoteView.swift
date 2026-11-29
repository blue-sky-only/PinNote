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

extension NSColor {
    /// 便签内控件的统一前景色。
    ///
    /// 便签背景是五种固定的浅色，不会随系统深浅模式变化；如果用 `.secondaryLabelColor`
    /// 这类语义色，深色模式下控件会变浅，落在浅色便签上几乎看不见。这里用固定 sRGB
    /// 深色，保证每种背景色下都有足够对比。
    static var noteControl: NSColor {
        NSColor(srgbRed: 0.18, green: 0.18, blue: 0.20, alpha: 1)
    }

    /// 置顶状态的固定蓝色，用来和未置顶的深灰区分，同样不随系统外观漂移。
    static var notePinnedControl: NSColor {
        NSColor(srgbRed: 0.00, green: 0.42, blue: 0.85, alpha: 1)
    }
}

struct NoteView: View {
    @ObservedObject var viewModel: NoteViewModel
    @State private var showingSettings = false
    /// 开机自启动开关状态，每次打开设置面板时重新读取，避免状态不同步。
    @State private var loginItemEnabled = false
    /// 等待用户在系统设置中批准。
    @State private var loginItemNeedsApproval = false
    /// 切换失败时提示用户。
    @State private var loginItemError: String?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
                PlainTextEditor(
                    text: viewModel.note.text,
                    rtfData: viewModel.note.textRTF,
                    fontSize: viewModel.note.fontSize,
                    onChange: { text, rtf in
                        viewModel.setText(text, rtf: rtf)
                    },
                    onFontSizeTargetReady: { target in
                        viewModel.fontSizeTarget = target
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                separator
                toolbar
            }

            Button {
                showingSettings.toggle()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(nsColor: .noteControl))
            }
            .buttonStyle(.plain)
            .help("设置")
            .padding(.trailing, 10)
            .padding(.top, 6)
            .popover(isPresented: $showingSettings, arrowEdge: .bottom) {
                settingsPopover
            }
        }
        .background(Color.clear)
        .alert(
            "开机自启动设置失败",
            isPresented: Binding(
                get: { loginItemError != nil },
                set: { if !$0 { loginItemError = nil } }
            ),
            actions: {
                Button("好", role: .cancel) { loginItemError = nil }
            },
            message: {
                Text(loginItemError ?? "")
            }
        )
    }

    private var separator: some View {
        Rectangle()
            .fill(Color.black.opacity(0.08))
            .frame(height: 1)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Button {
                viewModel.adjustFontSize(by: -1)
            } label: {
                Text("A-")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(nsColor: .noteControl))
                    .frame(width: 26, height: 22)
            }
            .buttonStyle(.plain)
            .help("缩小字号")

            Button {
                viewModel.adjustFontSize(by: 1)
            } label: {
                Text("A+")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(nsColor: .noteControl))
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
                                        viewModel.note.color == color ? Color(nsColor: .noteControl) : Color.clear,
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
                    get: { loginItemEnabled },
                    set: { enabled in
                        toggleLoginItem(enabled)
                    }
                )
            )
            if loginItemNeedsApproval {
                Text("已在登录项中登记，还需到「系统设置 → 通用 → 登录项与扩展」中批准。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: 220)
        .onAppear(perform: refreshLoginItemState)
    }

    /// 读取登录项真实状态：用户可能在系统设置里批准过，开关要跟着更新。
    private func refreshLoginItemState() {
        let state = LoginItemService.shared.state
        loginItemEnabled = state != .disabled
        loginItemNeedsApproval = state == .requiresApproval
    }

    /// 切换开机自启动；失败时把错误告诉用户，而不是只写日志。
    private func toggleLoginItem(_ enabled: Bool) {
        do {
            try LoginItemService.shared.setEnabled(enabled)
            loginItemError = nil
        } catch {
            loginItemError = "设置开机自启动失败：\(error.localizedDescription)"
        }
        refreshLoginItemState()
    }
}
