import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

// 生成 PinNote 的 macOS 应用图标：暖黄便签 + 蓝色图钉 + 三条文字线。
// 图形尺寸遵循 macOS 应用图标模板（1024 画布中内容占 824），保证在 Dock 中
// 与系统图标及其他应用视觉大小一致。
// 用法：swift Scripts/generate_icon.swift
// 产物：Resources/PinNoteRoundIcon.icns（同时保留临时 PinNote.iconset 便于检查单张 PNG）。

let repoRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()   // Scripts
    .deletingLastPathComponent()   // 仓库根目录

// macOS 应用图标模板（1024 画布）：
//   - 内容图形只占 824×824（约 80.5%），四周各留约 100px 空白；
//   - 圆角为圆弧，半径约为图形边长的 21.6%。
// 系统自带图标（备忘录、日历、设置等）与主流第三方图标都遵循该比例，
// 满幅绘制会让图标在 Dock 中明显比相邻应用大出一圈。
let masterSize = 1024
let contentSize = 824
let contentInset = (masterSize - contentSize) / 2
let cornerRadiusRatio = 0.216

// 绘图比例坐标基准：内容图形边长。
let canvas = CGFloat(contentSize)

func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    // 参数使用左上角为原点的比例坐标，转换为 CoreGraphics 的左下角坐标系。
    CGRect(x: x * canvas, y: canvas - (y + h) * canvas, width: w * canvas, height: h * canvas)
}

func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
    CGPoint(x: x * canvas, y: canvas - y * canvas)
}

func roundedPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(
        roundedRect: rect,
        cornerWidth: radius * canvas,
        cornerHeight: radius * canvas,
        transform: nil
    )
}

func renderArtwork() -> CGImage {
    let space = CGColorSpaceCreateDeviceRGB()
    guard let context = CGContext(
        data: nil,
        width: contentSize,
        height: contentSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("无法创建绘图上下文")
    }

    // 1. 圆角方形底与暖黄渐变。四角保持透明，让 macOS 在 Dock 中显示系统圆角形状。
    context.saveGState()
    context.addPath(
        roundedPath(CGRect(x: 0, y: 0, width: canvas, height: canvas), radius: cornerRadiusRatio)
    )
    context.clip()
    context.setFillColor(CGColor(red: 1.00, green: 0.93, blue: 0.62, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: canvas, height: canvas))
    let colors = [
        CGColor(red: 1.00, green: 0.96, blue: 0.73, alpha: 1),
        CGColor(red: 1.00, green: 0.83, blue: 0.28, alpha: 1),
    ] as CFArray
    let gradient = CGGradient(
        colorsSpace: space,
        colors: colors,
        locations: [0.0, 1.0]
    )!
    context.drawLinearGradient(
        gradient,
        start: point(0.18, 0.02),
        end: point(0.84, 0.98),
        options: []
    )
    context.restoreGState()

    // 2. 中央便签纸，带轻微阴影和右下折角。
    let noteFrame = rect(0.17, 0.16, 0.66, 0.65)
    context.saveGState()
    context.setShadow(
        offset: CGSize(width: 0, height: -canvas * 0.018),
        blur: canvas * 0.028,
        color: CGColor(red: 0.35, green: 0.26, blue: 0.05, alpha: 0.22)
    )
    context.addPath(roundedPath(noteFrame, radius: 0.045))
    context.setFillColor(CGColor(red: 1.0, green: 0.99, blue: 0.92, alpha: 1))
    context.fillPath()
    context.restoreGState()

    let fold = canvas * 0.075
    let foldPath = CGMutablePath()
    foldPath.move(to: CGPoint(x: noteFrame.maxX - fold, y: noteFrame.minY))
    foldPath.addLine(to: CGPoint(x: noteFrame.maxX, y: noteFrame.minY))
    foldPath.addLine(to: CGPoint(x: noteFrame.maxX, y: noteFrame.minY + fold))
    foldPath.closeSubpath()
    context.addPath(foldPath)
    context.setFillColor(CGColor(red: 1.0, green: 0.87, blue: 0.42, alpha: 1))
    context.fillPath()

    // 3. 蓝色图钉：针身 + 钉帽 + 高光。
    context.setStrokeColor(CGColor(red: 0.45, green: 0.48, blue: 0.52, alpha: 1))
    context.setLineWidth(canvas * 0.022)
    context.setLineCap(.round)
    context.move(to: point(0.50, 0.35))
    context.addLine(to: point(0.50, 0.535))
    context.strokePath()

    let headCenter = point(0.50, 0.315)
    let headRadius = canvas * 0.083
    context.addArc(center: headCenter, radius: headRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    context.setFillColor(CGColor(red: 0.10, green: 0.48, blue: 0.95, alpha: 1))
    context.fillPath()

    context.addArc(
        center: CGPoint(x: headCenter.x - headRadius * 0.28, y: headCenter.y + headRadius * 0.30),
        radius: headRadius * 0.26,
        startAngle: 0,
        endAngle: .pi * 2,
        clockwise: false
    )
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.45))
    context.fillPath()

    // 4. 三条文字线，长度递减，暗示可输入文本。
    let lineColor = CGColor(red: 0.55, green: 0.57, blue: 0.60, alpha: 0.55)
    for (index, width) in [0.42, 0.34, 0.25].enumerated() {
        let y = CGFloat(0.61 + Double(index) * 0.075)
        let lineRect = rect(0.50 - width / 2, y, width, 0.022)
        context.addPath(roundedPath(lineRect, radius: 0.011))
        context.setFillColor(lineColor)
        context.fillPath()
    }

    return context.makeImage()!
}

