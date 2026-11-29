# PinNote

<p align="center">
  <img src="docs/images/icon.png" width="96" alt="PinNote 应用图标">
</p>

<p align="center">
  一个 macOS 原生便签应用：轻量、无干扰、需要时随手置顶。<br>
  单窗口、纯本地存储，没有账号、没有网络请求、没有多余按钮。
</p>

<p align="center">
  <a href="#界面">界面</a> ·
  <a href="#功能">功能</a> ·
  <a href="#构建与运行">构建</a> ·
  <a href="#工程结构">工程结构</a> ·
  <a href="#开发约定">开发约定</a>
</p>

---

## 界面

| 主界面 | 右键菜单 | 系统调色盘 |
| :---: | :---: | :---: |
| <img src="docs/images/window.png" width="280" alt="便签主界面"> | <img src="docs/images/context-menu.png" width="280" alt="右键格式菜单"> | <img src="docs/images/color-palette.png" width="200" alt="系统调色盘"> |

- **主界面**：标题栏中央是置顶图钉，右上角是设置入口，底部是字号调节与背景色。
- **右键菜单**：加粗、文字颜色，以及系统标准的拷贝、粘贴、全选。
- **系统调色盘**：在「文字颜色 → 调色盘…」里可以取任意颜色，选中的颜色会写回正文。

## 功能

### 置顶与窗口

- 标题栏中与红黄绿按钮同一排、水平居中的图钉一键切换置顶：点击后窗口层级变为 `floating`，浮在所有普通应用窗口之上，但不遮挡菜单栏与系统弹窗；再次点击恢复普通层级。
- 窗口位置与尺寸实时保存；重新启动时若保存的位置已不在任何屏幕可见范围内（例如外接显示器被拔掉、分辨率变化），便签会自动移回当前屏幕。
- 最小化时不会把 Dock 上的迷你位置写回配置；窗口关闭与应用退出前都会立即落盘，不会丢位置。

### 文本

- 纯文本输入，粘贴与拖拽只接受纯文本：图片、文件、富文本等附件一律拒绝。
- 正文支持 `Cmd+C` 复制与 `Cmd+V` 粘贴标准快捷键，作用与右键菜单中的拷贝、粘贴一致。
- 右键可选「加粗」与「文字颜色」（黑、红、蓝、绿、橙、紫，以及「调色盘…」自定义任意颜色）；右键点在选区内作用于选区，否则只作用于所点的词，点击正文外空白处不修改任何文字。
- 字号 12–48、步进 2，调节时保留已有文字的粗体与颜色。
- 底部 `A-` / `A+` 的作用范围：**选中文字时只调整选区**，没有选区时调整全文；放大/缩小以选中文字自身的字号为基准，选中一段大字时放大不会反而变小。
- 正文放在滚动视图里，窗口缩得很小时长内容依然可以滚动查看与编辑。
- 格式以 RTF 随文本一起持久化，重新打开仍是原来的排版。

### 外观

- 底部五色色块切换便签背景色（黄、粉、蓝、绿、灰），背景始终不透明，标题栏、正文与工具栏同色。
- 图钉、齿轮与 `A-` / `A+` 使用固定的高对比深色（置顶为固定蓝色），不随系统深浅模式变浅，因此在每种背景色下都清晰可辨。

### 开机自启动

- 右上角齿轮菜单提供「开机自启动」开关，基于 macOS 13+ 的 `SMAppService`，不需要额外的 helper 程序。
- 开关状态跟随系统真实状态刷新；等待用户在系统设置中批准时会给出提示，设置失败会弹窗说明原因。

### 数据与隐私

- 所有内容只保存在本机 `~/Library/Application Support/PinNote/note.json`，**不联网、不上传、无任何统计**。
- 配置文件损坏时先备份成同目录的 `note.json.corrupted` 再回退默认值，原内容不会被覆盖丢失。

## 构建与运行

### 构建环境

