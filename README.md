# PinNote

一个 macOS 原生便签应用：不透明背景、单个便签、图钉一键置顶，文本与外观设置自动本地持久化。

## 功能

- 便签默认以普通窗口显示；标题栏中与红黄绿按钮同一排、水平居中的图钉可切换置顶：点击后窗口层级变为 `floating`（位于所有普通应用窗口之上，不遮挡菜单栏与系统弹窗），再次点击恢复普通层级。
- 可输入文字，正文从顶部开始排布；底部 `A-` / `A+` 调节字号（默认 14，范围 12–48，步进 2），调节时保留已有粗体与文字颜色。
- 在正文上右键可选择「加粗」和「文字颜色」（黑、红、蓝、绿、橙、紫，以及末尾「调色盘…」自定义任意颜色）；未选中文字时作用于全文，选中文字时只作用于选区。格式以 RTF 随便签一起持久化。
- 底部五色色块切换便签背景色（黄、粉、蓝、绿、灰），背景始终不透明且标题栏、正文、工具栏同色。
- 粘贴板仅放行纯文本：图片、文件、富文本等附件无法粘贴或拖入便签；右键格式菜单不会引入附件。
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

## 应用图标

图标由脚本生成，产物有三处：

```text
Sources/PinNote/Assets.xcassets/AppIcon.appiconset/   # asset catalog，现代图标入口
Resources/PinNoteRoundIcon.icns                        # .icns 兜底
PinNote.iconset/                                       # 临时中间产物（不入库）
```

重新生成：

```bash
swift Scripts/generate_icon.swift
```

### 图标尺寸必须遵循 macOS 模板

macOS 应用图标模板规定：1024 画布中，内容图形只占 824（80.5%），四周留约 100px 空白，
圆角半径约为图形边长的 21.6%。系统自带图标（备忘录、日历、设置等）都遵循该比例。

脚本已按模板绘制。若把图形铺满整张画布，图标在 Dock 中会比相邻应用明显大出一圈。

### 清除遗留的自定义图标标记

用 `NSWorkspace.setIcon` 之类的方式给 App 包塞过自定义图标后，系统会在 App 包上留下
`com.apple.FinderInfo` 扩展属性。只要这个属性还在，系统就会把图标当成「用户自定义图标」，
按满幅渲染，忽略模板留白——表现就是 Dock 里的图标比别的应用大很多。

安装或更新构建产物后检查并清除：

```bash
xattr -l "/Applications/PinNote.app" | grep FinderInfo
xattr -d com.apple.FinderInfo "/Applications/PinNote.app"
```

清除后如果 Dock 仍显示旧图标，重启 Dock 即可刷新：

```bash
killall Dock
```


也可以直接打开 `PinNote.xcodeproj`，选择 `PinNote` scheme 运行。

## 工程结构

```
Sources/PinNote/
├── main.swift                    AppKit 应用入口
├── AppDelegate.swift              应用生命周期与依赖组装
├── Assets.xcassets/               应用图标（AppIcon.appiconset）
├── Core/                          纯 Swift 业务逻辑（无 UI 依赖，可单测）
│   ├── Note.swift                 便签模型，兼容缺失字段的旧配置
│   ├── NoteStore.swift            JSON 本地持久化
│   ├── PinPolicy.swift            图钉状态切换与窗口层级映射
│   ├── FontSizePolicy.swift       字号范围与步进
│   ├── PasteGuard.swift           粘贴板纯文本白名单
│   └── NoteViewModel.swift        界面状态与持久化桥接
├── AppKitBridge/
│   ├── NoteWindowController.swift 标题栏图钉、窗口层级、拖动、缩放与位置保存
│   └── PlainTextTextView.swift    附件拦截、右键格式菜单与 RTF 序列化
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

当前测试用例覆盖：配置存取与损坏回退、缺省字段兼容、图钉状态切换与层级映射、字号边界与步进、粘贴板类型白名单与附件占位符清理、富文本 RTF 往返、右键格式动作生成的粗体与颜色。

## 说明

- 开机自启动要求应用以正式 `.app` 形式安装（建议放入「应用程序」目录）；从 DerivedData 直接运行的未签名调试版本可能返回 `notFound`，属于系统限制而非功能缺陷。
- 便签数据保存在当前用户目录，不上传网络。
