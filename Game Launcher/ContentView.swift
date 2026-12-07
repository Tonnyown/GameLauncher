import SwiftUI
import AppKit
import UniformTypeIdentifiers

let cardWidth: CGFloat = 375
let imageHeight: CGFloat = 175

struct EditTarget: Identifiable {
    let id = UUID()
    let item: GameItem
    let isNew: Bool
}

func clamp01(_ v: Double) -> Double {
    min(max(v, 0), 1)
}

/// 封面裁切顯示：以 fill 方式放大，再依 cropX / cropY 決定顯示哪一段（不修改原圖）
struct CroppedCover: View {
    let image: NSImage
    let cropX: Double
    let cropY: Double

    static func displaySize(image: NSImage, frame: CGSize) -> (CGFloat, CGFloat) {
        let iw = max(image.size.width, 1)
        let ih = max(image.size.height, 1)
        let scale = max(frame.width / iw, frame.height / ih)
        return (iw * scale, ih * scale)
    }

    /// 放大後超出框的寬、高，拖曳時用來換算位置
    static func overflow(for image: NSImage, frame: CGSize) -> CGSize {
        let (dw, dh) = displaySize(image: image, frame: frame)
        return CGSize(width: dw - frame.width, height: dh - frame.height)
    }

    var body: some View {
        GeometryReader { geo in
            let (dw, dh) = Self.displaySize(image: image, frame: geo.size)
            let ox = (0.5 - cropX) * (dw - geo.size.width)
            let oy = (0.5 - cropY) * (dh - geo.size.height)
            Image(nsImage: image)
                .resizable()
                .frame(width: dw, height: dh)
                .offset(x: ox, y: oy)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: GameStore
    @State private var target: EditTarget?
    @State private var authItem: GameItem?
    @State private var query = ""


    
    /// 依搜尋字串過濾（顯示名稱或說明，不分大小寫）
    private func matches(_ game: GameItem) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return true }
        return game.name.localizedCaseInsensitiveContains(q)
            || (game.description ?? "").localizedCaseInsensitiveContains(q)
    }