/// 把内容图形按 macOS 图标模板留白后合成到 1024×1024 主画布。
func renderMaster() -> CGImage {
    let artwork = renderArtwork()
    let space = CGColorSpaceCreateDeviceRGB()
    guard let context = CGContext(
        data: nil,
        width: masterSize,
        height: masterSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("无法创建绘图上下文")
    }
    context.interpolationQuality = .high
    context.draw(
        artwork,
        in: CGRect(
            x: contentInset,
            y: contentInset,
            width: contentSize,
            height: contentSize
        )
    )
    return context.makeImage()!
}

func downscale(_ image: CGImage, to pixels: Int) -> CGImage {
    let context = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    return context.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) {
    guard let destination = CGImageDestinationCreateWithURL(
        url as CFURL,
        UTType.png.identifier as CFString,
        1,
        nil
    ) else {
        fatalError("无法创建 PNG 输出：\(url.path)")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        fatalError("PNG 写入失败：\(url.path)")
    }
}

func writeText(_ text: String, to url: URL) {
    try? text.write(to: url, atomically: true, encoding: .utf8)
}

/// 把 iconset 文件名映射为 asset catalog 需要的「尺寸 + 倍率」。
func assetIconSize(for name: String) -> (size: String, scale: String) {
    switch name {
    case "icon_16x16.png": return ("16x16", "1x")
    case "icon_16x16@2x.png": return ("16x16", "2x")
    case "icon_32x32.png": return ("32x32", "1x")
    case "icon_32x32@2x.png": return ("32x32", "2x")
    case "icon_128x128.png": return ("128x128", "1x")
    case "icon_128x128@2x.png": return ("128x128", "2x")
    case "icon_256x256.png": return ("256x256", "1x")
    case "icon_256x256@2x.png": return ("256x256", "2x")
    case "icon_512x512.png": return ("512x512", "1x")
    default: return ("512x512", "2x")
    }
}

let master = renderMaster()
let iconset = repoRoot.appendingPathComponent("PinNote.iconset", isDirectory: true)
try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
writePNG(master, to: iconset.appendingPathComponent("master.png"))

let entries: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

// 1. 写入 asset catalog 里的 AppIcon 集合。
// 只有走 asset catalog（Info.plist 的 CFBundleIconName）这条「现代图标」通道，
// macOS 才会按图标模板原样渲染；否则系统会把图形放大到铺满图标框，
// 导致 Dock 里的图标比相邻应用明显偏大。
let assetCatalog = repoRoot.appendingPathComponent("Sources/PinNote/Assets.xcassets", isDirectory: true)
let appIconSet = assetCatalog.appendingPathComponent("AppIcon.appiconset", isDirectory: true)
try? FileManager.default.createDirectory(at: appIconSet, withIntermediateDirectories: true)
writeText(
    """
    {
      "info" : {
        "author" : "xcode",
        "version" : 1
      }
    }

    """,
    to: assetCatalog.appendingPathComponent("Contents.json")
)

var iconEntries: [String] = []
for (name, _) in entries {
    let (size, scale) = assetIconSize(for: name)
    iconEntries.append(
        """
        {
          "filename" : "\(name)",
          "idiom" : "mac",
          "scale" : "\(scale)",
          "size" : "\(size)"
        }
        """
    )
}
writeText(
    """
    {
      "images" : [
    \(iconEntries.joined(separator: ",\n"))  ],
      "info" : {
        "author" : "xcode",
        "version" : 1
      }
    }

    """,
    to: appIconSet.appendingPathComponent("Contents.json")
)

for (name, pixels) in entries {
    let image = downscale(master, to: pixels)
    writePNG(image, to: iconset.appendingPathComponent(name))
    writePNG(image, to: appIconSet.appendingPathComponent(name))
}

// 2. 同时产出 .icns，作为 asset catalog 缺失时的兜底。
let resources = repoRoot.appendingPathComponent("Resources", isDirectory: true)
try? FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
let icns = resources.appendingPathComponent("PinNoteRoundIcon.icns")
try? FileManager.default.removeItem(at: icns)

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
try process.run()
process.waitUntilExit()
guard process.terminationStatus == 0 else {
    fatalError("iconutil 生成失败")
}
print("已生成 \(icns.path)")
print("已生成 \(appIconSet.path)")
