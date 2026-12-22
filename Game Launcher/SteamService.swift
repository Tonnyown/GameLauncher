import Foundation

enum SteamError: LocalizedError {
    case invalidAppID
    case notFound(String)
    case noCover(String)
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .invalidAppID:
            return tr("steam.err.invalidAppID")
        case .notFound(let t):
            return tr("steam.err.notFound", t)
        case .noCover(let id):
            return tr("steam.err.noCover", id)
        case .http(let code):
            return tr("steam.err.http", code)
        }
    }
}

struct SteamResult {
    let appid: String
    let matchedName: String?
    let score: Double?
    let imageRel: String
    let englishName: String?
    let description: String?
}

@MainActor
enum SteamService {
    private static var settings: AppSettings { AppSettings.shared }

    // MARK: - 公開入口

    static func fetch(appid: String?, searchTerm: String) async throws -> SteamResult {
        if let appid, !appid.isEmpty {
            guard appid.allSatisfy({ $0.isNumber }) else { throw SteamError.invalidAppID }
            let info = try? await details(appid)
            let data = try await cover(appid: appid, officialURL: info?.header)
            let rel = try save(data, appid: appid)
            return SteamResult(appid: appid, matchedName: nil, score: nil,
                               imageRel: rel,
                               englishName: info?.englishName,
                               description: info?.desc)
        }

        let matches = try await findMatches(searchTerm)
        guard !matches.isEmpty else { throw SteamError.notFound(searchTerm) }

        for m in matches.prefix(5) {
            guard let data = try? await cover(appid: m.id, officialURL: nil) else { continue }
            let rel = try save(data, appid: m.id)
            let info = try? await details(m.id)
            return SteamResult(appid: m.id, matchedName: m.name, score: m.score,
                               imageRel: rel,
                               englishName: info?.englishName ?? m.name,
                               description: info?.desc)
        }
        throw SteamError.noCover(matches[0].id)
    }

    // MARK: - Steam API

    private struct Details {
        let header: String?
        let englishName: String?
        let desc: String?
    }

    /// 商店語言取得名稱與封面；說明語言取得說明，沒有則退回商店語言的說明
    private static func details(_ appid: String) async throws -> Details? {
        let store = try? await detailsRaw(appid, lang: settings.storeLanguage, cc: settings.storeCountry)
        let zh = try? await detailsRaw(appid, lang: settings.descriptionLanguage, cc: settings.descriptionCountry)

        guard store != nil || zh != nil else { return nil }

        let zhDesc = zh?.desc
        let desc = (zhDesc?.isEmpty == false) ? zhDesc : store?.desc

        var englishName = store?.englishName
        if englishName == nil || englishName?.isEmpty == true {
            englishName = await storeTitle(appid)
        }

        return Details(header: store?.header, englishName: englishName, desc: desc)
    }

