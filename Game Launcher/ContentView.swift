import SwiftUI
import AppKit
import UniformTypeIdentifiers

let cardWidth: CGFloat = 340
let imageHeight: CGFloat = 170

struct EditTarget: Identifiable {
    let id = UUID()
    let item: GameItem
    let isNew: Bool
}

struct ContentView: View {
    @EnvironmentObject var store: GameStore
    @State private var target: EditTarget?

    var favorites: [GameItem] { store.apps.filter { $0.isFavorite } }
    var others: [GameItem] { store.apps.filter { !$0.isFavorite } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if !favorites.isEmpty {
                    section("★ 我的最愛（\(favorites.count)）", items: favorites)
                }
                section("全部遊戲（\(others.count)）", items: others)
            }
            .padding(20)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .toolbar {
            Button {
                target = EditTarget(item: GameItem(name: "", link: ""), isNew: true)
            } label: {
                Label("新增", systemImage: "plus")
            }
            Button {
                store.load()
            } label: {
                Label("重新載入", systemImage: "arrow.clockwise")
            }
        }
        .sheet(item: $target) { t in
            EditView(game: t.item, isNew: t.isNew) { target = nil }
                .environmentObject(store)
        }
        .alert("提示", isPresented: Binding(
            get: { store.message != nil },
            set: { if !$0 { store.message = nil } }
        )) {
            Button("好") { store.message = nil }
        } message: {
            Text(store.message ?? "")
        }
    }

    private func section(_ title: String, items: [GameItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.bold()).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: cardWidth), spacing: 16, alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(items) { game in
                    GameCard(game: game) {
                        target = EditTarget(item: game, isNew: false)
                    }
                }
            }
        }
    }
}

struct GameCard: View {
    @EnvironmentObject var store: GameStore
    let game: GameItem
    let onEdit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            cover

            VStack(alignment: .leading, spacing: 10) {
                Text(game.name)
                    .font(.title3.bold())
                    .lineLimit(2)

                if let desc = game.description, !desc.isEmpty {
                    Text(desc)
                        .font(.system(size: 17))
                        .foregroundStyle(.secondary)
                        .lineLimit(4)
                }

                Text("啟動 \(game.launch_count ?? 0) 次・最後：\(game.last_launched ?? "從未啟動")")
                    .font(.callout)
                    .foregroundStyle(.secondary)

 
                // 第一列：★ 與 Steam 靠左，編輯置中，啟動按鈕靠右
                HStack(spacing: 10) {
                    Button {
                        store.toggleFavorite(id: game.id)
                    } label: {
                        Text(game.isFavorite ? "★" : "☆").font(.title2)
                    }
                    .buttonStyle(.borderless)
                    .help(game.isFavorite ? "取消最愛" : "加入最愛")

                    if let appid = game.appid, !appid.isEmpty,
                       let steamURL = URL(string: "https://store.steampowered.com/app/\(appid)") {
                        Link(destination: steamURL) {
                            Image(systemName: "link").font(.title3)
                        }
                        .buttonStyle(.bordered)
                        .help("在 Steam 開啟商店頁")
                    }

                    Spacer()

                    Button {
                        onEdit()
                    } label: {
                        Image(systemName: "pencil").font(.title3)
                    }
                    .buttonStyle(.bordered)
                    .help("編輯")

                    Spacer()

                    if game.hasEXE {
                        Button("EXE") {
                            store.launchEXE(id: game.id)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)
                        .controlSize(.large)
                    }
                    if game.hasApp {
                        Button("APP") {
                            store.launchApp(id: game.id)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.gray)
                        .controlSize(.large)
                    }
                }
            }
            .padding(14)
        }
        .frame(width: cardWidth, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.gray.opacity(0.25), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
    }

    @ViewBuilder
    private var cover: some View {
        if let url = game.imageURL, let img = NSImage(contentsOf: url) {
            Image(nsImage: img)
                .resizable()
                .scaledToFill()
                .frame(width: cardWidth, height: imageHeight)
                .clipped()
        } else {
            Rectangle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: cardWidth, height: imageHeight)
                .overlay(Text("無圖片").foregroundStyle(.secondary))
        }
    }
}