| 项目 | 版本 |
| :--- | :--- |
| 操作系统 | macOS 26.7.1（Build 25G241） |
| 开发工具 | Xcode 27.2（Build 27B52） |
| 编译器 | Apple Swift 6.4.2（swiftlang-6.4.2.1.9 / clang 2100.4.1.1） |
| 目标架构 | Apple Silicon（arm64） |
| Swift 语言版本 | 5.0（工程设置 `SWIFT_VERSION`） |
| 最低部署目标 | macOS 13.0（`MACOSX_DEPLOYMENT_TARGET`） |
| 签名 | 默认关闭；发布版本建议 ad-hoc 签名（`CODE_SIGN_IDENTITY="-"`） |

运行环境要求 macOS 13 及以上、Xcode 15 及以上即可。

### 在 Xcode 中运行

1. 打开 `PinNote.xcodeproj`。
2. 选择 `PinNote` scheme 与 `My Mac`。
3. `Cmd+B` 构建，`Cmd+R` 运行。

适合开发调试。构建产物位于 DerivedData，不建议用这种方式配置开机自启动。

### 构建可安装的 Release 版本

项目默认关闭代码签名（`CODE_SIGNING_ALLOWED = NO`）。为了让系统登录项工作稳定，推荐构建时使用 ad-hoc 签名；已配置 Apple 开发者账号的，也可以在 Xcode 中为 `PinNote` target 设置 Signing Team。

```bash
xcodebuild -project PinNote.xcodeproj -scheme PinNote \
  -configuration Release \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=YES \
  CODE_SIGN_IDENTITY="-" \
  build
```

产物位于 `build/Build/Products/Release/PinNote.app`，安装到「应用程序」目录：

```bash
# 先退出正在运行的 PinNote
osascript -e 'quit app "PinNote"' 2>/dev/null || true

# 覆盖安装
rm -rf "/Applications/PinNote.app"
ditto "build/Build/Products/Release/PinNote.app" "/Applications/PinNote.app"

# 确认签名有效
codesign --verify --verbose=2 "/Applications/PinNote.app"

# 启动
open "/Applications/PinNote.app"
```

提示权限不足时，在 `rm` 和 `ditto` 前加 `sudo`。如果构建时没有带签名参数，也可以在安装后补签：

```bash
codesign --force --sign - "/Applications/PinNote.app"
```

### 运行单元测试

```bash
xcodebuild -project PinNote.xcodeproj -scheme PinNote \
  -destination 'platform=macOS' test
```

## 开机自启动

### 推荐步骤

1. 构建 Release 版本并安装到 `/Applications`（见上一节）。
2. 从 `/Applications/PinNote.app` 启动一次。
3. 点击右上角齿轮，打开「开机自启动」。
4. 首次启用后 macOS 可能要求在系统设置中确认：在系统设置的登录项列表中找到 `PinNote`，打开其开关。
5. 重启或注销后验证是否自动启动。

也可以在系统设置的登录项列表中手动添加 `/Applications/PinNote.app`。关闭则反过来操作：应用内关闭开关，或在列表中选中 `PinNote` 点击 `-` 移除。

### 常见问题

- 开关自动弹回或没有效果：确认应用位于 `/Applications`、旧实例已退出，并且应用至少做过 ad-hoc 签名，再到系统设置的登录项列表中批准。
- 从 Xcode 直接运行：产物位于 DerivedData，路径会随构建变化，系统登录项可能无法稳定注册。配置开机自启动时请使用安装到 `/Applications` 的 Release 版本。
- 重新构建并替换应用后：ad-hoc 签名会变化，可能需要在系统设置中重新确认，或重新打开应用内开关。
- 登录项列表中出现多个 `PinNote`：删除旧条目，只保留 `/Applications/PinNote.app`。
- 需要查看错误日志：在终端运行 `/Applications/PinNote.app/Contents/MacOS/PinNote`，或打开「控制台」应用并按 `PinNote` 过滤。

## 应用图标

图标由脚本生成，同时产出 asset catalog 与 `.icns` 兜底：

```bash
swift Scripts/generate_icon.swift
```

macOS 应用图标模板要求 1024 画布中内容图形只占 824（80.5%），四周留约 100px 空白，圆角半径约为图形边长的 21.6%。系统自带图标与主流第三方图标都遵循该比例，铺满画布会让图标在 Dock 中明显偏大。

