import SwiftUI
import ImageIO
import UIKit

// MARK: - 封面图（内存缓存 + 按显示尺寸降采样）
// 之前全 App 用 AsyncImage：无缓存、原图全尺寸解码，列表滚动反复下载解码。
// 现在：NSCache 内存缓存 + URLSession 自带磁盘缓存，解码时直接缩到目标像素，
// 滚动不掉帧、切 tab 回来封面不闪。

enum ArtworkCache {
    private static let cache = NSCache<NSString, UIImage>()

    private static func key(_ url: URL, _ pixel: Int) -> NSString {
        "\(url.absoluteString)#\(pixel)" as NSString
    }

    static func cached(_ url: URL, targetPixel: Int) -> UIImage? {
        cache.object(forKey: key(url, targetPixel))
    }

    static func image(for url: URL, targetPixel: Int) async -> UIImage? {
        if let hit = cached(url, targetPixel: targetPixel) { return hit }
        guard let (data, _) = try? await URLSession.shared.data(from: url) else {
            return nil
        }
        let image = downsample(data: data, maxPixel: targetPixel)
        if let image {
            cache.setObject(image, forKey: key(url, targetPixel))
        }
        return image
    }

    /// ImageIO 缩略图解码：不把整张原图展开进内存
    private static func downsample(data: Data, maxPixel: Int) -> UIImage? {
        let options: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, options as CFDictionary)
        else { return UIImage(data: data) }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(
            source, 0, thumbOptions as CFDictionary
        ) else { return UIImage(data: data) }
        return UIImage(cgImage: cg)
    }
}

/// 封面图视图：调用方给 frame / clipShape；加载中是面纱色占位
struct ArtworkImage: View {
    let url: URL?
    /// 目标显示边长（pt），内部按 3x 像素降采样
    var targetSize: CGFloat = 300

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                FV.veilChosen
            }
        }
        .task(id: url) {
            guard let url else {
                image = nil
                return
            }
            let pixel = Int(targetSize * 3)
            if let hit = ArtworkCache.cached(url, targetPixel: pixel) {
                image = hit
                return
            }
            image = nil
            let loaded = await ArtworkCache.image(for: url, targetPixel: pixel)
            if !Task.isCancelled {
                image = loaded
            }
        }
    }
}
