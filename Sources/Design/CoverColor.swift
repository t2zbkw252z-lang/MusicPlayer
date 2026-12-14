import SwiftUI
import UIKit

/// 封面主色提取：先降采样到 24×24 再按饱和度加权平均，
/// 黑白/灰封面返回 nil（调用方回退主题树莓红）。结果按 URL 缓存。
@MainActor
enum CoverColor {
    private static var cache: [String: Color?] = [:]

    static func color(for url: URL) async -> Color? {
        let key = url.absoluteString
        if let cached = cache[key] { return cached }
        var result: Color?
        if let image = await ArtworkCache.image(for: url) {
            result = extract(from: image)
        }
        cache[key] = .some(result)
        return result
    }

    private static func extract(from image: UIImage) -> Color? {
        let side = 24
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let small = renderer.image { _ in
            image.draw(in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        guard let cgImage = small.cgImage else { return nil }

        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let context = CGContext(
            data: &pixels,
            width: side, height: side,
            bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))

        var rSum = 0.0, gSum = 0.0, bSum = 0.0, wSum = 0.0
        var satSum = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]) / 255
            let g = Double(pixels[i + 1]) / 255
            let b = Double(pixels[i + 2]) / 255
            let maxC = max(r, g, b)
            let minC = min(r, g, b)
            let saturation = maxC == 0 ? 0 : (maxC - minC) / maxC
            satSum += saturation
            // 饱和像素权重高，让主色偏向封面的标志色而不是灰底
            let w = 0.25 + saturation * saturation * 2
            rSum += r * w; gSum += g * w; bSum += b * w; wSum += w
        }
        guard wSum > 0 else { return nil }
        let avgSaturation = satSum / Double(side * side)
        if avgSaturation < 0.08 { return nil } // 近黑白封面不染色

        let uiColor = UIColor(
            red: CGFloat(rSum / wSum),
            green: CGFloat(gSum / wSum),
            blue: CGFloat(bSum / wSum),
            alpha: 1
        )
        // 钳制饱和/明度：光晕要看得见，但不能荧光
        var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
        uiColor.getHue(&h, saturation: &s, brightness: &v, alpha: &a)
        let clamped = UIColor(
            hue: h,
            saturation: min(0.85, max(0.35, s)),
            brightness: min(0.82, max(0.45, v)),
            alpha: 1
        )
        return Color(uiColor: clamped)
    }
}

// MARK: - 澄澈丝绸背景（播放页 / 歌词页固定浅色，不随外观设置变）

/// 丝绸背景上的固定深色文字/控件色：背景永远明亮透亮，
/// 不能用会随深色模式翻白的 Theme.ink。
enum Silk {
    static let ink = Color(red: 0.086, green: 0.102, blue: 0.125)   // #161A20
    static let ink2 = Color(red: 0.290, green: 0.333, blue: 0.400)  // #4A5566
    static let ink3 = Color(red: 0.486, green: 0.541, blue: 0.612)  // #7C8A9C
    static let chip = Color.white.opacity(0.5)
    static let chipStroke = Color.white.opacity(0.85)
    static let track = Color(red: 0.118, green: 0.176, blue: 0.275).opacity(0.2)

    static func hex(_ rgb: UInt) -> Color {
        Color(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }
}

/// 浅蓝白丝绸光泽：对角渐变 + 白/浅蓝径向高光，像光在丝绸上流动；
/// 封面主色只做极淡色晕（tint），整体永远明亮澄澈，不暗不灰。
/// 开「降低透明度」时只留基础渐变。
struct SilkBackground: View {
    var tint: Color? = nil

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Silk.hex(0xDFEEFC), Silk.hex(0xAECDF6), Silk.hex(0xEEF6FF),
                         Silk.hex(0x9DC0F2), Silk.hex(0xE6F1FD)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if !reduceTransparency {
                RadialGradient(
                    colors: [Color.white.opacity(0.95), .clear],
                    center: UnitPoint(x: 0.14, y: 0.04),
                    startRadius: 0, endRadius: 430
                )
                RadialGradient(
                    colors: [Silk.hex(0x5090EB).opacity(0.5), .clear],
                    center: UnitPoint(x: 0.92, y: 0.24),
                    startRadius: 0, endRadius: 400
                )
                RadialGradient(
                    colors: [Color.white.opacity(0.9), .clear],
                    center: UnitPoint(x: 0.22, y: 0.9),
                    startRadius: 0, endRadius: 460
                )
                RadialGradient(
                    colors: [Silk.hex(0x6EA5F5).opacity(0.45), .clear],
                    center: UnitPoint(x: 0.85, y: 0.8),
                    startRadius: 0, endRadius: 380
                )
                // 两道斜向丝绸高光带：光泽在布面上流动的斜纹
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.30),
                        .init(color: Color.white.opacity(0.5), location: 0.45),
                        .init(color: .clear, location: 0.58),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.62),
                        .init(color: Silk.hex(0x78AFFA).opacity(0.32), location: 0.76),
                        .init(color: .clear, location: 0.88),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                if let tint {
                    RadialGradient(
                        colors: [tint.opacity(0.16), .clear],
                        center: UnitPoint(x: 0.82, y: 0.62),
                        startRadius: 0, endRadius: 420
                    )
                }
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.7), value: tint)
    }
}

// MARK: - 封面内存缓存（AsyncImage 无缓存，滚动/切页反复下载）

@MainActor
enum ArtworkCache {
    private static let cache = NSCache<NSURL, UIImage>()

    static func image(for url: URL) async -> UIImage? {
        if let hit = cache.object(forKey: url as NSURL) { return hit }
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let image = UIImage(data: data) else { return nil }
        cache.setObject(image, forKey: url as NSURL)
        return image
    }
}

/// 带内存缓存的封面图，接口与原 AsyncImage 用法一致（scaledToFill）。
struct CachedArtworkImage<Placeholder: View>: View {
    let url: URL
    @ViewBuilder var placeholder: () -> Placeholder

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            image = await ArtworkCache.image(for: url)
        }
    }
}