另外，若 App 包上残留 `com.apple.FinderInfo` 扩展属性（例如曾用 `NSWorkspace.setIcon` 写入过自定义图标），系统会把图标当作「用户自定义图标」按满幅渲染，同样导致 Dock 中偏大。安装或更新构建产物后检查并清除：

```bash
xattr -l "/Applications/PinNote.app" | grep FinderInfo
xattr -d com.apple.FinderInfo "/Applications/PinNote.app"
```

若 Dock 仍显示旧图标，重启 Dock 即可刷新：`killall Dock`。

## 工程结构

```
PinNote/
├── PinNote.xcodeproj/            Xcode 工程
├── Scripts/
│   └── generate_icon.swift        图标生成脚本
├── Resources/
│   └── PinNoteRoundIcon.icns      .icns 兜底图标
├── Sources/
│   ├── PinNote/
│   │   ├── main.swift                    AppKit 应用入口
│   │   ├── AppDelegate.swift              应用生命周期与依赖组装
│   │   ├── Info.plist                    Bundle 配置
│   │   ├── Assets.xcassets/               应用图标（AppIcon.appiconset）
│   │   ├── Core/                          纯 Swift 业务逻辑（无 UI 依赖，可单测）
│   │   │   ├── Note.swift                 便签模型，兼容缺失字段的旧配置
│   │   │   ├── NoteStore.swift            JSON 本地持久化，损坏文件先备份
│   │   │   ├── PinPolicy.swift            图钉状态切换与窗口层级映射
│   │   │   ├── FontSizePolicy.swift       字号范围与步进
│   │   │   ├── FontSizeApplying.swift     字号调节的执行者（选区或全文）
│   │   │   ├── PasteGuard.swift           粘贴板纯文本白名单
│   │   │   ├── WindowPlacement.swift      窗口位置收敛到可见屏幕
│   │   │   └── NoteViewModel.swift        界面状态与持久化桥接
│   │   ├── AppKitBridge/
│   │   │   ├── NoteWindowController.swift 标题栏图钉、窗口层级、拖动、缩放与位置保存
│   │   │   └── PlainTextTextView.swift    附件拦截、右键格式菜单与 RTF 序列化
│   │   ├── Services/
│   │   │   └── LoginItemService.swift     开机自启动封装
│   │   └── UI/
│   │       ├── NoteView.swift             SwiftUI 主界面
│   │       └── PlainTextEditor.swift      NSTextView 的 SwiftUI 桥接
│   └── PinNoteTests/               XCTest 单元测试
└── docs/images/                    README 配图
```

## 开发约定

业务逻辑集中在 `Core/`，不依赖任何 UI 框架，可以直接单元测试；界面层只负责把状态翻译成界面。

采用「红灯 → 绿灯 → 提交」的节奏：

1. 先在 `Sources/PinNoteTests/` 编写失败用例；
2. 实现 `Core/` 中对应模块使测试通过；
3. 每个阶段分别提交 git 记录。

当前测试用例覆盖：配置存取、损坏回退与损坏文件备份、缺省字段兼容、图钉状态切换与层级映射、字号边界与步进、粘贴板类型白名单与附件占位符清理、`Cmd+C` 复制选区与 `Cmd+V` 粘贴纯文本、便签控件配色在五种背景下的对比度与深浅模式稳定性、富文本 RTF 往返、右键格式动作生成的粗体与颜色、右键按点击位置定位作用范围、调色盘会话锁定与范围越界校验、无作用范围时调色盘只改默认颜色、字号变化保留粗体与颜色、正文滚动装配与长文本撑高、窗口位置收敛到可见屏幕、字号调节只作用于选区与放大基准取当前字号。

## 说明

- 便签数据保存在当前用户目录，不上传网络。
- 卸载时先关闭开机自启动并删除 `/Applications/PinNote.app`；如需清除便签数据，再删除 `~/Library/Application Support/PinNote/`。

## 许可证

本项目采用 [MIT 许可证](LICENSE) 开源，版权人写作 PinNote contributors。
