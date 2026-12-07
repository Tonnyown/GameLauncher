import Foundation
import AppKit
import Combine

struct GamesFile: Codable {
    var apps: [GameItem]
}

struct GameItem: Codable, Identifiable, Hashable {
    var id = UUID()   // 只在 App 內使用，不寫入 games.json

    var name: String
    var link: String            // .app 完整路徑，可留空
    var image: String?
    var description: String?
    var search: String?
    var appid: String?
    var exe: String?            // EXE 完整路徑
    var exe_rel: String?        // 舊腳本寫入的相對路徑，保留不動
    var bottle: String?         // 留空則使用設定中的預設 Bottle
    var launch_count: Int?
    var last_launched: String?
    var favorite: Bool?
    var locked: Bool?
    var isLocked: Bool { locked ?? false }
    var cropX: Double?          // 封面水平位置 0...1，nil 視為 0.5（置中）
    var cropY: Double?          // 封面垂直位置 0...1，nil 視為 0.5（置中）

    enum CodingKeys: String, CodingKey {
        case name, link, image, description, search, appid
        case exe, exe_rel, bottle
        case launch_count, last_launched, favorite, cropX, cropY,locked
    }

    var isFavorite: Bool { favorite ?? false }
    var hasApp: Bool { !link.isEmpty }
    var hasEXE: Bool { !(exe ?? "").isEmpty }
    var expandedLink: String { (link as NSString).expandingTildeInPath }
    var expandedExe: String { ((exe ?? "") as NSString).expandingTildeInPath }

    var bottleName: String {
        let b = (bottle ?? "").trimmingCharacters(in: .whitespaces)
        return b.isEmpty ? AppSettings.shared.defaultBottle : b
    }

    var imageURL: URL? {
        guard let image, !image.isEmpty else { return nil }
        return AppSettings.shared.dataURL.appendingPathComponent(image)
    }
}

@MainActor
final class GameStore: ObservableObject {
    /// 資料目錄（來自設定）
    static var baseURL: URL { AppSettings.shared.dataURL }
    static var jsonURL: URL { baseURL.appendingPathComponent("games.json") }

    /// 舊版資料位置（~/Games/catalog），只用於第一次搬移
    static let legacyDir = URL(fileURLWithPath: NSHomeDirectory() + "/Games/catalog", isDirectory: true)

    /// CrossOver wine 執行檔（來自設定）
    static var crossOverWine: String { AppSettings.shared.crossOverWine }

    @Published var apps: [GameItem] = []
    @Published var message: String?

    init() {
        Self.migrateIfNeeded()
        load()
    }

    private static func migrateIfNeeded() {
        let fm = FileManager.default
        try? fm.createDirectory(at: baseURL, withIntermediateDirectories: true)

        guard !fm.fileExists(atPath: jsonURL.path) else { return }
        let oldJSON = legacyDir.appendingPathComponent("games.json")
        guard fm.fileExists(atPath: oldJSON.path) else { return }

        try? fm.copyItem(at: oldJSON, to: jsonURL)

        let oldImages = legacyDir.appendingPathComponent("images", isDirectory: true)
        let newImages = baseURL.appendingPathComponent("images", isDirectory: true)
        if fm.fileExists(atPath: oldImages.path), !fm.fileExists(atPath: newImages.path) {
            try? fm.copyItem(at: oldImages, to: newImages)
        }
    }

    func load() {
        guard let data = try? Data(contentsOf: Self.jsonURL),
              let file = try? JSONDecoder().decode(GamesFile.self, from: data) else {
            message = "無法讀取 games.json：\(Self.jsonURL.path)"
            return
        }
        apps = file.apps
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        do {
            try FileManager.default.createDirectory(at: Self.baseURL, withIntermediateDirectories: true)
            let data = try encoder.encode(GamesFile(apps: apps))
            try data.write(to: Self.jsonURL)
        } catch {
            message = "儲存失敗：\(error.localizedDescription)"
        }
    }