    private static func detailsRaw(_ appid: String, lang: String, cc: String) async throws -> Details? {
        var c = URLComponents(string: "https://store.steampowered.com/api/appdetails/")!
        c.queryItems = [
            URLQueryItem(name: "appids", value: appid),
            URLQueryItem(name: "l", value: lang),
            URLQueryItem(name: "cc", value: cc),
        ]
        let data = try await get(c.url!)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entry = root[appid] as? [String: Any],
              (entry["success"] as? Bool) == true,
              let info = entry["data"] as? [String: Any] else { return nil }

        let desc = (info["short_description"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Details(header: info["header_image"] as? String,
                       englishName: info["name"] as? String,
                       desc: (desc?.isEmpty == false) ? desc : nil)
    }

    /// 從商店頁面 <title> 取得名稱，例如 "Dave the Diver on Steam" -> "Dave the Diver"
    private static func storeTitle(_ appid: String) async -> String? {
        let lang = settings.storeLanguage
        guard let u = URL(string: "https://store.steampowered.com/app/\(appid)/?l=\(lang)"),
              let data = try? await get(u),
              let html = String(data: data, encoding: .utf8),
              let start = html.range(of: "<title>"),
              let end = html.range(of: "</title>", range: start.upperBound..<html.endIndex) else {
            return nil
        }
        var t = String(html[start.upperBound..<end.lowerBound])
        t = t.replacingOccurrences(of: " on Steam", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    private static func search(_ term: String) async throws -> [(id: String, name: String)] {
        var c = URLComponents(string: "https://store.steampowered.com/api/storesearch/")!
        c.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "l", value: settings.storeLanguage),
            URLQueryItem(name: "cc", value: settings.storeCountry),
        ]
        let data = try await get(c.url!)
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let items = root?["items"] as? [[String: Any]] ?? []
        return items.compactMap { item in
            guard let id = item["id"] as? Int, let name = item["name"] as? String else { return nil }
            return (id: String(id), name: name)
        }
    }

    // MARK: - 模糊比對

    private static func findMatches(_ term: String) async throws -> [(id: String, name: String, score: Double)] {
        let threshold = settings.matchThreshold
        let target = norm(term)
        var best: [String: (name: String, score: Double)] = [:]
        var lastError: Error?

        for q in candidates(term) {
            do {
                for item in try await search(q) {
                    let s = similarity(target, norm(item.name))
                    if s >= threshold, s > (best[item.id]?.score ?? 0) {
                        best[item.id] = (name: item.name, score: s)
                    }
                }
            } catch {
                lastError = error
            }
            if best.values.contains(where: { $0.score >= 0.9 }) { break }
        }

        if best.isEmpty, let lastError { throw lastError }
        return best
            .map { (id: $0.key, name: $0.value.name, score: $0.value.score) }
            .sorted { $0.score > $1.score }
    }

    /// 只保留英文、數字與空白；中文字會被換成空白
    private static func candidates(_ term: String) -> [String] {
        let ascii = String(term.map { $0.isASCII ? $0 : Character(" ") })
        let base = ascii.split(separator: " ").joined(separator: " ")
        let words = base.split(separator: " ").map(String.init)
        let beforeSep = base
            .components(separatedBy: CharacterSet(charactersIn: ":-("))
            .first?
            .trimmingCharacters(in: .whitespaces) ?? ""

        let raw = [
            base,
            beforeSep,
            words.prefix(3).joined(separator: " "),
            words.prefix(2).joined(separator: " "),
        ]
        var out: [String] = []
        for v in raw where !v.isEmpty && !out.contains(v) {
            out.append(v)
        }
        return out
    }

    private static func norm(_ s: String) -> String {
        String(s.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
    }

    /// 以 Levenshtein 距離換算成 0~1 的相似度
    private static func similarity(_ a: String, _ b: String) -> Double {
        let x = Array(a), y = Array(b)
        if x.isEmpty && y.isEmpty { return 1 }
        if x.isEmpty || y.isEmpty { return 0 }

        var prev = Array(0...y.count)
        for i in 1...x.count {
            var cur = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                if x[i - 1] == y[j - 1] {
                    cur[j] = prev[j - 1]
                } else {
                    cur[j] = min(prev[j - 1], prev[j], cur[j - 1]) + 1
                }
            }
            prev = cur
        }
        return 1 - Double(prev[y.count]) / Double(max(x.count, y.count))
    }

    // MARK: - 下載與儲存

    private static func cover(appid: String, officialURL: String?) async throws -> Data {
        var urls: [String] = []
        if let officialURL { urls.append(officialURL) }
        urls.append("https://cdn.akamai.steamstatic.com/steam/apps/\(appid)/header.jpg")
        urls.append("https://cdn.akamai.steamstatic.com/steam/apps/\(appid)/capsule_616x353.jpg")

        for s in urls {
            guard let u = URL(string: s) else { continue }
            if let d = try? await get(u), !d.isEmpty { return d }
        }
        throw SteamError.noCover(appid)
    }

    private static func get(_ url: URL) async throws -> Data {
        var r = URLRequest(url: url, timeoutInterval: settings.requestTimeout)
        r.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: r)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw SteamError.http(http.statusCode)
        }
        return data
    }

    private static func save(_ data: Data, appid: String) throws -> String {
        let dir = GameStore.baseURL.appendingPathComponent("images", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try data.write(to: dir.appendingPathComponent("\(appid).jpg"))
        return "images/\(appid).jpg"
    }
}
