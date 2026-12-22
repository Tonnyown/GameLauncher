import Foundation

/// 勾選框對應的環境變數，組合成 KEY=VALUE 字串存入 GameItem.env
enum EnvPresets {
    struct Option: Identifiable {
        let id: String
        let title: String
        let key: String
        let value: String
        let note: String
    }

    /// 同步
    static let sync: [Option] = [
        Option(id: "msync", title: "MSync", key: "WINEMSYNC", value: "1",
               note: tr("env.msync.note")),
    ]

    /// 圖形
    static let graphics: [Option] = [
        Option(id: "dxvkAsync", title: "DXVK Async", key: "DXVK_ASYNC", value: "1",
               note: tr("env.dxvkAsync.note")),
        Option(id: "dxvkHud", title: "FPS HUD", key: "DXVK_HUD", value: "fps",
               note: tr("env.hud.note")),
        Option(id: "dxmt", title: "DXMT", key: "D3DM_SUPPORT_DXMT", value: "1",
               note: tr("env.dxmt.note")),
    ]

    /// DLSS：macOS 不支援，固定停用
    static let dlssSupported = false

    /// 解析現有字串，回傳已啟用的 Option id 集合
    static func activeIDs(from env: String?) -> Set<String> {
        let pairs = parse(env)
        var ids: Set<String> = []
        for opt in sync + graphics where pairs[opt.key] == opt.value {
            ids.insert(opt.id)
        }
        return ids
    }

    /// 依勾選結果重新組合字串；保留勾選框之外的自訂變數
    static func compose(selected: Set<String>, original: String?) -> String? {
        var pairs = parse(original)
        let managed = sync + graphics
        for opt in managed {
            if selected.contains(opt.id) {
                pairs[opt.key] = opt.value
            } else {
                pairs.removeValue(forKey: opt.key)
            }
        }
        let text = pairs.keys.sorted().map { "\($0)=\(pairs[$0]!)" }.joined(separator: " ")
        return text.isEmpty ? nil : text
    }

    /// 解析 KEY=VALUE 空白分隔字串
    static func parse(_ env: String?) -> [String: String] {
        var result: [String: String] = [:]
        for token in (env ?? "").split(separator: " ") {
            let kv = token.split(separator: "=", maxSplits: 1).map(String.init)
            if kv.count == 2 { result[kv[0]] = kv[1] }
        }
        return result
    }
}
