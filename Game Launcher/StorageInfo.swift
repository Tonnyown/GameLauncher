import Foundation
import SwiftUI

/// 游戲目錄的卷冊與容量資訊（背景計算，結果快取）
struct StorageInfo {
    let volumeName: String      // 例如 SSD_1TB；不在 /Volumes 下時為 "Macintosh HD" 或 "Home"
    let sizeBytes: Int64?       // 目錄占用，nil 表示尚未計算或無法計算
    let pathValid: Bool         // 遊戲目錄是否存在

    var sizeText: String {
        guard let sizeBytes else { return "—" }
        return ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

nonisolated enum StorageCache {
    private static var sizes: [String: Int64] = [:]
    private static let lock = NSLock()

    static func volumeName(forDirectory dir: URL) -> String {
        let comps = dir.standardizedFileURL.pathComponents
        if comps.count >= 3, comps[1] == "Volumes" {
            return comps[2]
        }
        return "Macintosh HD"
    }

    static func size(of dir: URL) -> Int64? {
        let key = dir.standardizedFileURL.path
        lock.lock()
        if let cached = sizes[key] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard FileManager.default.fileExists(atPath: key) else { return nil }
        var total: Int64 = 0
        let keys: [URLResourceKey] = [.isRegularFileKey, .totalFileAllocatedSizeKey]
        if let e = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: keys,
                                                  options: [.skipsPackageDescendants]) {
            for case let url as URL in e {
                guard let v = try? url.resourceValues(forKeys: Set(keys)),
                      v.isRegularFile == true else { continue }
                total += Int64(v.totalFileAllocatedSize ?? 0)
            }
        }

        lock.lock()
        sizes[key] = total
        lock.unlock()
        return total
    }

    static func clear() {
        lock.lock()
        sizes.removeAll()
        lock.unlock()
    }
}

/// 卡片與橫列封面上方的小標籤，顯示卷冊與容量，並在背景載入
struct StorageBadge: View {
    let game: GameItem
    @State private var sizeBytes: Int64?
    @State private var loaded = false

    var body: some View {
        VStack(spacing: 1) {
            HStack(spacing: 4) {
                Image(systemName: "externaldrive")
                    .font(.caption2)
                Text(StorageCache.volumeName(forDirectory: dir))
                    .font(.caption2.weight(.semibold))
                if !pathValid {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .help(tr("storage.pathInvalid"))
                }
            }
            Text(sizeText)
                .font(.caption2)
                .monospacedDigit()
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.white)
        .frame(minWidth: 88)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
        .task(id: dir.path) {
            guard !loaded else { return }
            let target = dir
            let result = await Task.detached(priority: .utility) {
                StorageCache.size(of: target)
            }.value
            sizeBytes = result
            loaded = true
        }
    }
    

    private var dir: URL {
        GameRemoval.gameDirectory(for: game) ?? URL(fileURLWithPath: "/")
    }

    private var pathValid: Bool {
        PathCheck.isValid(game)
    }

    private var sizeText: String {
        guard let sizeBytes else { return "—" }
        return ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

/// 路徑有效性檢查（依遊戲實際使用的路徑）
enum PathCheck {
    static func isValid(_ game: GameItem) -> Bool {
        let fm = FileManager.default
        if game.hasEXE, !fm.fileExists(atPath: game.expandedExe) { return false }
        if game.hasApp, !fm.fileExists(atPath: game.expandedLink) { return false }
        if let dir = game.gameDir, !dir.isEmpty,
           !fm.fileExists(atPath: (dir as NSString).expandingTildeInPath) {
            return false
        }
        return game.hasEXE || game.hasApp
    }
}
