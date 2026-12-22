import Foundation

/// 從 Steam 商店頁面抓取熱門標籤（使用者定義標籤）
enum SteamTags {
    /// 取得候選標籤清單（依頁面順序，已去重）；失敗時拋出錯誤
    static func fetch(appid: String, language: String) async throws -> [String] {
        guard let url = URL(string: "https://store.steampowered.com/app/\(appid)/?l=\(language)") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url, timeoutInterval: AppSettings.shared.requestTimeout)
        req.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        // 年齡確認頁面會擋住部分遊戲，先設定 cookie 直接通過
        req.setValue("birthtime=0; lastagecheckage=1-January-1900; wants_mature_content=1",
                     forHTTPHeaderField: "Cookie")

        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        guard let html = String(data: data, encoding: .utf8) else { return [] }
        return parse(html)
    }

    /// 解析 <a ... class="app_tag" ...>標籤</a>
    static func parse(_ html: String) -> [String] {
        let pattern = #"class="app_tag"[^>]*>\s*([^<]+?)\s*</a>"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = html as NSString
        var result: [String] = []
        for m in regex.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            guard m.numberOfRanges > 1 else { continue }
            let tag = decode(ns.substring(with: m.range(at: 1)))
            if !tag.isEmpty, !result.contains(tag) {
                result.append(tag)
            }
        }
        return result
    }

    private static func decode(_ s: String) -> String {
        s.replacingOccurrences(of: "&amp;", with: "&")
         .replacingOccurrences(of: "&#39;", with: "'")
         .replacingOccurrences(of: "&quot;", with: "\"")
         .replacingOccurrences(of: "&lt;", with: "<")
         .replacingOccurrences(of: "&gt;", with: ">")
         .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
