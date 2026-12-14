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

// MARK: - 澄澈丝绸背景（随歌变色、随系统外观变明暗）

/// 丝绸背景上的文字/控件色：动态色，随系统/应用外观自动翻转——
/// 浅色丝绸配深色字，深色丝绸配浅色字，玫红播放键不变。
enum Silk {
    private static func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? dark : light
        })
    }

    static let ink = dynamic(
        light: UIColor(red: 0.086, green: 0.102, blue: 0.125, alpha: 1),  // #161A20
        dark: UIColor(red: 0.960, green: 0.970, blue: 0.990, alpha: 1)
    )
    static let ink2 = dynamic(
        light: UIColor(red: 0.290, green: 0.333, blue: 0.400, alpha: 1),  // #4A5566
        dark: UIColor(red: 0.780, green: 0.820, blue: 0.880, alpha: 1)
    )
    static let ink3 = dynamic(
        light: UIColor(red: 0.486, green: 0.541, blue: 0.612, alpha: 1),  // #7C8A9C
        dark: UIColor(red: 0.580, green: 0.630, blue: 0.700, alpha: 1)
    )
    static let chip = dynamic(
        light: UIColor.white.withAlphaComponent(0.5),
        dark: UIColor.white.withAlphaComponent(0.10)
    )
    static let chipStroke = dynamic(
        light: UIColor.white.withAlphaComponent(0.85),
        dark: UIColor.white.withAlphaComponent(0.20)
    )
    static let track = dynamic(
        light: UIColor(red: 0.118, green: 0.176, blue: 0.275, alpha: 0.2),
        dark: UIColor.white.withAlphaComponent(0.22)
    )
    /// 进度条圆钮：浅色白钮深描边，深色深钮浅描边
    static let knob = dynamic(
        light: .white,
        dark: UIColor(red: 0.110, green: 0.122, blue: 0.149, alpha: 1)
    )

    static func hex(_ rgb: UInt) -> Color {
        Color(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }
}

/// 丝绸光泽背景：色系由封面主色（tint）色相生成，每首歌不同；
/// 高光位置/斜纹走向由歌曲 id 种子确定性变化；切歌平滑过渡。
/// 浅色模式：色相取封面、明度拉高，永远明亮澄澈；
/// 深色模式：同一色相压暗成深色丝绸，仍有光泽。
/// tint 为 nil（黑白封面/提取失败）回退原来的浅蓝丝绸。
/// 开「降低透明度」时只留基础渐变。
struct SilkBackground: View {
    var tint: Color? = nil
    /// 歌曲 id 种子：高光/斜纹走向每首歌略不同
    var seed: String? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var dark: Bool { colorScheme == .dark }

    /// 封面色相/饱和度；无 tint 回退丝绸蓝
    private var hueSat: (h: CGFloat, s: CGFloat) {
        guard let tint else { return (0.585, 0.55) }
        var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
        UIColor(tint).getHue(&h, saturation: &s, brightness: &v, alpha: &a)
        guard s > 0.05 else { return (0.585, 0.55) }
        return (h, s)
    }

    private func tone(_ satScale: CGFloat, _ lightB: CGFloat, _ darkB: CGFloat,
                      hueShift: CGFloat = 0) -> Color {
        let (h, s) = hueSat
        // 饱和度随封面走但钳制：浅色不荧光、深色不灰暗
        let sat = dark
            ? min(0.72, max(0.38, s * satScale))
            : min(0.55, max(0.10, s * satScale))
        var hue = h + hueShift
        if hue > 1 { hue -= 1 }
        if hue < 0 { hue += 1 }
        return Color(hue: hue, saturation: sat, brightness: dark ? darkB : lightB)
    }

    /// 流体层调色板（deep/main/ice/counter）：与丝绸渐变同色系，
    /// 浅色明亮澄澈、深色深色辉光；无 tint 时 hueSat 已回退浅蓝
    private var auroraPalette: [Color] {
        [
            tone(0.9, 0.90, 0.32),
            tone(1.15, 0.84, 0.66),
            dark ? tone(0.45, 1, 0.88) : Color.white,
            tone(0.8, 0.92, 0.45, hueShift: 0.055),
        ]
    }

    /// 五段丝绸渐变：明暗交替出布面起伏
    private var baseColors: [Color] {
        [
            tone(0.34, 0.99, 0.20),
            tone(0.72, 0.96, 0.31),
            tone(0.20, 1.00, 0.16),
            tone(0.85, 0.95, 0.27),
            tone(0.32, 0.99, 0.18),
        ]
    }