    func index(of id: UUID) -> Int? {
        apps.firstIndex { $0.id == id }
    }

    /// 新增或更新一筆。新增的項目放在最前面。
    func commit(_ item: GameItem, isNew: Bool) {
        if isNew {
            apps.insert(item, at: 0)
        } else if let i = index(of: item.id) {
            apps[i] = item
        }
        save()
    }

    func delete(id: UUID) {
        guard let i = index(of: id) else { return }
        let removed = apps.remove(at: i)
        save()
        deleteImageIfUnused(removed.image)
    }

    /// 只在沒有其他遊戲使用時才刪除圖片，且只處理 images/ 底下的檔案
    private func deleteImageIfUnused(_ rel: String?) {
        guard let rel, rel.hasPrefix("images/"), !rel.contains("..") else { return }
        guard !apps.contains(where: { $0.image == rel }) else { return }

        let file = Self.baseURL.appendingPathComponent(rel)
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            try FileManager.default.removeItem(at: file)
        } catch {
            message = "圖片刪除失敗：\(error.localizedDescription)"
        }
    }

    func toggleFavorite(id: UUID) {
        guard let i = index(of: id) else { return }
        var item = apps.remove(at: i)
        item.favorite = !item.isFavorite
        if item.isFavorite {
            apps.insert(item, at: 0)
        } else {
            apps.insert(item, at: i)
        }
        save()
    }

    /// 用 .app 啟動
    func launchApp(id: UUID) {
        guard let i = index(of: id) else { return }
        let path = apps[i].expandedLink
        guard FileManager.default.fileExists(atPath: path) else {
            message = "找不到 .app，連結可能已失效：\n\(path)"
            return
        }
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path),
                                           configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error {
                Task { @MainActor in self.message = "啟動失敗：\(error.localizedDescription)" }
            }
        }
        recordLaunch(i)
    }

    /// 用 CrossOver wine 直接執行 EXE
    func launchEXE(id: UUID) {
        guard let i = index(of: id) else { return }
        let item = apps[i]
        let exePath = item.expandedExe

        guard FileManager.default.fileExists(atPath: exePath) else {
            message = "找不到 EXE：\n\(exePath)"
            return
        }
        guard FileManager.default.fileExists(atPath: Self.crossOverWine) else {
            message = "找不到 CrossOver wine，請到設定（⌘,）確認路徑：\n\(Self.crossOverWine)"
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: Self.crossOverWine)
        process.arguments = ["Z:" + exePath]
        process.currentDirectoryURL = URL(fileURLWithPath: exePath).deletingLastPathComponent()

        var env = ProcessInfo.processInfo.environment
        env["CX_BOTTLE"] = item.bottleName
        process.environment = env
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            message = "啟動 EXE 失敗：\(error.localizedDescription)"
            return
        }
        recordLaunch(i)
    }

    private func recordLaunch(_ i: Int) {
        apps[i].launch_count = (apps[i].launch_count ?? 0) + 1
        apps[i].last_launched = Self.timestamp()
        save()
    }

    /// 把圖片複製到 images/，回傳相對路徑（例如 images/custom_xxx.jpg）
    func copyImage(from source: URL) -> String? {
        let imagesDir = Self.baseURL.appendingPathComponent("images", isDirectory: true)
        try? FileManager.default.createDirectory(at: imagesDir, withIntermediateDirectories: true)
        let ext = source.pathExtension.lowercased().isEmpty ? "jpg" : source.pathExtension.lowercased()
        let name = "custom_\(Int(Date().timeIntervalSince1970 * 1000)).\(ext)"
        do {
            try FileManager.default.copyItem(at: source, to: imagesDir.appendingPathComponent(name))
            return "images/\(name)"
        } catch {
            message = "上傳失敗：\(error.localizedDescription)"
            return nil
        }
    }

    private static func timestamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.string(from: Date())
    }
}