struct EditView: View {
    @EnvironmentObject var store: GameStore
    @ObservedObject private var settings = AppSettings.shared
    @State private var draft: GameItem
    @State private var busy = false
    @State private var status = ""
    let isNew: Bool
    let onClose: () -> Void

    init(game: GameItem, isNew: Bool, onClose: @escaping () -> Void) {
        _draft = State(initialValue: game)
        self.isNew = isNew
        self.onClose = onClose
    }

    @ViewBuilder
    private var previewImage: some View {
        if let url = draft.imageURL, let img = NSImage(contentsOf: url) {
            Image(nsImage: img)
                .resizable()
                .scaledToFill()
        } else {
            Rectangle()
                .fill(Color.gray.opacity(0.15))
                .overlay(Text("無圖片").foregroundStyle(.secondary))
        }
    }
    
    /// 把 Steam 語言代碼轉成顯示名稱，例如 tchinese -> 繁體中文
    private func langName(_ id: String) -> String {
        steamLanguages.first { $0.id == id }?.label ?? id
    }
    
    /// 目前編輯框中的 AppID（不需要先儲存）
    private var typedAppID: String? {
        let t = (draft.appid ?? "").trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? nil : t
    }

    /// 按鈕文字，例如「抓圖＆說明（繁體中文）」或「更新（繁體中文）」
    private var fetchLabel: String {
        let base = typedAppID == nil ? "抓圖＆說明" : "更新"
        return "\(base)（\(langName(settings.descriptionLanguage))）"
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "新增遊戲" : "編輯遊戲")
                .font(.title2.bold())
                .frame(maxWidth: .infinity, alignment: .center)

            Form {
                
                Section("基本資料") {
                    TextField("名稱", text: $draft.name)
                    TextField("搜尋詞（\(langName(settings.storeLanguage))）", text: binding(\.search))
                    TextField("說明（\(langName(settings.descriptionLanguage))）",
                              text: binding(\.description), axis: .vertical)
                        .lineLimit(3...6)
                }
                Section("圖片") {
                    HStack(alignment: .center, spacing: 16) {
                        previewImage
                            .frame(width: 280, height: 140)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.gray.opacity(0.25), lineWidth: 1)
                            )

                        VStack(alignment: .leading, spacing: 8) {
                            Button("上傳圖片") { pickImage() }
                                .disabled(busy)
                            Text("支援 JPG、PNG、WEBP、GIF")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                
                

                Section("Steam") {
                    HStack {
                        TextField("Steam AppID（純數字）", text: binding(\.appid))
                        Button(fetchLabel) { fetchSteam() }
                            .disabled(busy)
                    }
                    Text(typedAppID == nil
                         ? "未填 AppID：按「\(fetchLabel)」會用搜尋詞比對"
                         : "已填 AppID：按「\(fetchLabel)」會用此 AppID 抓圖與說明")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("PC 遊戲（CrossOver）") {
                    HStack {
                        TextField("EXE 完整路徑", text: binding(\.exe))
                        Button("選擇…") { pickEXE() }
                    }
                    TextField("Bottle 名稱（留空預設 Steam）", text: binding(\.bottle))
                }

                Section("Mac App（.app）") {
                    HStack {
                        TextField(".app 完整路徑（可留空）", text: $draft.link)
                        Button("選擇…") { pickApp() }
                    }
                }


            }
            .formStyle(.grouped)

            if busy || !status.isEmpty {
                HStack(spacing: 8) {
                    if busy { ProgressView().controlSize(.small) }
                    Text(status)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }

            // 底部按鈕置中
            HStack(spacing: 14) {
                if !isNew {
                    Button("刪除", role: .destructive) {
                        store.delete(id: draft.id)
                        onClose()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .disabled(busy)
                }
                Button("取消") { onClose() }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                Button("儲存") { save() }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                    .controlSize(.large)
                    .disabled(busy)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(24)
        .frame(width: 680, height: 640)
    }

    private func binding(_ keyPath: WritableKeyPath<GameItem, String?>) -> Binding<String> {
        Binding(
            get: { draft[keyPath: keyPath] ?? "" },
            set: { draft[keyPath: keyPath] = $0 }
        )
    }

    private func pickEXE() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "exe") ?? .data]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        draft.exe = url.path
        if draft.name.isEmpty {
            draft.name = url.deletingPathExtension().lastPathComponent
        }
    }

    private func pickApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        draft.link = url.path
        if draft.name.isEmpty {
            draft.name = url.deletingPathExtension().lastPathComponent
        }
    }

