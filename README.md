# PinNote

一个 macOS 原生便签应用：不透明背景、单个便签、图钉一键置顶，文本与外观设置自动本地持久化。

## 功能

- 便签默认以普通窗口显示；标题栏中与红黄绿按钮同一排、水平居中的图钉可切换置顶：点击后窗口层级变为 `floating`（位于所有普通应用窗口之上，不遮挡菜单栏与系统弹窗），再次点击恢复普通层级。
- 可输入文字，正文从顶部开始排布；正文放在滚动视图里，窗口缩得很小时长文本依然可以滚动查看与编辑；底部 `A-` / `A+` 调节字号（默认 14，范围 12–48，步进 2），调节时保留已有粗体与文字颜色。
- 在正文上右键可选择「加粗」和「文字颜色」（黑、红、蓝、绿、橙、紫，以及末尾「调色盘…」自定义任意颜色）；右键点在选区内时作用于选区，否则只作用于所点的词，点击正文外空白处不修改文字。格式以 RTF 随便签一起持久化。
- 调色盘打开期间正文暂时锁定，不可点击、选择、输入、粘贴或拖入；必须先关闭调色盘才能继续操作，避免调色盘与右键菜单的改色范围互相覆盖。
- 底部五色色块切换便签背景色（黄、粉、蓝、绿、灰），背景始终不透明且标题栏、正文、工具栏同色。
- 粘贴板仅放行纯文本：图片、文件、富文本等附件无法粘贴或拖入便签；右键格式菜单不会引入附件。
- 窗口可拖动、可调整大小；文本内容、字号、颜色、置顶状态与窗口位置尺寸实时保存到 `~/Library/Application Support/PinNote/note.json`。恢复时若保存的位置已不在任何屏幕可见范围内（例如外接显示器被拔掉），便签会自动移回当前屏幕；最小化不会把迷你位置写回配置。
- 右上角齿轮菜单提供「开机自启动」开关（基于 macOS 13+ 的 `SMAppService`）：开关状态跟随系统真实状态刷新，待用户批准时会给出提示，设置失败会弹窗说明原因。

## 构建与运行

环境：macOS 13 及以上、Xcode 15 及以上（本项目在 macOS 26.7 / Xcode 27.2 下验证）。

### 在 Xcode 中开发运行

1. 双击打开 `PinNote.xcodeproj`。
2. 选择 `PinNote` scheme 和 `My Mac`。
3. 按 `Cmd+B` 构建，按 `Cmd+R` 运行。

这种方式适合开发调试，构建产物位于 DerivedData，不建议用来配置开机自启动。

### 构建可安装的 Release 应用

项目默认关闭了代码签名（`CODE_SIGNING_ALLOWED = NO`）。为了让系统登录项（`SMAppService`）稳定工作，推荐在构建时使用 ad-hoc 签名。如果本机已配置 Apple 开发者账号，也可以在 Xcode 中为 `PinNote` target 配置 Signing Team 后再构建。

```bash
xcodebuild -project PinNote.xcodeproj -scheme PinNote \
  -configuration Release \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=YES \
  CODE_SIGN_IDENTITY="-" \
  build
```

构建产物位于：

```text
build/Build/Products/Release/PinNote.app
```

安装到「应用程序」目录：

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

如果提示权限不足，请在 `rm` 和 `ditto` 命令前加 `sudo`。

如果使用了不带签名参数的 `xcodebuild`，可以在安装后补签：

```bash
codesign --force --sign - "/Applications/PinNote.app"
codesign --verify --verbose=2 "/Applications/PinNote.app"
```

### 运行单元测试