    var favorites: [GameItem] { store.apps.filter { $0.isFavorite && matches($0) } }
    var others: [GameItem] { store.apps.filter { !$0.isFavorite && matches($0) } }
    

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜尋顯示名稱或說明", text: $query)
                    .textFieldStyle(.plain)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("清除")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.gray.opacity(0.25), lineWidth: 1)
            )
            .padding(.horizontal, 20)
            .padding(.top, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !favorites.isEmpty {
                        section("★ 我的最愛（\(favorites.count)）", items: favorites)
                    }
                    section("全部遊戲（\(others.count)）", items: others)

                    if favorites.isEmpty && others.isEmpty {
                        Text("沒有符合「\(query)」的遊戲")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 40)
                    }
                }
                .padding(20)
            }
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
        .sheet(item: $authItem) { game in
            AuthPrompt(game: game,
                onSuccess: {
                    authItem = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        target = EditTarget(item: game, isNew: false)
                    }
                },
                onCancel: { authItem = nil })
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

    /// 上鎖的遊戲要先通過系統驗證才能進入編輯
    private func requestEdit(_ game: GameItem) {
        if game.isLocked {
            authItem = game
        } else {
            target = EditTarget(item: game, isNew: false)
        }
    }
    
    private func section(_ title: String, items: [GameItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.bold()).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: cardWidth), spacing: 16, alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(items) { game in
                    GameCard(game: game) {
                        requestEdit(game)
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

    
    /// 統一大小的圖示按鈕：固定 32×32，圓角底色
    private func iconLabel(_ name: String, tint: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 32, height: 32)
            .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }

    private func iconButton(_ name: String, tint: Color, help: String,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            iconLabel(name, tint: tint)
        }
        .buttonStyle(.plain)
        .help(help)
    }
    
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            
            cover

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(game.name)
                        .font(.title3.bold())
                        .lineLimit(2)
                    if game.isLocked {
                        Image(systemName: "lock.fill")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .help("已上鎖")
                    }
                }

                if let desc = game.description, !desc.isEmpty {
                    Text(desc)
                        .font(.system(size: 17))
                        .foregroundStyle(.secondary)
                        .lineLimit(4)
                }

                Text("啟動 \(game.launch_count ?? 0) 次・最後：\(game.last_launched ?? "從未啟動")")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                // 第一列：★ 與 Steam 靠左，編輯置中，EXE / APP 靠右
                HStack(spacing: 8) {
                    iconButton(game.isFavorite ? "star.fill" : "star",
                               tint: game.isFavorite ? .yellow : .secondary,
                               help: game.isFavorite ? "取消最愛" : "加入最愛") {
                        store.toggleFavorite(id: game.id)
                    }

                    if let appid = game.appid, !appid.isEmpty,
                       let steamURL = URL(string: "https://store.steampowered.com/app/\(appid)") {
                        Link(destination: steamURL) {
                            iconLabel("link", tint: .secondary)
                        }
                        .buttonStyle(.plain)
                        .help("在 Steam 開啟商店頁")
                    }

                    Spacer()

                    iconButton(game.isLocked ? "lock.fill" : "pencil",
                               tint: game.isLocked ? .orange : .secondary,
                               help: game.isLocked ? "編輯（需驗證）" : "編輯") {
                        onEdit()
                    }

                    Spacer()

                    if !game.isLocked {
                        if game.hasEXE {
                            Button("EXE") {
                                store.launchEXE(id: game.id)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.blue)
                            .controlSize(.regular)
                        }
                        if game.hasApp {
                            Button("APP") {
                                store.launchApp(id: game.id)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.gray)
                            .controlSize(.regular)
                        }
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
            CroppedCover(image: img,
                         cropX: game.cropX ?? 0.5,
                         cropY: game.cropY ?? 0.5)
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
    @State private var isDropTargeted = false
    @State private var previewImg: NSImage?
    @State private var dragStart: (Double, Double)?
    let isNew: Bool
    let onClose: () -> Void

    init(game: GameItem, isNew: Bool, onClose: @escaping () -> Void) {
        _draft = State(initialValue: game)
        self.isNew = isNew
        self.onClose = onClose
    }

    /// 目前編輯框中的 AppID（不需要先儲存）
    private var typedAppID: String? {
        let t = (draft.appid ?? "").trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? nil : t
    }

    /// 把 Steam 語言代碼轉成顯示名稱，例如 tchinese -> 繁體中文
    private func langName(_ id: String) -> String {
        steamLanguages.first { $0.id == id }?.label ?? id
    }

    /// 按鈕文字，例如「抓圖＆說明（繁體中文）」或「更新（繁體中文）」
    private var fetchLabel: String {
        let base = typedAppID == nil ? "抓圖＆說明" : "更新"
        return "Steam \(base)"
    }
    /// Steam 商店搜尋頁，搜尋詞留空時用顯示名稱
    private var steamSearchURL: URL {
        var c = URLComponents(string: "https://store.steampowered.com/search/")!
        let term = (draft.search ?? "").trimmingCharacters(in: .whitespaces)
        c.queryItems = [URLQueryItem(name: "term", value: term.isEmpty ? draft.name : term)]
        return c.url ?? URL(string: "https://store.steampowered.com")!
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "新增遊戲" : "編輯遊戲")
                .font(.title2.bold())
                .frame(maxWidth: .infinity, alignment: .center)

            Form {
                Section("鎖定") {
                    Toggle("上鎖（隱藏 EXE / APP 按鈕，編輯需驗證）", isOn: Binding(
                        get: { draft.isLocked },
                        set: { draft.locked = $0 }
                    ))
                }
                
                
                Section("基本資料") {
                    TextField("顯示名稱", text: $draft.name)
                    HStack {
                        TextField("遊戲名稱（\(langName(settings.storeLanguage))）", text: binding(\.search))
                        Button {
                            draft.name = draft.search ?? ""
                        } label: {
                            Image(systemName: "arrow.up.doc")
                        }
                        .buttonStyle(.borderless)
                        .help("複製到顯示名稱")
                        .disabled((draft.search ?? "").isEmpty)
                    }
                    TextField("內容說明（\(langName(settings.descriptionLanguage))）",
                              text: binding(\.description), axis: .vertical)
                        .lineLimit(3...6)

                    HStack {
                        TextField("AppID（純數字）", text: binding(\.appid))
                        Button(fetchLabel) { fetchSteam() }
                            .disabled(busy)
                    }
                    if typedAppID == nil {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("未填 AppID：按「\(fetchLabel)」會用搜尋詞比對。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("也可以到 Steam 商店頁，網址 store.steampowered.com/app/ 後面的數字就是 AppID。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Link("開啟 Steam 搜尋此遊戲", destination: steamSearchURL)
                                .font(.caption)
                        }
                    } else {
                        Text("已填 AppID：按「\(fetchLabel)」會用此 AppID 抓圖與說明")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Section("圖片") {
                    HStack(alignment: .center, spacing: 16) {
                        previewImage
                            .frame(width: cardWidth, height: imageHeight)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(isDropTargeted ? Color.accentColor : Color.gray.opacity(0.25),
                                            lineWidth: isDropTargeted ? 2 : 1)
                            )
                            .contentShape(Rectangle())
                            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                                handleDrop(providers)
                            }
                            .gesture(cropDrag)

                        VStack(alignment: .leading, spacing: 8) {
                            Button("上傳圖片") { pickImage() }
                                .disabled(busy)
                            Button("重設位置") {
                                draft.cropX = nil
                                draft.cropY = nil
                            }
                            .disabled(draft.cropX == nil && draft.cropY == nil)
                            Text("拖曳圖片可調整顯示範圍\n可將圖片拖到左側區域\n支援 JPG、PNG、WEBP、GIF")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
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
        .onAppear { loadPreview() }
    }

    // MARK: - 圖片預覽與拖曳裁切

    @ViewBuilder
    private var previewImage: some View {
        if let img = previewImg {
            CroppedCover(image: img,
                         cropX: draft.cropX ?? 0.5,
                         cropY: draft.cropY ?? 0.5)
        } else {
            Rectangle()
                .fill(Color.gray.opacity(0.15))
                .overlay(Text("無圖片").foregroundStyle(.secondary))
        }
    }

    /// 拖曳預覽圖時，依移動距離換算 cropX / cropY
    private var cropDrag: some Gesture {
        DragGesture()
            .onChanged { v in
                if dragStart == nil {
                    dragStart = (draft.cropX ?? 0.5, draft.cropY ?? 0.5)
                }
                guard let img = previewImg, let start = dragStart else { return }
                let ov = CroppedCover.overflow(for: img,
                                               frame: CGSize(width: cardWidth, height: imageHeight))
                if ov.width > 1 {
                    draft.cropX = clamp01(start.0 - v.translation.width / ov.width)
                }
                if ov.height > 1 {
                    draft.cropY = clamp01(start.1 - v.translation.height / ov.height)
                }
            }
            .onEnded { _ in
                dragStart = nil
            }
    }

    /// 從磁碟載入預覽圖（只在換圖時呼叫，拖曳時不重讀檔案）
    private func loadPreview() {
        if let url = draft.imageURL {
            previewImg = NSImage(contentsOf: url)
        } else {
            previewImg = nil
        }
    }

    /// 所有換圖的入口都經過這裡：更新路徑、重設裁切、重新載入預覽
    private func setImage(_ rel: String) {
        draft.image = rel
        draft.cropX = nil
        draft.cropY = nil
        loadPreview()
    }

    // MARK: - 綁定與選檔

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
            setImage(rel)
        }
    }

    /// 接受拖入的圖片檔
    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            let allowed = ["jpg", "jpeg", "png", "webp", "gif"]
            guard allowed.contains(url.pathExtension.lowercased()) else {
                Task { @MainActor in store.message = "僅支援 JPG、PNG、WEBP、GIF" }
                return
            }
            Task { @MainActor in
                if let rel = store.copyImage(from: url) {
                    setImage(rel)
                }
            }
        }
        return true
    }

    // MARK: - Steam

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
                setImage(r.imageRel)

                var nameNote: String
                if let en = r.englishName, !en.isEmpty {
                    draft.search = en
                    nameNote = "遊戲名稱（\(langName(settings.storeLanguage))）：\(en)"
                } else {
                    nameNote = "Steam 未提供 遊戲名稱（\(langName(settings.storeLanguage))），未變更"
                }

                if let d = r.description, overwriteDesc || (draft.description ?? "").isEmpty {
                    draft.description = d
                }

                let langNote = "說明(\(langName(settings.descriptionLanguage)))"
                if let name = r.matchedName, let score = r.score {
                    status = String(format: "比對到：%@（相似度 %.2f）。%@，%@，請按儲存",
                                    name, score, nameNote, langNote)
                } else {
                    status = "已更新。\(nameNote)，\(langNote)，請按儲存"
                }
            } catch {
                status = ""
                store.message = error.localizedDescription
            }
            busy = false
        }
    }

    // MARK: - 儲存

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



