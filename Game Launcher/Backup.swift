import Foundation
import AppKit
import UniformTypeIdentifiers

enum BackupError: LocalizedError {
    case process(String)
    case noGamesJSON
    case badFormat(String)
    case unsafePath

    var errorDescription: String? {
        switch self {
        case .process(let m):   return tr("backup.zip.fail", m)
        case .noGamesJSON:      return tr("restore.noJSON")
        case .badFormat(let m): return tr("restore.badFormat", m)
        case .unsafePath:       return tr("restore.unsafe")
        }
    }
}

extension GameStore {
    private static let ditto = "/usr/bin/ditto"

    static func stamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.string(from: Date())
    }

    /// 執行系統工具，失敗時拋出附帶 stderr 的錯誤
    static func run(_ tool: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        let errPipe = Pipe()
        p.standardError = errPipe
        try p.run()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            let msg = String(data: errData, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            throw BackupError.process(msg.isEmpty ? "exit \(p.terminationStatus)" : msg)
        }
    }

    // MARK: - 備份

    /// 選擇位置後輸出 zip（games.json + images/）
    func exportBackupZip() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "GameLauncher-backup-\(GameStore.stamp()).zip"
        panel.allowedContentTypes = [.zip]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if makeBackupZip(to: url) {
            message = tr("backup.done", url.lastPathComponent)
        }
    }

    /// 把目前資料打包到 zipURL，成功回傳 true
    @discardableResult
    func makeBackupZip(to zipURL: URL) -> Bool {
        let fm = FileManager.default
        let staging = fm.temporaryDirectory
            .appendingPathComponent("GLBackup-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: staging) }

        do {
            let stagingImages = staging.appendingPathComponent("images", isDirectory: true)
            try fm.createDirectory(at: stagingImages, withIntermediateDirectories: true)

            // games.json 以目前記憶體中的資料為準
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
            try encoder.encode(GamesFile(apps: apps))
                .write(to: staging.appendingPathComponent("games.json"))

            // 圖片
            let srcImages = GameStore.baseURL.appendingPathComponent("images", isDirectory: true)
            if fm.fileExists(atPath: srcImages.path) {
                for f in try fm.contentsOfDirectory(at: srcImages, includingPropertiesForKeys: nil) {
                    try fm.copyItem(at: f, to: stagingImages.appendingPathComponent(f.lastPathComponent))
                }
            }

            try? fm.removeItem(at: zipURL)
            try GameStore.run(GameStore.ditto,
                              ["-c", "-k", "--sequesterRsrc", staging.path, zipURL.path])
            return true
        } catch {
            message = tr("backup.failed", error.localizedDescription)
            return false
        }
    }

    // MARK: - 還原

    /// 選 zip → 解壓 → 驗證格式 → 確認 → 取代資料
    func importBackupZip() {
        let open = NSOpenPanel()
        open.allowedContentTypes = [.zip]
        open.allowsMultipleSelection = false
        guard open.runModal() == .OK, let zipURL = open.url else { return }

        let fm = FileManager.default
        let tmp = fm.temporaryDirectory
            .appendingPathComponent("GLRestore-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: tmp) }

        do {
            try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
            try GameStore.run(GameStore.ditto, ["-x", "-k", zipURL.path, tmp.path])

            // 先驗證，格式不對就不問使用者
            let checked = try GameStore.validate(extractedAt: tmp)

            let alert = NSAlert()
            alert.messageText = tr("restore.confirmTitle")
            alert.informativeText = tr("restore.confirm", apps.count)
            alert.addButton(withTitle: tr("common.continue"))
            alert.addButton(withTitle: tr("common.cancel"))
            guard alert.runModal() == .alertFirstButtonReturn else { return }

            // 取代圖片
            try fm.createDirectory(at: GameStore.baseURL, withIntermediateDirectories: true)
            let dstImages = GameStore.baseURL.appendingPathComponent("images", isDirectory: true)
            try? fm.removeItem(at: dstImages)
            let srcImages = checked.root.appendingPathComponent("images", isDirectory: true)
            if fm.fileExists(atPath: srcImages.path) {
                try fm.copyItem(at: srcImages, to: dstImages)
            }
            
            ImageCache.clear()

            apps = checked.apps
            save()
            message = tr("restore.done", checked.apps.count, checked.missingImages)
        } catch {
            message = error.localizedDescription
        }
    }

    /// 驗證解壓後的內容：安全路徑、games.json 位置、JSON 格式、每筆資料與圖片
    static func validate(extractedAt tmp: URL) throws
        -> (root: URL, apps: [GameItem], missingImages: Int) {
        let fm = FileManager.default

        // 1. 安全檢查：不允許符號連結，且所有檔案都必須在 tmp 之內
        let base = tmp.resolvingSymlinksInPath().path
        if let e = fm.enumerator(at: tmp, includingPropertiesForKeys: [.isSymbolicLinkKey]) {
            for case let u as URL in e {
                if (try? u.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true {
                    throw BackupError.unsafePath
                }
                if !u.resolvingSymlinksInPath().path.hasPrefix(base) {
                    throw BackupError.unsafePath
                }
            }
        }

        // 2. 找 games.json：在根目錄，或唯一的一層子資料夾內（有些壓縮工具會多包一層）
        var root = tmp
        if !fm.fileExists(atPath: root.appendingPathComponent("games.json").path) {
            let subs = (try? fm.contentsOfDirectory(at: tmp, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
            let dirs = subs.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
            guard dirs.count == 1,
                  fm.fileExists(atPath: dirs[0].appendingPathComponent("games.json").path) else {
                throw BackupError.noGamesJSON
            }
            root = dirs[0]
        }

        // 3. 解析 JSON
        let data = try Data(contentsOf: root.appendingPathComponent("games.json"))
        let file: GamesFile
        do {
            file = try JSONDecoder().decode(GamesFile.self, from: data)
        } catch {
            throw BackupError.badFormat(error.localizedDescription)
        }

        // 4. 每筆資料：名稱與路徑必填；圖片必須在 images/ 下且檔案存在，否則清除圖片設定
        var apps: [GameItem] = []
        var missing = 0
        for var item in file.apps {
            if item.name.trimmingCharacters(in: .whitespaces).isEmpty {
                throw BackupError.badFormat(tr("edit.err.nameEmpty"))
            }
            if item.link.isEmpty && (item.exe ?? "").isEmpty {
                throw BackupError.badFormat(tr("edit.err.needPath"))
            }
            if let img = item.image, !img.isEmpty {
                let ok = img.hasPrefix("images/") && !img.contains("..")
                    && fm.fileExists(atPath: root.appendingPathComponent(img).path)
                if !ok {
                    item.image = nil
                    missing += 1
                }
            }
            apps.append(item)
        }
        return (root, apps, missing)
    }

    // MARK: - 清空

    /// 清空 games.json 與 images/；清空前先自動備份到 backups/，備份失敗則不清空
    func clearAllData() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = tr("clear.title")
        alert.informativeText = tr("clear.confirm")
        alert.addButton(withTitle: tr("common.continue"))
        alert.addButton(withTitle: tr("common.cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let fm = FileManager.default
        let backupsDir = GameStore.baseURL.appendingPathComponent("backups", isDirectory: true)
        try? fm.createDirectory(at: backupsDir, withIntermediateDirectories: true)

        let safety = backupsDir.appendingPathComponent("safety-\(GameStore.stamp()).zip")
        guard makeBackupZip(to: safety) else { return }

        // 只保留最近 20 份 zip
        let zips = ((try? fm.contentsOfDirectory(at: backupsDir, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension.lowercased() == "zip" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in zips.dropFirst(20) {
            try? fm.removeItem(at: old)
        }
        ImageCache.clear()

        apps = []
        save()
        try? fm.removeItem(at: GameStore.baseURL.appendingPathComponent("images", isDirectory: true))
        message = tr("clear.done", safety.lastPathComponent)
    }
}