```bash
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

## 开机自启动

应用右上角齿轮菜单提供「开机自启动」开关，底层使用 macOS 13+ 的 `SMAppService.mainApp`，不需要额外的 helper app。首次注册时系统可能返回“需要批准”状态，因此在系统设置中手动确认属于正常流程。

### 推荐步骤

1. 按上一节构建 Release 版本，并使用 ad-hoc 签名。
2. 将 `PinNote.app` 放到 `/Applications`，不要直接从 DerivedData 或项目内的 `build/` 目录启用。
3. 从 `/Applications/PinNote.app` 启动一次。
4. 点击右上角齿轮，打开「开机自启动」。
5. 第一次启用后，macOS 可能要求在系统设置中手动批准：
   - macOS 13–14：系统设置 > 通用 > 登录项 > 登录时打开
   - macOS 15 及以上：系统设置 > 通用 > 登录项与扩展 > 登录时打开

   在列表中找到 `PinNote`，将其开关打开。
6. 重启或注销后验证是否自动启动。

### 在系统设置中手动添加

如果应用内开关没有生效，可以直接通过系统设置添加：

1. 打开系统设置 > 通用 > 登录项与扩展（macOS 13–14 为「登录项」）。
2. 在「登录时打开」区域点击 `+`。
3. 选择 `/Applications/PinNote.app`。
4. 确认 `PinNote` 的开关处于打开状态。

关闭开机自启动可以任选一种方式：

- 在应用内关闭齿轮菜单中的「开机自启动」开关；
- 在系统设置登录项列表中选择 `PinNote`，点击 `-` 移除。

### 常见问题

- 开关自动弹回或没有效果：确认应用位于 `/Applications`、旧实例已退出，并且应用至少做过 ad-hoc 签名；然后到系统设置的登录项列表中批准。
- 从 Xcode 直接运行：产物位于 DerivedData，路径会随构建变化，系统登录项可能无法稳定注册。配置开机自启动时请使用安装到 `/Applications` 的 Release 版本。
- 重新构建并替换应用后：ad-hoc 签名会变化，可能需要在系统设置中重新确认，或重新打开应用内开关。
- 登录项列表中出现多个 `PinNote`：删除旧条目，只保留 `/Applications/PinNote.app`。
- 便签内容丢失或变空：配置文件损坏时不会被直接丢弃，会先备份到同目录的 `note.json.corrupted`，可手工改名后放回 `note.json` 恢复。
- 便签开到了屏幕外找不到：恢复位置时会把窗口移回当前屏幕；若旧位置仍在某个显示器上（例如外接屏）则会保留。
- 需要查看错误日志：在终端运行 `/Applications/PinNote.app/Contents/MacOS/PinNote`，或打开「控制台」应用并按 `PinNote` 过滤。

## 工程结构

```
Sources/PinNote/
├── main.swift                    AppKit 应用入口
├── AppDelegate.swift              应用生命周期与依赖组装
├── Assets.xcassets/               应用图标（AppIcon.appiconset）
├── Core/                          纯 Swift 业务逻辑（无 UI 依赖，可单测）
│   ├── Note.swift                 便签模型，兼容缺失字段的旧配置
│   ├── NoteStore.swift            JSON 本地持久化，损坏文件会先备份
│   ├── PinPolicy.swift            图钉状态切换与窗口层级映射
│   ├── FontSizePolicy.swift       字号范围与步进
│   ├── PasteGuard.swift           粘贴板纯文本白名单
│   ├── WindowPlacement.swift      窗口位置收敛到可见屏幕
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

当前测试用例覆盖：配置存取与损坏回退与损坏文件备份、缺省字段兼容、图钉状态切换与层级映射、字号边界与步进、粘贴板类型白名单与附件占位符清理、富文本 RTF 往返、右键格式动作生成的粗体与颜色、右键按点击位置定位作用范围、调色盘会话锁定与范围越界校验、无作用范围时调色盘只改默认颜色、字号变化保留粗体与颜色、正文滚动装配与长文本撑高、窗口位置收敛到可见屏幕。

## 说明

- 开机自启动依赖应用安装位置和代码签名，具体要求与排查步骤见上文「开机自启动」。
- 便签数据保存在当前用户目录，不上传网络。
- 卸载时先关闭开机自启动并删除 `/Applications/PinNote.app`；如需清除便签数据，再删除 `~/Library/Application Support/PinNote/`。
