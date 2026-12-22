import Foundation

struct AppStoreResult {
    let name: String
    let description: String?
    let iconURL: URL?
    let trackID: Int
}

enum AppStoreError: LocalizedError {
    case notFound(String)
    case noIcon
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .notFound(let t): return "Mac App Store 找不到「\(t)」"
        case .noIcon: return "沒有可用的圖示"
        case .http(let code): return "App Store 回應錯誤（HTTP \(code)）"
        }
    }
}

@MainActor
enum AppStoreService {
    private static var settings: AppSettings { AppSettings.shared }

    /// 以名稱搜尋 Mac App，回傳最相近的一筆
    static func search(_ term: String) async throws -> AppStoreResult {
        var c = URLComponents(string: "https://itunes.apple.com/search")!
        c.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: "macSoftware"),
            URLQueryItem(name: "country", value: settings.storeCountry.lowercased()),
            URLQueryItem(name: "limit", value: "5"),
        ]
        let data = try await get(c.url!)
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let items = root?["results"] as? [[String: Any]] ?? []

        guard !items.isEmpty else { throw AppStoreError.notFound(term) }

        // 依名稱相似度挑選，沿用 SteamService 的 Levenshtein 比對
        let target = norm(term)
        var best: (score: Double, item: [String: Any])?
        for item in items {
            guard let name = item["trackName"] as? String else { continue }
            let s = similarity(target, norm(name))
            if best == nil || s > best!.score {
                best = (s, item)
            }
        }
        guard let pick = best?.item,
              let name = pick["trackName"] as? String else {
            throw AppStoreError.notFound(term)
        }

        let desc = (pick["description"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let iconStr = (pick["artworkUrl512"] as? String) ?? (pick["artworkUrl100"] as? String)
        let trackID = (pick["trackId"] as? Int) ?? 0

        return AppStoreResult(
            name: name,
            description: (desc?.isEmpty == false) ? desc : nil,
            iconURL: iconStr.flatMap { URL(string: $0) },
            trackID: trackID
        )
    }

    /// 下載圖示並存成 images/app_<trackId>.png
    static func saveIcon(_ url: URL, trackID: Int) async throws -> String {
        let data = try await get(url)
        let dir = GameStore.baseURL.appendingPathComponent("images", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try data.write(to: dir.appendingPathComponent("app_\(trackID).png"))
        return "images/app_\(trackID).png"
    }

    // MARK: - 工具

    private static func get(_ url: URL) async throws -> Data {
        var r = URLRequest(url: url, timeoutInterval: settings.requestTimeout)
        r.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: r)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw AppStoreError.http(http.statusCode)
        }
        return data
    }

    private static func norm(_ s: String) -> String {
        String(s.lowercased().filter { $0.isLetter || $0.isNumber })
    }

    private static func similarity(_ a: String, _ b: String) -> Double {
        let x = Array(a), y = Array(b)
        if x.isEmpty && y.isEmpty { return 1 }
        if x.isEmpty || y.isEmpty { return 0 }
        var prev = Array(0...y.count)
        for i in 1...x.count {
            var cur = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                cur[j] = x[i - 1] == y[j - 1]
                    ? prev[j - 1]
                    : min(prev[j - 1], prev[j], cur[j - 1]) + 1
            }
            prev = cur
        }
        return 1 - Double(prev[y.count]) / Double(max(x.count, y.count))
    }
}
