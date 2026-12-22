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
    var gameDir: String?        // 匯入時記錄的遊戲根目錄
    var bottle: String?         // 留空則使用設定中的預設 Bottle
    var launchArgs: String?     // 額外啟動參數，例如 -windowed，留空則不加
    var launch_count: Int?
    var last_launched: String?
    var favorite: Bool?
    var locked: Bool?
    var isLocked: Bool { locked ?? false }
    var hidden: Bool?
    var isHidden: Bool { hidden ?? false }
    var cropX: Double?          // 封面水平位置 0...1，nil 視為 0.5（置中）
    var cropY: Double?          // 封面垂直位置 0...1，nil 視為 0.5（置中）
    var created_at: String?     // 新增時間 yyyy-MM-dd HH:mm:ss，用於 24 小時內顯示 NEW
    /// 新增後 24 小時內為 true
    var isNew: Bool {
        guard let s = created_at else { return false }
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        guard let d = f.date(from: s) else { return false }
        return Date().timeIntervalSince(d) < 24 * 60 * 60
    }
    
    var tags: [String]?         // Steam 熱門標籤（使用者勾選的分類）
    var env: String?            // 额外环境变数，例如 "WINEMSYNC=1 D3DM_SUPPORT_DXMT=1"

    enum CodingKeys: String, CodingKey {
        case name, link, image, description, search, appid
        case exe, exe_rel, bottle, launchArgs, gameDir,env
        case launch_count, last_launched, favorite, cropX, cropY, locked, hidden, created_at, tags
    }

    var isFavorite: Bool { favorite ?? false }
    var hasApp: Bool { !link.isEmpty }

    var hasEXE: Bool {
        AppSettings.shared.crossOverEnabled && !(exe ?? "").isEmpty
    }
    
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
        Self.ensureJSONExists()
        load()
    }

    /// 第一次使用時建立空的 games.json，之後的讀取就不會遇到找不到檔案
    private static func ensureJSONExists() {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: jsonURL.path) else { return }
        try? fm.createDirectory(at: baseURL, withIntermediateDirectories: true)
        let empty = #"{ "apps" : [] }"#
        try? empty.data(using: .utf8)?.write(to: jsonURL)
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
        let fm = FileManager.default

        // 第一次使用：games.json 不存在，視為空清單，不顯示錯誤
        guard fm.fileExists(atPath: Self.jsonURL.path) else {
            apps = []
            return
        }

        guard let data = try? Data(contentsOf: Self.jsonURL),
              let file = try? JSONDecoder().decode(GamesFile.self, from: data) else {
            message = tr("store.loadFailed", Self.jsonURL.path)
            apps = []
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
            message = tr("store.saveFailed", error.localizedDescription)
        }
    }


    
    func index(of id: UUID) -> Int? {
        apps.firstIndex { $0.id == id }
    }

    /// 新增或更新一筆。新增的項目放在最前面。
    func commit(_ item: GameItem, isNew: Bool) {
        if isNew {
            var newItem = item
            newItem.created_at = Self.timestamp()
            apps.insert(newItem, at: 0)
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
            message = tr("store.imageDeleteFailed", error.localizedDescription)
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
            message = tr("store.appNotFound", path)
            return
        }
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path),
                                           configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error {
                Task { @MainActor in self.message = tr("store.launchFailed", error.localizedDescription) }
            }
        }
        recordLaunch(i)
    }

#if FULL_VERSION
/// 用 CrossOver wine 直接執行 EXE
    ///
    
    private var lastLaunchAt: [UUID: Date] = [:]
func launchEXE(id: UUID) {

    let now = Date()
    if let last = lastLaunchAt[id], now.timeIntervalSince(last) < 1.5 {
        return   // 1.5 秒内重复的启动请求忽略
    }
    lastLaunchAt[id] = now
    
    guard let i = index(of: id) else { return }
    let item = apps[i]
    let exePath = item.expandedExe
    if let idx = index(of: item.id) { recordLaunch(idx) }
    guard FileManager.default.fileExists(atPath: exePath) else {
        message = tr("store.exeNotFound", exePath)
        return
    }
    guard FileManager.default.fileExists(atPath: AppSettings.shared.crossOverWine) else {
        message = tr("store.wineNotFound", AppSettings.shared.crossOverWine)
        return
    }

    let process = Process()
    process.executableURL = URL(fileURLWithPath: AppSettings.shared.crossOverWine)

    var args = ["Z:" + exePath]
    if let extra = item.launchArgs?.trimmingCharacters(in: .whitespaces), !extra.isEmpty {
        args += extra.split(separator: " ").map(String.init)
    }
    process.arguments = args
    process.currentDirectoryURL = URL(fileURLWithPath: exePath).deletingLastPathComponent()

    var env = ProcessInfo.processInfo.environment
    env["CX_BOTTLE"] = item.bottleName
    
    if let extra = item.env?.trimmingCharacters(in: .whitespaces), !extra.isEmpty {
        for pair in extra.split(separator: " ") {
            let kv = pair.split(separator: "=", maxSplits: 1).map(String.init)
            if kv.count == 2 { env[kv[0]] = kv[1] }
        }
    }
    
    process.environment = env
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice

    do {
        try process.run()
    } catch {
        message = tr("store.exeLaunchFailed", error.localizedDescription)
        return
    }
    recordLaunch(i)
    bringCrossOverToFront()
}

/// 啟動後把 CrossOver 帶到最前面
private func bringCrossOverToFront() {
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
        let running = NSWorkspace.shared.runningApplications
            .first { $0.bundleIdentifier == "com.codeweavers.CrossOver" }
        running?.activate(options: [.activateAllWindows])
    }
}
#endif
    
    
    private func recordLaunch(_ i: Int) {
        ///print("recordLaunch", i, Thread.callStackSymbols.prefix(6))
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
            message = tr("store.uploadFailed", error.localizedDescription)
            return nil
        }
    }

    private static func timestamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.string(from: Date())
    }
}
