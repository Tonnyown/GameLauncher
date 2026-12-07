import Foundation
import Combine
import SwiftUI
import AppKit

final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    static let defaultWine = "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine"
    static let defaultDataDir = "~/Library/Application Support/GameLauncher"

    @Published var crossOverWine: String {
        didSet { UserDefaults.standard.set(crossOverWine, forKey: "crossOverWine") }
    }
    @Published var defaultBottle: String {
        didSet { UserDefaults.standard.set(defaultBottle, forKey: "defaultBottle") }
    }
    @Published var dataDirectory: String {
        didSet { UserDefaults.standard.set(dataDirectory, forKey: "dataDirectory") }
    }
    @Published var storeLanguage: String {
        didSet { UserDefaults.standard.set(storeLanguage, forKey: "storeLanguage") }
    }
    @Published var storeCountry: String {
        didSet { UserDefaults.standard.set(storeCountry, forKey: "storeCountry") }
    }
    @Published var descriptionLanguage: String {
        didSet { UserDefaults.standard.set(descriptionLanguage, forKey: "descriptionLanguage") }
    }
    @Published var descriptionCountry: String {
        didSet { UserDefaults.standard.set(descriptionCountry, forKey: "descriptionCountry") }
    }
    @Published var matchThreshold: Double {
        didSet { UserDefaults.standard.set(matchThreshold, forKey: "matchThreshold") }
    }
    @Published var requestTimeout: Double {
        didSet { UserDefaults.standard.set(requestTimeout, forKey: "requestTimeout") }
    }

    @Published var menuFavoriteCount: Int {
        didSet { UserDefaults.standard.set(menuFavoriteCount, forKey: "menuFavoriteCount") }
    }
    
    private init() {
        let d = UserDefaults.standard
        crossOverWine = d.string(forKey: "crossOverWine") ?? Self.defaultWine
        defaultBottle = d.string(forKey: "defaultBottle") ?? "Steam"
        dataDirectory = d.string(forKey: "dataDirectory") ?? Self.defaultDataDir
        storeLanguage = d.string(forKey: "storeLanguage") ?? "english"
        storeCountry = d.string(forKey: "storeCountry") ?? "US"
        descriptionLanguage = d.string(forKey: "descriptionLanguage") ?? "tchinese"
        descriptionCountry = d.string(forKey: "descriptionCountry") ?? "TW"
        matchThreshold = d.object(forKey: "matchThreshold") == nil ? 0.6 : d.double(forKey: "matchThreshold")
        requestTimeout = d.object(forKey: "requestTimeout") == nil ? 15 : d.double(forKey: "requestTimeout")
        menuFavoriteCount = d.object(forKey: "menuFavoriteCount") == nil ? 10 : d.integer(forKey: "menuFavoriteCount")
    }

    /// 資料夾的實際 URL（已展開 ~）
    var dataURL: URL {
        URL(fileURLWithPath: (dataDirectory as NSString).expandingTildeInPath, isDirectory: true)
    }

    func resetToDefaults() {
        crossOverWine = Self.defaultWine
        defaultBottle = "Steam"
        dataDirectory = Self.defaultDataDir
        storeLanguage = "english"
        storeCountry = "US"
        descriptionLanguage = "tchinese"
        descriptionCountry = "TW"
        matchThreshold = 0.6
        requestTimeout = 15
        menuFavoriteCount = 10
    }
}


struct SteamLanguage: Identifiable {
    let id: String     // Steam API 的 l 參數
    let cc: String     // 對應的地區代碼
    let label: String  // 選單顯示名稱
}

let steamLanguages: [SteamLanguage] = [
    SteamLanguage(id: "english",  cc: "US", label: "English"),
    SteamLanguage(id: "tchinese", cc: "TW", label: "繁體中文"),
    SteamLanguage(id: "schinese", cc: "CN", label: "簡體中文"),
    SteamLanguage(id: "japanese", cc: "JP", label: "日本語"),
    SteamLanguage(id: "koreana", cc: "KR", label: "한국어"),
]

struct SettingsView: View {
    @ObservedObject private var s = AppSettings.shared

    var body: some View {
        Form {
            Section("CrossOver") {
                HStack {
                    TextField("wine 執行檔路徑", text: $s.crossOverWine)
                    Button("選擇…") {
                        if let p = pickPath(folder: false) { s.crossOverWine = p }
                    }
                }
                TextField("預設 Bottle 名稱", text: $s.defaultBottle)
            }

            Section("資料") {
                HStack {
                    TextField("資料夾", text: $s.dataDirectory)
                    Button("選擇…") {
                        if let p = pickPath(folder: true) { s.dataDirectory = p }
                    }
                }
                Text("變更後請把 games.json 與 images/ 移到新資料夾，再按工具列「重新載入」。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Steam") {
                Picker("商店語言", selection: languageBinding(\.storeLanguage, \.storeCountry)) {
                    ForEach(steamLanguages) { Text($0.label).tag($0.id) }
                }

                Picker("說明語言", selection: languageBinding(\.descriptionLanguage, \.descriptionCountry)) {
                    ForEach(steamLanguages) { Text($0.label).tag($0.id) }
                }

                LabeledContent("比對門檻") {
                    HStack {
                        Slider(value: $s.matchThreshold, in: 0.3...1.0, step: 0.05)
                        Text(String(format: "%.2f", s.matchThreshold))
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }

                LabeledContent("逾時（秒）") {
                    HStack {
                        Slider(value: $s.requestTimeout, in: 5...60, step: 5)
                        Text("\(Int(s.requestTimeout))")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }
            Section("選單列") {
                Stepper("顯示最愛數量：\(s.menuFavoriteCount) 筆",
                        value: $s.menuFavoriteCount, in: 1...30)
                Text("點選單列的遊戲圖示即可快速啟動最愛遊戲。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Button("恢復預設值", role: .destructive) {
                    s.resetToDefaults()
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 580, height: 620)
    }

    private func pickPath(folder: Bool) -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = !folder
        panel.canChooseDirectories = folder
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return url.path
    }

    /// 選擇語言時，同時把地區代碼設為對應值
    private func languageBinding(_ lang: ReferenceWritableKeyPath<AppSettings, String>,
                                 _ country: ReferenceWritableKeyPath<AppSettings, String>) -> Binding<String> {
        Binding(
            get: { s[keyPath: lang] },
            set: { code in
                s[keyPath: lang] = code
                s[keyPath: country] = steamLanguages.first { $0.id == code }?.cc ?? "US"
            }
        )
    }


}