    /// 种子派生的 0…1 序列（FNV-1a，同歌恒定）
    private var seedFractions: [CGFloat] {
        var hash: UInt64 = 1469598103934665603
        for byte in (seed ?? "silk").utf8 {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
        }
        return (0..<6).map { i in
            var x = hash &+ UInt64(i) &* 0x9E3779B97F4A7C15
            x ^= x >> 33; x &*= 0xff51afd7ed558ccd; x ^= x >> 33
            return CGFloat(x % 1000) / 1000
        }
    }

    var body: some View {
        let f = seedFractions
        // 高光中心在基准点附近 ±0.12 漂移，斜纹位置 ±0.08
        let glowA = UnitPoint(x: 0.14 + (f[0] - 0.5) * 0.24,
                              y: 0.04 + f[1] * 0.12)
        let glowB = UnitPoint(x: 0.92 - f[2] * 0.20,
                              y: 0.24 + (f[3] - 0.5) * 0.24)
        let band1 = 0.45 + (f[4] - 0.5) * 0.16
        let band2 = 0.76 + (f[5] - 0.5) * 0.14
        let highlight = dark ? tone(0.9, 1, 0.55) : Color.white

        ZStack {
            LinearGradient(
                colors: baseColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if !reduceTransparency {
                // 流体动态层：活的丝绸。颜色随歌、明暗随系统，
                // 不抢触摸；页面不可见/App 非活跃暂停，
                // Reduce Motion 静止一帧（见 FluidAuroraBackground）
                FluidAuroraBackground(
                    palette: auroraPalette,
                    dark: dark,
                    seed: seed,
                    active: scenePhase == .active,
                    reduceMotion: reduceMotion
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            if !reduceTransparency {
                RadialGradient(
                    colors: [highlight.opacity(dark ? 0.38 : 0.95), .clear],
                    center: glowA,
                    startRadius: 0, endRadius: 430
                )
                RadialGradient(
                    colors: [tone(1.0, 0.92, 0.62).opacity(dark ? 0.42 : 0.5), .clear],
                    center: glowB,
                    startRadius: 0, endRadius: 400
                )
                RadialGradient(
                    colors: [highlight.opacity(dark ? 0.26 : 0.9), .clear],
                    center: UnitPoint(x: 0.22 + (f[1] - 0.5) * 0.2, y: 0.9),
                    startRadius: 0, endRadius: 460
                )
                RadialGradient(
                    colors: [tone(0.95, 0.96, 0.58).opacity(dark ? 0.36 : 0.45), .clear],
                    center: UnitPoint(x: 0.85 - f[0] * 0.16, y: 0.8),
                    startRadius: 0, endRadius: 380
                )
                // 两道斜向丝绸高光带：位置随种子漂移
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: max(0, band1 - 0.15)),
                        .init(color: highlight.opacity(dark ? 0.22 : 0.5), location: band1),
                        .init(color: .clear, location: min(1, band1 + 0.13)),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: max(0, band2 - 0.14)),
                        .init(color: tone(0.9, 0.98, 0.6).opacity(dark ? 0.28 : 0.32),
                              location: band2),
                        .init(color: .clear, location: min(1, band2 + 0.12)),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                if let tint {
                    RadialGradient(
                        colors: [tint.opacity(dark ? 0.22 : 0.16), .clear],
                        center: UnitPoint(x: 0.82, y: 0.62),
                        startRadius: 0, endRadius: 420
                    )
                }
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.7), value: tint)
        .animation(.easeInOut(duration: 0.7), value: seed)
        .animation(.easeInOut(duration: 0.45), value: dark)
    }
}

// MARK: - 封面内存缓存（AsyncImage 无缓存，滚动/切页反复下载）

// NSCache 本身线程安全，不做 MainActor 隔离，
// 这样 View 初始化时可同步 peek 缓存（hero 形变首帧不闪占位色块）。
enum ArtworkCache {
    private static let cache = NSCache<NSURL, UIImage>()

    static func cached(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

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

    init(url: URL, @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.url = url
        self.placeholder = placeholder
        // 缓存命中时首帧直接显示真图，不闪占位（形变 hero 尤其重要）
        _image = State(initialValue: ArtworkCache.cached(for: url))
    }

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