    private func pickImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let rel = store.copyImage(from: url) {
            draft.image = rel
        }
    }

    /// 有 AppID（編輯框中的值）：用它抓圖，說明以 Steam 為準。
    /// 無 AppID：用搜尋詞比對，說明只在目前為空時填入。
    private func fetchSteam() {
        let appid = typedAppID
        if let appid, !appid.allSatisfy({ $0.isNumber }) {
            store.message = "AppID 必須是純數字"
            return
        }

        let search = (draft.search ?? "").trimmingCharacters(in: .whitespaces)
        let term = search.isEmpty ? draft.name : search
        guard !term.isEmpty || appid != nil else {
            store.message = "請先填入名稱、搜尋詞或 AppID"
            return
        }

        let overwriteDesc = appid != nil
        busy = true
        status = appid != nil ? "使用 AppID \(appid!) 抓取中…" : "依搜尋詞比對 Steam 中…"

        Task {
            do {
                let r = try await SteamService.fetch(appid: appid, searchTerm: term)
                draft.appid = r.appid
                draft.image = r.imageRel

                var nameNote: String
                if let en = r.englishName, !en.isEmpty {
                    draft.search = en
                    nameNote = "英文名：\(en)"
                } else {
                    nameNote = "Steam 未提供英文名，搜尋詞未變更"
                }

                if let d = r.description, overwriteDesc || (draft.description ?? "").isEmpty {
                    draft.description = d
                }

                let langNote = "說明語言：\(langName(settings.descriptionLanguage))"
                if let name = r.matchedName, let score = r.score {
                    status = String(format: "比對到：%@（相似度 %.2f）。%@，%@，請按儲存",
                                    name, score, nameNote, langNote)
                } else {
                    status = "已更新圖片與說明。\(nameNote)，\(langNote)，請按儲存"
                }
            } catch {
                status = ""
                store.message = error.localizedDescription
            }
            busy = false
        }
    }

    private func save() {
        var item = draft
        item.name = item.name.trimmingCharacters(in: .whitespaces)
        item.link = item.link.trimmingCharacters(in: .whitespaces)
        item.exe = clean(item.exe)
        item.bottle = clean(item.bottle)
        item.search = clean(item.search)
        item.description = clean(item.description)
        item.appid = clean(item.appid)

        guard !item.name.isEmpty else {
            store.message = "名稱不可為空"
            return
        }
        guard item.hasEXE || item.hasApp else {
            store.message = "請至少填入 EXE 或 .app 路徑"
            return
        }
        if let appid = item.appid, !appid.allSatisfy({ $0.isNumber }) {
            store.message = "AppID 必須是純數字，或留空"
            return
        }

        var warnings: [String] = []
        if item.hasEXE, !FileManager.default.fileExists(atPath: item.expandedExe) {
            warnings.append("EXE 路徑不存在")
        }
        if item.hasApp, !FileManager.default.fileExists(atPath: item.expandedLink) {
            warnings.append(".app 路徑不存在")
        }
        if !warnings.isEmpty {
            store.message = "注意：\(warnings.joined(separator: "、"))，已照樣儲存。"
        }

        store.commit(item, isNew: isNew)
        onClose()
    }

    private func clean(_ s: String?) -> String? {
        let t = (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
