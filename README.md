# PinNote

一个 macOS 原生便签应用：不透明背景、单个便签、图钉一键置顶，文本与外观设置自动本地持久化。

## 功能

- 便签默认以普通窗口显示；点击顶部正中的图钉后，窗口层级切换为 `floating`（位于所有普通应用窗口之上，不遮挡菜单栏与系统弹窗），再次点击恢复普通层级。
- 可输入纯文本，底部 `A-` / `A+` 调节字号（默认 14，范围 12–48，步进 2）。
- 底部五色色块切换便签背景色（黄、粉、蓝、绿、灰），背景始终不透明。
- 粘贴板仅放行纯文本：图片、文件、富文本等附件无法粘贴或拖入便签。
- 窗口可拖动、可调整大小；文本内容、字号、颜色、置顶状态与窗口位置尺寸实时保存到 `~/Library/Application Support/PinNote/note.json`。
- 右上角齿轮菜单提供「开机自启动」开关（基于 macOS 13+ 的 `SMAppService`）。

## 构建与运行

环境：macOS 13 及以上、Xcode 15 及以上（本项目在 macOS 26.7 / Xcode 27.2 下验证）。

```bash
# 构建
xcodebuild -project PinNote.xcodeproj -scheme PinNote \
  -destination 'platform=macOS' build

# 运行单元测试
xcodebuild -project PinNote.xcodeproj -scheme PinNote \
  -destination 'platform=macOS' test
```

也可以直接打开 `PinNote.xcodeproj`，选择 `PinNote` scheme 运行。

## 工程结构

```
Sources/PinNote/
├── main.swift                    AppKit 应用入口
├── AppDelegate.swift              应用生命周期与依赖组装
├── Core/                          纯 Swift 业务逻辑（无 UI 依赖，可单测）
│   ├── Note.swift                 便签模型，兼容缺失字段的旧配置
│   ├── NoteStore.swift            JSON 本地持久化
│   ├── PinPolicy.swift            图钉状态切换与窗口层级映射
│   ├── FontSizePolicy.swift       字号范围与步进
│   ├── PasteGuard.swift           粘贴板纯文本白名单
│   └── NoteViewModel.swift        界面状态与持久化桥接
├── AppKitBridge/
│   ├── NoteWindowController.swift 窗口层级、拖动、缩放与位置保存
│   └── PlainTextTextView.swift    拦截附件粘贴与拖拽的 NSTextView
├── Services/LoginItemService.swift 开机自启动封装
└── UI/
    ├── NoteView.swift             SwiftUI 主界面
    └── PlainTextEditor.swift      NSTextView 的 SwiftUI 桥接

Sources/PinNoteTests/               XCTest 单元测试
```

## TDD 开发流程

业务模块采用「红灯 → 绿灯 → 提交」的节奏开发：

1. 先在 `Sources/PinNoteTests/` 编写失败用例；
2. 实现 `Core/` 中对应模块使测试通过；
3. 每个阶段分别提交 git 记录。

当前测试用例覆盖：配置存取与损坏回退、缺省字段兼容、图钉状态切换与层级映射、字号边界与步进、粘贴板类型白名单与附件占位符清理。

## 说明

- 开机自启动要求应用以正式 `.app` 形式安装（建议放入「应用程序」目录）；从 DerivedData 直接运行的未签名调试版本可能返回 `notFound`，属于系统限制而非功能缺陷。
- 便签数据保存在当前用户目录，不上传网络。