import LocalAuthentication

struct AuthPrompt: View {
    let game: GameItem
    let onSuccess: () -> Void
    let onCancel: () -> Void

    @State private var message = "正在驗證…"
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("需要驗證身分", systemImage: "lock.fill")
                .font(.title3.bold())
            Text(game.name)
                .font(.callout)
                .foregroundStyle(.secondary)

            Text(message)
                .font(.callout)
                .foregroundStyle(failed ? .red : .secondary)

            HStack {
                Spacer()
                Button("取消") { onCancel() }
                    .keyboardShortcut(.cancelAction)
                Button("重試") { authenticate() }
                    .buttonStyle(.borderedProminent)
                    .disabled(!failed)
            }
        }
        .padding(20)
        .frame(width: 380)
        .onAppear { authenticate() }
    }

    /// 使用 macOS 系統驗證：Touch ID、Apple Watch，或登入密碼
    private func authenticate() {
        let context = LAContext()
        var error: NSError?
        let policy: LAPolicy = .deviceOwnerAuthentication

        guard context.canEvaluatePolicy(policy, error: &error) else {
            failed = true
            message = "無法使用系統驗證：\(error?.localizedDescription ?? "未知錯誤")"
            return
        }

        failed = false
        message = "請使用 Touch ID 或輸入登入密碼"
        context.evaluatePolicy(policy, localizedReason: "編輯「\(game.name)」") { success, err in
            DispatchQueue.main.async {
                if success {
                    onSuccess()
                } else {
                    failed = true
                    message = (err as? LAError)?.code == .userCancel
                        ? "已取消驗證"
                        : "驗證失敗，請再試一次"
                }
            }
        }
    }
}

