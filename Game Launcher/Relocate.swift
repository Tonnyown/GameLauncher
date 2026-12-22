import Foundation

/// 以 .exe 的相對路徑為錨點，在指定位置搜尋新的遊戲目錄
enum Relocator {
    struct Result {
        let exe: URL
        let gameDir: URL
    }

    /// 原本的 exe 相對於遊戲目錄的路徑，例如 "bin/Dave.exe"；沒有 gameDir 時退回只比檔名
    static func anchorPath(for game: GameItem) -> (relative: String, fileName: String)? {
        guard let exePath = game.exe, !exePath.isEmpty else { return nil }
        let exe = URL(fileURLWithPath: (exePath as NSString).expandingTildeInPath)
        let fileName = exe.lastPathComponent
        if let dirPath = game.gameDir, !dirPath.isEmpty {
            let dir = URL(fileURLWithPath: (dirPath as NSString).expandingTildeInPath)
            let base = dir.standardizedFileURL.path + "/"
            let full = exe.standardizedFileURL.path
            if full.hasPrefix(base) {
                return (String(full.dropFirst(base.count)), fileName)
            }
        }
        return (fileName, fileName)
    }

    /// 在 root 下搜尋：優先相對路徑完全相同，其次只比檔名（取最淺的一個）
    /// 注意：此函式會遞迴掃描，應在背景執行
    nonisolated static func find(in root: URL,
                                 anchor: RelocateAnchor,
                                 maxDepth: Int = 6) -> Result? {
        let fm = FileManager.default
        guard let e = fm.enumerator(at: root,
                                    includingPropertiesForKeys: nil,
                                    options: [.skipsHiddenFiles, .skipsPackageDescendants]) else {
            return nil
        }
        let rootDepth = root.standardizedFileURL.pathComponents.count

        var exactMatch: URL?
        var nameMatch: URL?
        var nameMatchDepth = Int.max

        for case let url as URL in e {
            let depth = url.standardizedFileURL.pathComponents.count - rootDepth
            if depth > maxDepth {
                e.skipDescendants()
                continue
            }
            guard url.pathExtension.lowercased() == "exe" else { continue }

            // 相對路徑完全相同 → 最可靠，立即採用
            let relPath = relativePath(of: url, under: root)
            if relPath.caseInsensitiveCompare(anchor.relative) == .orderedSame {
                exactMatch = url
                break
            }
            // 只有檔名相同 → 記錄最淺的一個
            if url.lastPathComponent.caseInsensitiveCompare(anchor.fileName) == .orderedSame,
               depth < nameMatchDepth {
                nameMatch = url
                nameMatchDepth = depth
            }
        }

        guard let found = exactMatch ?? nameMatch else { return nil }
        let gameDir = gameRoot(forExe: found, under: root, anchorRelative: anchor.relative)
        return Result(exe: found, gameDir: gameDir)
    }

    /// 新的遊戲目錄：若 exe 的相對路徑與原本相同，就取「去掉相同層數後」的目錄
    nonisolated private static func gameRoot(forExe exe: URL, under root: URL, anchorRelative: String) -> URL {
        let anchorDepth = anchorRelative.split(separator: "/").count   // 例如 bin/Dave.exe → 2
        var dir = exe.deletingLastPathComponent()
        // 原本 exe 在第 anchorDepth 層，遊戲目錄是其往上 (anchorDepth - 1) 層
        for _ in 0..<max(0, anchorDepth - 1) {
            dir = dir.deletingLastPathComponent()
        }
        return dir
    }

    nonisolated private static func relativePath(of url: URL, under root: URL) -> String {
        let base = root.standardizedFileURL.path + "/"
        let full = url.standardizedFileURL.path
        return full.hasPrefix(base) ? String(full.dropFirst(base.count)) : full
    }
}

struct RelocateAnchor: Sendable {
    let relative: String
    let fileName: String
}
