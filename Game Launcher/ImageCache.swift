import AppKit

/// 圖片快取：避免每次畫面重繪都從磁碟解碼
enum ImageCache {
    private static let cache = NSCache<NSString, NSImage>()

    /// 以路徑與修改時間作為 key，檔案被覆蓋後會自動重新載入
    static func image(at url: URL) -> NSImage? {
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let date = attrs?[.modificationDate] as? Date
        let mtime = date?.timeIntervalSince1970 ?? 0
        let key = "\(url.path)|\(mtime)" as NSString

        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let img = NSImage(contentsOf: url) else { return nil }
        cache.setObject(img, forKey: key)
        return img
    }
}
