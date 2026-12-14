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
        if let (data, _) = try? await URLSession.shared.data(from: url),
           let image = UIImage(data: data) {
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

/// 封面氛围背景：封面重模糊 + 深色罩，切歌交叉淡化；
/// 无封面或开启「降低透明度」时回退原主题画布，一模一样。
struct AmbientBackground: View {
    var artworkURL: URL?
    var trackID: String?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            CanvasBackground()
            if let artworkURL, !reduceTransparency {
                GeometryReader { geo in
                    AsyncImage(url: artworkURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Color.clear
                    }
                    // 过扫描 1.4 倍，模糊边缘不露白
                    .frame(width: geo.size.width * 1.4, height: geo.size.height * 1.4)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .saturation(1.25)
                    .blur(radius: 60)
                }
                .overlay(Color.black.opacity(0.48))
                .overlay(
                    LinearGradient(
                        colors: [.clear, Color.black.opacity(0.28)],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                )
                .ignoresSafeArea()
                .id(trackID ?? artworkURL.absoluteString)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.7), value: trackID)
    }
}
