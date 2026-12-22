import AppKit
import ImageIO

/// 圖片快取：依顯示尺寸解碼縮圖；快取命中時不做任何磁碟 I/O
enum ImageCache {
    private static let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.totalCostLimit = 40 * 1024 * 1024   // 約 80 MB，超過時自動淘汰
        c.countLimit = 300
        return c
    }()

    /// 取得縮圖。maxPixel 為長邊最大像素
    @MainActor
    static func image(at url: URL, maxPixel: CGFloat = 600) -> NSImage? {
        let useCache = AppSettings.shared.imageCacheEnabled
        let key = "\(url.path)|\(Int(maxPixel))" as NSString

        if useCache, let hit = cache.object(forKey: key) {
            return hit
        }
        guard let img = thumbnail(url: url, maxPixel: maxPixel) else { return nil }
        if useCache {
            cache.setObject(img, forKey: key, cost: Int(img.size.width * img.size.height * 4))
        }
        return img
    }

    /// 長寬比只讀取影像屬性，不解碼像素
    static func aspect(at url: URL) -> CGFloat? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              h > 0 else { return nil }
        return CGFloat(w / h)
    }

    /// 清除所有快取（圖片檔被覆寫、還原備份、手動清除時使用）
    static func clear() {
        cache.removeAllObjects()
    }

    private static func thumbnail(url: URL, maxPixel: CGFloat) -> NSImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else {
            return nil
        }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }
}
