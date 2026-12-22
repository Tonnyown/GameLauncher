import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers
import LocalAuthentication

let cardWidth: CGFloat = 375
let imageHeight: CGFloat = 175
let cardHeight: CGFloat = 395

struct EditTarget: Identifiable {
    let id = UUID()
    let item: GameItem
    let isNew: Bool
    var autoFetch: Bool = false
}

func clamp01(_ v: Double) -> Double {
    min(max(v, 0), 1)
}

enum NavDir { case up, down, left, right }

/// 量測視窗寬度
struct WidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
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

// MARK: - 主視窗

struct ContentView: View {
    @EnvironmentObject var store: GameStore
    @ObservedObject private var settings = AppSettings.shared

    @State private var target: EditTarget?
    @State private var authItem: GameItem?
    @State private var dupItem: GameItem?
    @State private var pendingDrop: GameItem?
    @State private var exePick: ExePick?
    @State private var batchDrafts: [ImportDraft]?
    @State private var query = ""
    @State private var tagFilter: Set<String> = []

    // 導覽與版面
    @State private var focusedID: UUID?
    @State private var gridCols = 3
    @State private var windowWidth: CGFloat = 1200
    @State private var windowHeight: CGFloat = 800
    @State private var viewportHeight: CGFloat = 800
    @State private var scrollPos = ScrollPosition(edge: .top)
    @State private var panelRotation = 0
    @FocusState private var listFocused: Bool

    // 計時器
    ///private let rotateTicker = Timer.publish(every: 5, on: .main, in: .common).autoconnect()
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    @State private var lastActivity = Date()
    @State private var modalOpen = false

    /// 每欄最小寬度（含卡片），欄數依此整數計算
    private let minColumnWidth: CGFloat = 400

    // MARK: 版面計算

    private var contentWidth: CGFloat { max(0, windowWidth - 40) }

    /// 一般卡片寬度：依欄數平均分配
    private var gridCardWidth: CGFloat {
        let cols = CGFloat(max(1, gridCols))
        let gaps = (cols - 1) * 16
        return max(0, (contentWidth - gaps) / cols)
    }

    /// 焦點面板高度：視窗 40%，最高 450
    private var panelHeight: CGFloat {
        min(450, windowHeight * 0.4)
    }

    /// 網格每一列（含間距）的高度，用於翻頁
    private var gridRowHeight: CGFloat {
        cardHeight + 20 + 16
    }

    // MARK: 篩選與排序

    /// 所有遊戲使用過的標籤，依出現次數由多到少
    private var allTags: [String] {
        var counts: [String: Int] = [:]
        for game in store.apps where !game.isHidden || settings.showHiddenNow {
            for tag in game.tags ?? [] {
                counts[tag, default: 0] += 1
            }
        }
        return counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .map(\.key)
    }

    /// 隱藏的遊戲除非暫時顯示，否則不參與；搜尋比對名稱或說明（不分大小寫）；標籤為交集條件
    private func matches(_ game: GameItem) -> Bool {
        if game.isHidden && !settings.showHiddenNow { return false }
        if !tagFilter.isEmpty, !Set(game.tags ?? []).isSuperset(of: tagFilter) {
            return false
        }
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return true }
        return game.name.localizedCaseInsensitiveContains(q)
            || (game.description ?? "").localizedCaseInsensitiveContains(q)
    }

    var favorites: [GameItem] {
        store.apps.filter { $0.isFavorite && matches($0) }
    }

    /// 全部遊戲：NEW 置頂，其餘依第一個標籤排序（單次遍歷）
    var others: [GameItem] {
        var fresh: [GameItem] = []
        var older: [GameItem] = []
        for game in store.apps where !game.isFavorite && matches(game) {
            if game.isNew { fresh.append(game) } else { older.append(game) }
        }
        let sortedOlder = older.sorted {
            ($0.tags?.first ?? "~") < ($1.tags?.first ?? "~")
        }
        return fresh + sortedOlder
    }

    /// 導覽用的分區（最愛、全部遊戲），與畫面順序一致
    private var navSections: [[GameItem]] {
        [favorites, others].filter { !$0.isEmpty }
    }

    private func layoutRows(_ items: [GameItem]) -> [[GameItem]] {
        let cols = max(1, settings.gridColumns)
        return stride(from: 0, to: items.count, by: cols).map {
            Array(items[$0..<min($0 + cols, items.count)])
        }
    }

    private func allGridRows() -> [[GameItem]] {
        navSections.flatMap { layoutRows($0) }
    }

    // MARK: 焦點面板

    /// 面板目前顯示的項目：依 panelRotation 在所有項目中輪播
    /// 面板項目：每次輪播隨機挑選，兩格不重複，且與上一輪不同
    @State private var panelPicks: [UUID] = []
    @State private var panelHistory: [[UUID]] = []   // 已顯示過的組合
    @State private var panelIndex: Int = -1          // 目前位於歷史的哪一筆；-1 表示最新

    private var panelGames: [GameItem] {
        let flat = navSections.flatMap { $0 }
        let count = min(panelCount, flat.count)
        guard count > 0 else { return [] }
        let byID = Dictionary(uniqueKeysWithValues: flat.map { ($0.id, $0) })
        let picked = panelPicks.compactMap { byID[$0] }
        return picked.count == count ? picked : []
    }


    
    /// 前進：若處於歷史中間，先走向歷史下一筆；否則隨機抽新的一組
    private func panelNext() {
        if panelIndex >= 0, panelIndex < panelHistory.count - 1 {
            panelIndex += 1
            panelPicks = panelHistory[panelIndex]
            return
        }
        // 抽新組
        let flat = navSections.flatMap { $0 }
        guard !flat.isEmpty else { panelPicks = []; return }
        let count = min(panelCount, flat.count)
        let previous = Set(panelPicks)
        var pool = flat.filter { !previous.contains($0.id) }
        if pool.count < count { pool = flat }
        let picks = Array(pool.shuffled().prefix(count)).map(\.id)

        panelPicks = picks
        panelHistory.append(picks)
        if panelHistory.count > 50 { panelHistory.removeFirst() }
        panelIndex = -1
    }

    /// 回放：回到上一組（歷史中往前）
    private func panelPrev() {
        guard panelHistory.count >= 2 else { return }
        if panelIndex == -1 {
            panelIndex = panelHistory.count - 2
        } else if panelIndex > 0 {
            panelIndex -= 1
        } else {
            return
        }
        panelPicks = panelHistory[panelIndex]
    }
    
    /// 面板可同時顯示的格數：兩格需要的寬度超過可視區域時減為一格
    private var panelCount: Int {
        let twoCellWidth: CGFloat = 900 + 12   // 與 FocusPanel 的 maxPanelWidth 與間距一致
        let available = contentWidth
        return available >= twoCellWidth ? 2 : 1
    }

    // MARK: 焦點與鍵盤

    /// 焦點不存在（例如被搜尋過濾掉）時，移到第一筆
    private func ensureFocus() {
        let all = navSections.flatMap { $0 }
        if let id = focusedID, all.contains(where: { $0.id == id }) { return }
        focusedID = all.first?.id
    }

    /// 點擊卡片或橫列時設為焦點，並讓列表接受鍵盤輸入
    private func focusItem(_ id: UUID) {
        focusedID = id
        listFocused = true
    }

    private func setFocus(_ id: UUID) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            if let fi = navSections.flatMap({ $0 }).firstIndex(where: { $0.id == id }) {
                panelRotation = fi
            }
            focusedID = id
        }
    }

    private func markActivity() {
        lastActivity = Date()
    }

    /// 方向鍵：橫列依清單順序；網格依實際排版
    private func move(_ dir: NavDir) {
        if settings.listLayout {
            let flat = navSections.flatMap { $0 }
            guard !flat.isEmpty else { return }
            guard let id = focusedID,
                  let fi = flat.firstIndex(where: { $0.id == id }) else {
                setFocus(flat[0].id)
                return
            }
            switch dir {
            case .up:   if fi > 0 { setFocus(flat[fi - 1].id) }
            case .down: if fi + 1 < flat.count { setFocus(flat[fi + 1].id) }
            default:    break
            }
            return
        }

        let rows = allGridRows()
        guard !rows.isEmpty else { return }
        guard let id = focusedID,
              let r = rows.firstIndex(where: { row in row.contains { $0.id == id } }),
              let c = rows[r].firstIndex(where: { $0.id == id }) else {
            setFocus(rows[0][0].id)
            return
        }

        switch dir {
        case .left:
            if c > 0 { setFocus(rows[r][c - 1].id) }
        case .right:
            if c + 1 < rows[r].count { setFocus(rows[r][c + 1].id) }
        case .up:
            if r > 0 {
                let row = rows[r - 1]
                setFocus(row[min(c, row.count - 1)].id)
            }
        case .down:
            if r + 1 < rows.count {
                let row = rows[r + 1]
                setFocus(row[min(c, row.count - 1)].id)
            }
        }
    }

    /// 橫列：Home / End 依焦點
    private func jumpToFocusEdge(first: Bool) {
        let flat = navSections.flatMap { $0 }
        guard let target = first ? flat.first : flat.last else { return }
        setFocus(target.id)
    }

    /// 橫列：Page Up / Page Down 依焦點移動約 6 筆
    private func pageByFocus(_ dir: NavDir) {
        let flat = navSections.flatMap { $0 }
        guard !flat.isEmpty else { return }
        guard let id = focusedID,
              let fi = flat.firstIndex(where: { $0.id == id }) else {
            setFocus(flat[0].id)
            return
        }
        let next = dir == .down ? min(fi + 6, flat.count - 1) : max(fi - 6, 0)
        setFocus(flat[next].id)
    }

    /// 網格 Home / End：直接捲到頂端或底端
    private func gridJump(first: Bool) {
        withAnimation(.easeInOut(duration: 0.3)) {
            scrollPos.scrollTo(edge: first ? .top : .bottom)
        }
    }

    /// 網格 Page Up / Page Down：依視窗高度直接設定捲動偏移
    private func gridPage(_ dir: NavDir) {
        let pageHeight = max(gridRowHeight, viewportHeight - gridRowHeight)
        let current = scrollPos.point?.y ?? 0
        let delta = dir == .down ? pageHeight : -pageHeight
        let newY = max(0, current + delta)
        withAnimation(.easeInOut(duration: 0.3)) {
            scrollPos.scrollTo(y: newY)
        }
    }

    /// Home / End / Page 的統一入口
    private func navHome(first: Bool) {
        if settings.listLayout { jumpToFocusEdge(first: first) } else { gridJump(first: first) }
    }

    private func navPage(_ dir: NavDir) {
        if settings.listLayout { pageByFocus(dir) } else { gridPage(dir) }
    }

    /// Enter：Full 版優先 EXE，否則 APP；上鎖或沒有可啟動項目時提示音
    private func activateFocused() {
        guard let id = focusedID,
              let game = store.apps.first(where: { $0.id == id }),
              !game.isLocked else {
            NSSound.beep()
            return
        }
        #if FULL_VERSION
        if game.hasEXE {
            store.launchEXE(id: id)
            return
        }
        #endif
        if game.hasApp {
            store.launchApp(id: id)
            return
        }
        NSSound.beep()
    }

    // MARK: 自動循環

    /// 每秒檢查：開關開啟、非彈窗狀態，且閒置時間達到設定秒數，就同時移動焦點並隨機換面板
    private func autoCycleTick() {
        guard settings.autoCycleEnabled, !modalOpen else { return }
        let idle = Date().timeIntervalSince(lastActivity)
        guard idle >= settings.autoCycleSeconds else { return }

        // 移動焦點到下一個項目
        let flat = navSections.flatMap { $0 }
        if !flat.isEmpty {
            let nextIndex: Int
            if let id = focusedID, let fi = flat.firstIndex(where: { $0.id == id }) {
                nextIndex = (fi + 1) % flat.count
            } else {
                nextIndex = 0
            }
            setFocus(flat[nextIndex].id)
        }

        // 隨機換面板項目
        panelNext()
        lastActivity = Date()
    }

    // MARK: 畫面

    var body: some View {
        listArea
            .background(Color(nsColor: .windowBackgroundColor))
            .background(sizeReader)
            .onPreferenceChange(WindowSizeKey.self) { s in
                updateLayout(size: s)
            }
            .onAppear {
                DispatchQueue.main.async {
                    ensureFocus()
                    listFocused = true
                    if panelPicks.isEmpty { panelNext() }
                }
            }
            .onChange(of: query) { _, _ in
                DispatchQueue.main.async { ensureFocus() }
            }
            .onChange(of: tagFilter) { _, _ in
                DispatchQueue.main.async { ensureFocus() }
            }
            .onChange(of: store.apps.count) { _, _ in
                DispatchQueue.main.async {
                    ensureFocus()
                    panelNext()
                }
                StorageCache.clear()
            }
            .onChange(of: settings.listLayout) { _, _ in
                DispatchQueue.main.async { ensureFocus() }
            }
            .onChange(of: target?.id) { _, _ in
                modalOpen = target != nil || authItem != nil
            }
            .onChange(of: authItem?.id) { _, _ in
                modalOpen = target != nil || authItem != nil
            }
            .onReceive(NotificationCenter.default.publisher(for: .openAddWithApp)) { note in
                if let url = note.object as? URL { openAddEditor(dropped: url) }
            }
            .onReceive(NotificationCenter.default.publisher(for: .modalState)) { note in
                modalOpen = (note.object as? Bool) ?? false
            }
            .onReceive(ticker) { _ in autoCycleTick() }
            ///.onReceive(rotateTicker) { _ in panelNext() }
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                handleAppDrop(providers)
            }
            .toolbar { toolbarContent }
            .sheet(isPresented: Binding(
                get: { batchDrafts != nil },
                set: { if !$0 { batchDrafts = nil } }
            )) {
                BatchImportSheet(
                    drafts: Binding(
                        get: { batchDrafts ?? [] },
                        set: { batchDrafts = $0 }
                    ),
                    onCommit: { commitBatch() },
                    onCancel: { batchDrafts = nil }
                )
                .environmentObject(store)
            }
            .sheet(item: $target) { t in
                EditView(game: t.item, isNew: t.isNew, autoFetch: t.autoFetch) { target = nil }
                    .environmentObject(store)
            }
            .sheet(item: $exePick) { pick in
                ExePickerSheet(
                    folder: pick.folder,
                    exes: pick.exes,
                    onPick: { exe in
                        exePick = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            openEditorForFolder(pick.folder, exe: exe)
                        }
                    },
                    onCancel: { exePick = nil }
                )
            }
            .sheet(item: $authItem) { game in
                authSheet(for: game)
            }
            .alert(tr("alert.title"), isPresented: messageBinding) {
                Button(tr("alert.ok")) { store.message = nil }
            } message: {
                Text(store.message ?? "")
            }
            .alert(tr("dup.title"), isPresented: dupBinding) {
                dupButtons
            } message: {
                Text(tr("dup.message", dupItem?.name ?? ""))
            }
    }

    /// 量測整個視窗尺寸，延後寫入狀態
    private var sizeReader: some View {
        GeometryReader { geo in
            Color.clear.preference(key: WindowSizeKey.self, value: geo.size)
        }
    }

    private func updateLayout(size s: CGSize) {
        guard s.width > 0 else { return }
        DispatchQueue.main.async {
            let oldCount = panelCount
            if abs(s.width - windowWidth) > 0.5 { windowWidth = s.width }
            if abs(s.height - windowHeight) > 0.5 { windowHeight = s.height }
            if panelCount != oldCount { panelNext() }
        }
    }

    private var listArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                listBody
            }
            .scrollPosition($scrollPos)
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onChange(of: geo.size.height, initial: true) { _, h in
                            DispatchQueue.main.async { viewportHeight = h }
                        }
                }
            )
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    searchBar

                    if !panelGames.isEmpty {
                        FocusPanel(games: panelGames,
                                   height: panelHeight,
                                   canGoBack: panelIndex > 0 || (panelIndex == -1 && panelHistory.count >= 2),
                                   onPrev: { markActivity(); panelPrev() },
                                   onNext: { markActivity(); panelNext() },
                                   onFocus: { focusItem($0) },
                                   onEdit: { requestEdit($0) })
                    }
                    
                }
                .background(.bar)
            }
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .onChange(of: focusedID) { _, newValue in
                guard let target = newValue else { return }
                DispatchQueue.main.async {
                    proxy.scrollTo(target, anchor: .top)
                }
            }
            .onKeyPress(phases: .down) { _ in
                markActivity()
                return .ignored
            }
            .onKeyPress(.upArrow) { move(.up); return .handled }
            .onKeyPress(.downArrow) { move(.down); return .handled }
            .onKeyPress(.leftArrow) { move(.left); return .handled }
            .onKeyPress(.rightArrow) { move(.right); return .handled }
            .onKeyPress(.return) { activateFocused(); return .handled }
            .onKeyPress(.home) { navHome(first: true); return .handled }
            .onKeyPress(.end) { navHome(first: false); return .handled }
            .onKeyPress(.pageDown) { navPage(.down); return .handled }
            .onKeyPress(.pageUp) { navPage(.up); return .handled }
        }
    }

    private var listBody: some View {
        let favs = favorites
        let rest = others
        return LazyVStack(alignment: .leading, spacing: 20) {
            if !favs.isEmpty {
                section(tr("section.favorites", favs.count), items: favs)
            }
            section(tr("section.all", rest.count), items: rest)
            if favs.isEmpty && rest.isEmpty {
                emptyMessageView
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 20)
    }

    private var emptyMessageView: some View {
        Text(query.isEmpty ? tr("empty.none") : tr("empty.noMatch", query))
            .font(.title2)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 40)
    }

    private var searchBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.title3)
                    .foregroundStyle(.secondary)

                TextField(tr("search.placeholder"), text: $query)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .onKeyPress(.downArrow) {
                        listFocused = true
                        ensureFocus()
                        return .handled
                    }

                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(tr("help.clear"))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.gray.opacity(0.25), lineWidth: 1)
            )
            .padding(.horizontal, 20)
            .padding(.top, 12)

            if !tagFilter.isEmpty {
                tagFilterBar
            }
        }
    }

    private var tagFilterBar: some View {
        HStack(spacing: 8) {
            ForEach(tagFilter.sorted(), id: \.self) { tag in
                Button {
                    tagFilter.remove(tag)
                } label: {
                    HStack(spacing: 6) {
                        Text(tag)
                        Image(systemName: "xmark.circle.fill")
                    }
                    .font(.callout)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.accentColor.opacity(0.2), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    // MARK: 工具列

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem {
            Menu {
                if allTags.isEmpty {
                    Text(tr("filter.noTags"))
                } else {
                    ForEach(allTags, id: \.self) { tag in
                        Button {
                            if tagFilter.contains(tag) {
                                tagFilter.remove(tag)
                            } else {
                                tagFilter.insert(tag)
                            }
                        } label: {
                            if tagFilter.contains(tag) {
                                Label(tag, systemImage: "checkmark")
                            } else {
                                Text(tag)
                            }
                        }
                    }
                    Divider()
                    Button(tr("filter.clear")) { tagFilter.removeAll() }
                        .disabled(tagFilter.isEmpty)
                }
            } label: {
                Label(tagFilter.isEmpty
                      ? tr("filter.tags")
                      : tr("filter.tagsCount", tagFilter.count),
                      systemImage: "tag")
            }
            .help(tr("filter.help"))
        }

        ToolbarItem {
            Picker(tr("grid.cols"), selection: $settings.gridColumns) {
                ForEach(1...4, id: \.self) { n in
                    Text(tr("grid.cols.n", n)).tag(n)
                }
            }
            .help(tr("grid.cols"))
        }
/*
        ToolbarItem {
            Picker(tr("toolbar.layout"), selection: $settings.listLayout) {
                Label(tr("layout.grid"), systemImage: "square.grid.2x2").tag(false)
                Label(tr("layout.list"), systemImage: "list.bullet").tag(true)
            }
            .pickerStyle(.segmented)
            .help(tr("help.layout"))
        }
*/
        ToolbarItem {
            Menu {
                Button { store.exportBackupZip() } label: {
                    Label(tr("toolbar.backup"), systemImage: "square.and.arrow.up")
                }
                Button { store.importBackupZip() } label: {
                    Label(tr("toolbar.restore"), systemImage: "square.and.arrow.down")
                }
                Divider()
                Button(role: .destructive) { store.clearAllData() } label: {
                    Label(tr("toolbar.clearData"), systemImage: "trash")
                }
            } label: {
                Label(tr("toolbar.data"), systemImage: "externaldrive")
            }
            .help(tr("help.data"))
        }

        ToolbarItem {
            Button { store.load() } label: {
                Label(tr("toolbar.reload"), systemImage: "arrow.clockwise")
            }
        }

        ToolbarItem {
            Button {
                target = EditTarget(item: GameItem(name: "", link: ""), isNew: true)
            } label: {
                Label(tr("toolbar.add"), systemImage: "plus")
            }
        }
    }

    // MARK: 對話框綁定

    private var messageBinding: Binding<Bool> {
        Binding(
            get: { store.message != nil },
            set: { if !$0 { store.message = nil } }
        )
    }

    private var dupBinding: Binding<Bool> {
        Binding(
            get: { dupItem != nil },
            set: { if !$0 { dupItem = nil; pendingDrop = nil } }
        )
    }

    @ViewBuilder
    private var dupButtons: some View {
        Button(tr("dup.openExisting")) {
            if let existing = dupItem {
                target = EditTarget(item: existing, isNew: false)
            }
            dupItem = nil
            pendingDrop = nil
        }
        Button(tr("dup.addAnyway")) {
            if let newItem = pendingDrop {
                target = EditTarget(item: newItem, isNew: true)
            }
            dupItem = nil
            pendingDrop = nil
        }
        Button(tr("common.cancel"), role: .cancel) {
            dupItem = nil
            pendingDrop = nil
        }
    }

    private func authSheet(for game: GameItem) -> some View {
        AuthPrompt(game: game,
                   onSuccess: {
                       authItem = nil
                       DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                           target = EditTarget(item: game, isNew: false)
                       }
                   },
                   onCancel: { authItem = nil })
    }

    // MARK: 動作

    /// 上鎖的遊戲要先通過系統驗證才能進入編輯
    private func requestEdit(_ game: GameItem) {
        if game.isLocked {
            authItem = game
        } else {
            target = EditTarget(item: game, isNew: false)
        }
    }

    /// 拖入多個項目：.app 逐一開啟新增；資料夾與 .exe 進入批次導入
    private func handleAppDrop(_ providers: [NSItemProvider]) -> Bool {
        guard !providers.isEmpty else { return false }
        let group = DispatchGroup()
        var urls: [URL] = []
        let lock = NSLock()

        for provider in providers {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url {
                    lock.lock(); urls.append(url); lock.unlock()
                }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            Task { @MainActor in routeDropped(urls) }
        }
        return true
    }

    /// 依類型分流：單一項目走原本流程；多個或資料夾進入批次
    @MainActor
    private func routeDropped(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        if urls.count == 1 {
            openAddEditor(dropped: urls[0])
            return
        }
        for app in urls where app.pathExtension.lowercased() == "app" {
            openAddEditor(dropped: app)
        }
        let rest = urls.filter { $0.pathExtension.lowercased() != "app" }
        guard !rest.isEmpty else { return }
        #if FULL_VERSION
        guard settings.crossOverEnabled else {
            store.message = tr("drop.exeDisabled")
            return
        }
        batchImport(rest)
        #else
        store.message = tr("drop.unsupported")
        #endif
    }

    /// 掃描並開啟批次預覽，依序比對 Steam
    @MainActor
    private func batchImport(_ items: [URL]) {
        let folders = items.map { url -> URL in
            url.pathExtension.lowercased() == "exe" ? url.deletingLastPathComponent() : url
        }
        let unique = Array(Set(folders)).sorted { $0.path < $1.path }
        batchDrafts = BatchImporter.scan(unique)
        Task { await runBatchMatching() }
    }

    @MainActor
    private func runBatchMatching() async {
        guard let initial = batchDrafts else { return }
        for index in initial.indices {
            guard let current = batchDrafts?[index] else { continue }
            if current.status == .needsChoice || current.status == .noExe { continue }
            let updated = await BatchImporter.matchSteam(current)
            if batchDrafts?.indices.contains(index) == true {
                batchDrafts?[index] = updated
            }
            try? await Task.sleep(nanoseconds: 1_200_000_000)
        }
    }

    /// 把有勾選且有執行檔的草稿寫入 games.json，已存在的路徑略過
    @MainActor
    private func commitBatch() {
        guard let drafts = batchDrafts else { return }
        var added = 0, skipped = 0
        for d in drafts where d.included {
            guard let exe = d.exe else { skipped += 1; continue }
            if store.apps.contains(where: { $0.expandedExe == exe.path }) {
                skipped += 1
                continue
            }
            var item = GameItem(name: d.name, link: "")
            item.exe = exe.path
            item.gameDir = d.folder.standardizedFileURL.path
            item.search = d.searchTerm
            item.appid = d.appid
            item.tags = d.tags.isEmpty ? nil : d.tags
            store.commit(item, isNew: true)
            added += 1
        }
        batchDrafts = nil
        store.message = tr("batch.done", added, skipped)
    }

    /// 依拖入的項目類型預填新增視窗；已存在相同路徑時改為詢問
    @MainActor
    func openAddEditor(dropped url: URL) {
        let ext = url.pathExtension.lowercased()

        if ext == "app" {
            if let existing = store.apps.first(where: { $0.expandedLink == url.path }) {
                askDuplicate(existing, newItem: makeAppItem(url))
                return
            }
            target = EditTarget(item: makeAppItem(url), isNew: true)
            return
        }

        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            #if FULL_VERSION
            handleFolderDrop(url)
            #else
            store.message = tr("drop.unsupported")
            #endif
            return
        }

        guard ext == "exe" else {
            store.message = tr("drop.unsupported")
            return
        }

        #if FULL_VERSION
        guard settings.crossOverEnabled else {
            store.message = tr("drop.exeDisabled")
            return
        }
        if let existing = store.apps.first(where: { $0.expandedExe == url.path }) {
            askDuplicate(existing, newItem: makeEXEItem(url))
            return
        }
        target = EditTarget(item: makeEXEItem(url), isNew: true)
        if !FileManager.default.fileExists(atPath: AppSettings.shared.crossOverWine) {
            store.message = tr("drop.noWine", AppSettings.shared.crossOverWine)
        }
        #else
        store.message = tr("drop.unsupported")
        #endif
    }

    /// 拖入資料夾：只有一個 exe 直接使用，多個則讓使用者選擇
    @MainActor
    private func handleFolderDrop(_ folder: URL) {
        guard settings.crossOverEnabled else {
            store.message = tr("drop.exeDisabled")
            return
        }
        let exes = ExeScanner.scan(folder)
        switch exes.count {
        case 0: store.message = tr("folder.noExe", folder.lastPathComponent)
        case 1: openEditorForFolder(folder, exe: exes[0])
        default: exePick = ExePick(folder: folder, exes: exes)
        }
    }

    /// 以資料夾名稱預填，記錄遊戲目錄，並自動搜尋 Steam AppID
    @MainActor
    private func openEditorForFolder(_ folder: URL, exe: URL) {
        let name = ExeScanner.gameName(from: folder)
        var item = GameItem(name: name, link: "")
        item.exe = exe.path
        item.gameDir = folder.standardizedFileURL.path
        item.search = name

        if let existing = store.apps.first(where: { $0.expandedExe == exe.path }) {
            askDuplicate(existing, newItem: item)
            return
        }
        target = EditTarget(item: item, isNew: true, autoFetch: true)
    }

    private func makeAppItem(_ url: URL) -> GameItem {
        var item = GameItem(name: url.deletingPathExtension().lastPathComponent,
                            link: url.path)
        item.search = nil
        return item
    }

    #if FULL_VERSION
    private func makeEXEItem(_ url: URL) -> GameItem {
        var item = GameItem(name: Self.gameName(fromEXE: url), link: "")
        item.exe = url.path
        return item
    }

    /// 由 exe 位置推算遊戲名稱：通常是遊戲資料夾；若在 bin、Win64 等子資料夾則往上一層
    static func gameName(fromEXE url: URL) -> String {
        let subfolders: Set<String> = ["bin", "binaries", "win64", "win32", "x64", "x86", "release", "retail"]
        var folder = url.deletingLastPathComponent()
        if subfolders.contains(folder.lastPathComponent.lowercased()) {
            folder = folder.deletingLastPathComponent()
        }
        let name = folder.lastPathComponent
        return name.isEmpty ? url.deletingPathExtension().lastPathComponent : name
    }
    #endif

    private func askDuplicate(_ existing: GameItem, newItem: GameItem) {
        dupItem = existing
        pendingDrop = newItem
    }

    // MARK: 分區與清單

    /// 單一網格卡片
    private func itemView(_ game: GameItem) -> some View {
        ItemCard(game: game,
                 isFocused: focusedID == game.id,
                 width: itemWidth,
                 horizontal: settings.gridColumns == 1,
                 onFocus: { focusItem(game.id) },
                 onEdit: { requestEdit(game) })
            .id(game.id)
    }
    /// 每個項目寬度：依欄數平均分配內容區
    private var itemWidth: CGFloat {
        let cols = CGFloat(max(1, settings.gridColumns))
        let gaps = (cols - 1) * 16
        return max(0, (contentWidth - gaps) / cols)
    }

    private func section(_ title: String, items: [GameItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(.secondary)
            LazyVStack(alignment: .center, spacing: 16) {
                ForEach(Array(layoutRows(items).enumerated()), id: \.offset) { _, row in
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(row) { game in
                            itemView(game)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

extension Notification.Name {
    static let openAddWithApp = Notification.Name("GameLauncher.openAddWithApp")
    static let modalState = Notification.Name("GameLauncher.modalState")
}

extension ImportDraft.Status: Equatable {}











struct ItemCard: View {
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject var store: GameStore

    let game: GameItem
    var isFocused: Bool = false
    var width: CGFloat = cardWidth
    var horizontal: Bool = false        // 1 欄時為 true
    var onFocus: () -> Void = {}
    let onEdit: () -> Void

    private var compact: Bool { !horizontal && width < 260 }

    var body: some View {
        Group {
            if horizontal {
                horizontalLayout
            } else {
                verticalLayout
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isFocused ? Color.accentColor : Color.gray.opacity(0.25),
                        lineWidth: isFocused ? 3 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 6))
        .onTapGesture { onFocus() }
    }

    // MARK: 直向（2 欄以上）

    private var verticalLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !compact {
                ZStack(alignment: .bottomLeading) {
                    cover(width: width, height: min(imageHeight, width * 9 / 16))
                    StorageBadge(game: game).padding(8)
                }
            }
            info
                .padding(12)
        }
        .frame(width: width, alignment: .topLeading)
        .overlay(alignment: .topLeading) { favoriteButton.padding(8) }
        .overlay(alignment: .topTrailing) { if !game.isLocked { editButton.padding(8) } }
    }

    // MARK: 橫向（1 欄，同 GameRow 佈局）

    private var horizontalLayout: some View {
        let coverH: CGFloat = isFocused ? 200 : 140
        let coverW = min(width * 0.32, coverH * 16 / 9)
        return HStack(alignment: .center, spacing: 14) {
            ZStack(alignment: .bottomLeading) {
                cover(width: coverW, height: coverH)
                StorageBadge(game: game).padding(6)
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))

            info
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 8) {
                favoriteButton
                if !game.isLocked { editButton }
                steamLink
            }
            .padding(.leading, 4)
        }
        .padding(12)
        .frame(width: width, alignment: .leading)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isFocused)
    }

    // MARK: 共用內容

    private var info: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(game.name)
                    .font(.system(size: settings.nameSize, weight: .bold))
                    .lineLimit(1)
                if game.isNew {
                    Text(tr("badge.new"))
                        .font(.caption.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor, in: Capsule())
                        .foregroundStyle(.white)
                        .fixedSize()
                }
                if game.isLocked {
                    Image(systemName: "lock.fill").font(.caption).foregroundStyle(.secondary)
                }
                if game.isHidden {
                    Image(systemName: "eye.slash").font(.caption).foregroundStyle(.secondary)
                }
            }
            if let tags = game.tags, !tags.isEmpty {
                Text(tags.prefix(horizontal ? 4 : 3).joined(separator: " · "))
                    .font(.system(size: settings.descSize - 1))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if let d = game.description, !d.isEmpty {
                Text(d)
                    .font(.system(size: settings.descSize))
                    .foregroundStyle(.secondary)
                    .lineLimit(horizontal ? 2 : (compact ? 1 : 3))
            }
            Text(tr("card.stats", game.launch_count ?? 0,
                    game.last_launched ?? tr("stats.never")))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            if !horizontal {
                buttonRow
            } else {
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    launchButtons
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var buttonRow: some View {
        HStack(spacing: 6) {
            steamLink
            Spacer(minLength: 0)
            launchButtons
        }
    }

    @ViewBuilder
    private var launchButtons: some View {
        if !game.isLocked {
            #if FULL_VERSION
            if game.hasEXE {
                Button("EXE") { store.launchEXE(id: game.id) }
                    .buttonStyle(.borderedProminent).tint(.blue)
                    .controlSize(horizontal ? .large : .regular)
            }
            #endif
            if game.hasApp {
                Button("APP") { store.launchApp(id: game.id) }
                    .buttonStyle(.borderedProminent).tint(.indigo)
                    .controlSize(horizontal ? .large : .regular)
            }
        }
    }

    @ViewBuilder
    private var steamLink: some View {
        if let appid = game.appid, !appid.isEmpty,
           let url = URL(string: "https://store.steampowered.com/app/\(appid)") {
            Link(destination: url) {
                Image(systemName: "link")
                    .frame(width: 26, height: 26)
                    .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
        }
    }

    private var favoriteButton: some View {
        Button { store.toggleFavorite(id: game.id) } label: {
            Image(systemName: game.isFavorite ? "star.fill" : "star")
                .foregroundStyle(game.isFavorite ? Color.yellow : (horizontal ? Color.secondary : Color.white))
                .frame(width: 28, height: 28)
                .background(horizontal ? Color.gray.opacity(0.12) : Color.black.opacity(0.55),
                            in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
    }

    private var editButton: some View {
        Button { onEdit() } label: {
            Image(systemName: game.isLocked ? "lock.fill" : "pencil")
                .foregroundStyle(horizontal ? Color.secondary : Color.white)
                .frame(width: 28, height: 28)
                .background(horizontal ? Color.gray.opacity(0.12) : Color.black.opacity(0.55),
                            in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func cover(width w: CGFloat, height h: CGFloat) -> some View {
        if let url = game.imageURL, let img = ImageCache.image(at: url, maxPixel: horizontal ? 400 : 800) {
            if horizontal {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(width: w, height: h)
            } else {
                CroppedCover(image: img, cropX: game.cropX ?? 0.5, cropY: game.cropY ?? 0.5)
                    .frame(width: w, height: h)
                    .clipped()
            }
        } else {
            Rectangle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: w, height: h)
        }
    }
}





// MARK: - 網格卡片

struct GameCard: View {
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject var store: GameStore

    let game: GameItem
    var isFocused: Bool = false
    var width: CGFloat = cardWidth
    var onFocus: () -> Void = {}
    let onEdit: () -> Void

    private let descLines = 4

    private var descBlockHeight: CGFloat {
        CGFloat(visibleDescLines) * settings.descSize * 1.45
    }

    /// 字越大顯示行數越少，避免超出卡片
    private var visibleDescLines: Int {
        settings.descSize >= 20 ? 3 : descLines
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                coverView(height: imageHeight)
                StorageBadge(game: game)
                    .padding(.leading, 8)
                    .padding(.bottom, 8)
            }
            textArea
                .padding(14)
        }
        .frame(width: width, height: cardHeight, alignment: .top)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isFocused ? Color.accentColor : Color.gray.opacity(0.25),
                        lineWidth: isFocused ? 3 : 1)
        )
        .overlay(alignment: .topLeading) {
            favoriteButton.padding(10)
        }
        .overlay(alignment: .topTrailing) {
            if !game.isLocked {
                editButton.padding(10)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 6))
        .onTapGesture { onFocus() }
    }

    /// 名稱、說明、統計、按鈕列
    private var textArea: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(game.name)
                    .font(.system(size: settings.nameSize, weight: .bold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let tags = game.tags, !tags.isEmpty {
                    Text(tags.prefix(3).joined(separator: " · "))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if game.isNew { newBadge }
                if game.isLocked {
                    Image(systemName: "lock.fill")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .help(tr("help.locked"))
                }
                if game.isHidden {
                    Image(systemName: "eye.slash")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .help(tr("help.hidden"))
                }
            }

            Text(descriptionText)
                .font(.system(size: settings.descSize))
                .foregroundStyle(.secondary)
                .lineLimit(visibleDescLines)
                .frame(maxWidth: .infinity,
                       minHeight: descBlockHeight,
                       maxHeight: descBlockHeight,
                       alignment: .topLeading)

            Text(tr("card.stats", game.launch_count ?? 0,
                    game.last_launched ?? tr("stats.never")))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .trailing)

            Spacer(minLength: 0)

            buttonRow
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// 封面左上角：最愛
    private var favoriteButton: some View {
        Button {
            store.toggleFavorite(id: game.id)
        } label: {
            Image(systemName: game.isFavorite ? "star.fill" : "star")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(game.isFavorite ? Color.yellow : Color.white)
                .frame(width: 32, height: 32)
                .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .help(game.isFavorite ? tr("help.unfav") : tr("help.fav"))
    }

    /// 封面右上角：編輯（上鎖時為鎖頭，觸發驗證）
    private var editButton: some View {
        Button {
            onEdit()
        } label: {
            Image(systemName: game.isLocked ? "lock.fill" : "pencil")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .help(tr("help.edit"))
    }

    /// 底部按鈕列：Steam 連結靠右，EXE / APP 加寬
    private var buttonRow: some View {
        HStack(spacing: 8) {
            Spacer()

            if let appid = game.appid, !appid.isEmpty,
               let steamURL = URL(string: "https://store.steampowered.com/app/\(appid)") {
                Link(destination: steamURL) {
                    iconLabel("link", tint: .secondary)
                }
                .buttonStyle(.plain)
                .help(tr("help.openSteam"))
            }

            if !game.isLocked {
                #if FULL_VERSION
                if game.hasEXE {
                    Button("EXE") { store.launchEXE(id: game.id) }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)
                        .controlSize(.large)
                        .frame(minWidth: 96)
                }
                #endif
                if game.hasApp {
                    Button("APP") { store.launchApp(id: game.id) }
                        .buttonStyle(.borderedProminent)
                        .tint(.indigo)
                        .controlSize(.large)
                        .frame(minWidth: 96)
                }
            }
        }
    }

    private var newBadge: some View {
        Text(tr("badge.new"))
            .font(.caption.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.accentColor, in: Capsule())
            .foregroundStyle(.white)
            .fixedSize()
    }

    private func iconLabel(_ name: String, tint: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 32, height: 32)
            .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }

    private var descriptionText: String {
        let d = game.description ?? ""
        return d.isEmpty ? " " : d
    }

    @ViewBuilder
    private func coverView(height: CGFloat) -> some View {
        if let url = game.imageURL, let img = ImageCache.image(at: url, maxPixel: 800) {
            CroppedCover(image: img,
                         cropX: game.cropX ?? 0.5,
                         cropY: game.cropY ?? 0.5)
                .frame(width: width, height: height)
                .clipped()
        } else {
            Rectangle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: width, height: height)
                .overlay(Text(tr("cover.none")).foregroundStyle(.secondary))
        }
    }
}

// MARK: - 橫列

struct GameRow: View {
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject var store: GameStore

    let game: GameItem
    var isFocused: Bool = false
    var onFocus: () -> Void = {}
    let onEdit: () -> Void

    /// 封面高度：一般 100，焦點時 200（只有焦點列會變）
    private var coverHeight: CGFloat { isFocused ? 200 : 100 }

    private var aspect: CGFloat {
        guard let url = game.imageURL else { return 1.5 }
        return ImageCache.aspect(at: url) ?? 1.5
    }

    var body: some View {
        GeometryReader { geo in
            let maxW = max(120, (geo.size.width - 24) / 3)
            let fitW = coverHeight * aspect
            content(coverWidth: min(maxW, fitW))
        }
        .frame(height: coverHeight + 24)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isFocused)
    }

    private func content(coverWidth: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 14) {
            cover
                .frame(width: coverWidth, height: coverHeight)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(alignment: .bottomTrailing) {
                    StorageBadge(game: game).padding(6)
                }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(game.name)
                        .font(.system(size: settings.nameSize, weight: .bold))
                        .lineLimit(1)
                    if game.isNew {
                        Text(tr("badge.new"))
                            .font(.caption.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor, in: Capsule())
                            .foregroundStyle(.white)
                            .fixedSize()
                    }
                    if game.isLocked {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if game.isHidden {
                        Image(systemName: "eye.slash")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let tags = game.tags, !tags.isEmpty {
                    Text(tags.prefix(4).joined(separator: " · "))
                        .font(.system(size: settings.descSize - 1))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let desc = game.description, !desc.isEmpty {
                    Text(desc)
                        .font(.system(size: settings.descSize))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Text(tr("card.stats", game.launch_count ?? 0,
                        game.last_launched ?? tr("stats.never")))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                Button {
                    store.toggleFavorite(id: game.id)
                } label: {
                    Text(game.isFavorite ? "★" : "☆").font(.title3)
                }
                .buttonStyle(.borderless)

                Button {
                    onEdit()
                } label: {
                    Image(systemName: game.isLocked ? "lock.fill" : "pencil")
                }
                .buttonStyle(.bordered)

                if !game.isLocked {
                    #if FULL_VERSION
                    if game.hasEXE {
                        Button("EXE") { store.launchEXE(id: game.id) }
                            .buttonStyle(.borderedProminent)
                            .tint(.blue)
                    }
                    #endif
                    if game.hasApp {
                        Button("APP") { store.launchApp(id: game.id) }
                            .buttonStyle(.borderedProminent)
                            .tint(.indigo)
                    }
                }
            }
            .fixedSize()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .contentShape(RoundedRectangle(cornerRadius: 6))
        .onTapGesture { onFocus() }
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isFocused ? Color.accentColor : Color.gray.opacity(0.25),
                        lineWidth: isFocused ? 3 : 1)
        )
    }

    @ViewBuilder
    private var cover: some View {
        if let url = game.imageURL, let img = ImageCache.image(at: url, maxPixel: 400) {
            Image(nsImage: img)
                .resizable()
                .scaledToFit()
        } else {
            Rectangle()
                .fill(Color.gray.opacity(0.2))
                .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
        }
    }
}

// MARK: - 編輯視窗

struct EditView: View {
    @EnvironmentObject var store: GameStore
    @ObservedObject private var settings = AppSettings.shared
    @State private var draft: GameItem
    @State private var busy = false
    @State private var status = ""
    @State private var isDropTargeted = false
    @State private var previewImg: NSImage?
    @State private var dragStart: (Double, Double)?
    @State private var errorText: String?
    @State private var showRemove = false
    @State private var removing = false
    @State private var relocating = false
    @State private var relocateStatus = ""
    @State private var tagCandidates: [String] = []
    @State private var fetchingTags = false
    @State private var envSelected: Set<String> = []

    let isNew: Bool
    let autoFetch: Bool
    let onClose: () -> Void

    init(game: GameItem, isNew: Bool, autoFetch: Bool = false, onClose: @escaping () -> Void) {
        _draft = State(initialValue: game)
        _envSelected = State(initialValue: EnvPresets.activeIDs(from: game.env))
        self.isNew = isNew
        self.autoFetch = autoFetch
        self.onClose = onClose
    }

    private var typedAppID: String? {
        let t = (draft.appid ?? "").trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? nil : t
    }

    private var selectedTags: Set<String> {
        Set(draft.tags ?? [])
    }

    private func langName(_ id: String) -> String {
        steamLanguages.first { $0.id == id }?.label ?? id
    }

    private var fetchLabel: String {
        typedAppID == nil ? tr("edit.fetchNew") : tr("edit.fetchUpdate")
    }

    private var steamSearchURL: URL {
        var c = URLComponents(string: "https://store.steampowered.com/search/")!
        let term = (draft.search ?? "").trimmingCharacters(in: .whitespaces)
        c.queryItems = [URLQueryItem(name: "term", value: term.isEmpty ? draft.name : term)]
        return c.url ?? URL(string: "https://store.steampowered.com")!
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? tr("edit.titleNew") : tr("edit.titleEdit"))
                .font(.title2.bold())
                .frame(maxWidth: .infinity, alignment: .center)

            Form {
                Section {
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
                            Button(tr("edit.uploadImage")) { pickImage() }
                                .disabled(busy)
                            if draft.hasApp {
                                Button("Find Mac App") { fetchMacApp() }
                                    .disabled(busy)
                            }
                            Button(tr("edit.resetCrop")) {
                                draft.cropX = nil
                                draft.cropY = nil
                            }
                            .disabled(draft.cropX == nil && draft.cropY == nil)
                            Text(tr("edit.cropHint"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    TextField(tr("edit.displayName"), text: $draft.name)

                    HStack {
                        TextField(tr("edit.gameName"), text: binding(\.search))
                        Button {
                            draft.name = draft.search ?? ""
                        } label: {
                            Image(systemName: "arrow.up.doc")
                        }
                        .buttonStyle(.borderless)
                        .help(tr("help.copyToDisplay"))
                        .disabled((draft.search ?? "").isEmpty)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(tr("edit.desc", langName(settings.descriptionLanguage)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextEditor(text: binding(\.description))
                            .font(.body)
                            .frame(minHeight: 80, maxHeight: 140)
                            .scrollContentBackground(.hidden)
                            .padding(4)
                            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                            )
                    }

                    HStack {
                        TextField(tr("edit.appid"), text: binding(\.appid))
                        Button(fetchLabel) { fetchSteam() }
                            .disabled(busy)
                    }

                    if typedAppID == nil {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(tr("edit.noAppIDHint", fetchLabel))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(tr("edit.appIDHelp"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Link(tr("edit.openSteamSearch"), destination: steamSearchURL)
                                .font(.caption)
                        }
                    } else {
                        Text(tr("edit.hasAppIDHint", fetchLabel))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section(tr("tags.section")) {
                    HStack {
                        Button(tr("tags.fetch")) { fetchTags() }
                            .disabled(fetchingTags || typedAppID == nil)
                        if fetchingTags {
                            ProgressView().controlSize(.small)
                        }
                        Spacer()
                        Text(tr("tags.count", selectedTags.count))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if tagCandidates.isEmpty {
                        Text(tr("tags.none"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        TagFlowLayout(spacing: 6) {
                            ForEach(tagCandidates, id: \.self) { tag in
                                TagChip(title: tag, selected: selectedTags.contains(tag)) {
                                    toggleTag(tag)
                                }
                            }
                        }
                    }
                }

                #if FULL_VERSION
                Section(tr("edit.sectionPC")) {
                    HStack {
                        TextField(tr("edit.exePath"), text: binding(\.exe))
                        Button(tr("choose")) { pickEXE() }
                    }
                    TextField(tr("edit.bottle"), text: binding(\.bottle))
                    TextField(tr("edit.launchArgs"), text: binding(\.launchArgs))
                    envToggles
                    TextField(tr("env.raw"), text: binding(\.env))
                }
                #endif

                Section(tr("relocate.section")) {
                    HStack {
                        Image(systemName: PathCheck.isValid(draft) ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(PathCheck.isValid(draft) ? .green : .orange)
                        Text(PathCheck.isValid(draft) ? tr("relocate.ok") : tr("storage.pathInvalid"))
                            .font(.caption)
                        Spacer()
                        if draft.exe != nil {
                            Button(tr("relocate.auto")) { startRelocate() }
                                .disabled(relocating || busy)
                        }
                    }
                    if !relocateStatus.isEmpty {
                        Text(relocateStatus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section(tr("edit.sectionApp")) {
                    HStack {
                        TextField(tr("edit.appPath"), text: $draft.link)
                        Button(tr("choose")) { pickApp() }
                    }
                }

                Section {
                    HStack {
                        Spacer()
                        Text(tr("edit.thisGame"))
                            .font(.body)
                        Toggle(tr("edit.hide"), isOn: Binding(
                            get: { draft.isHidden },
                            set: { draft.hidden = $0 }
                        ))
                        .toggleStyle(.checkbox)
                        Toggle(tr("edit.lock"), isOn: Binding(
                            get: { draft.isLocked },
                            set: { draft.locked = $0 }
                        ))
                        .toggleStyle(.checkbox)
                        .help(tr("help.lock"))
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

            HStack(spacing: 14) {
                if !isNew {
                    Button(tr("common.delete"), role: .destructive) {
                        showRemove = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .disabled(busy || removing)
                }
                Button(tr("common.cancel")) { onClose() }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                Button(tr("common.save")) { save() }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                    .controlSize(.large)
                    .disabled(busy)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(24)
        .frame(width: 680, height: 960)
        .onAppear {
            loadPreview()
            if autoFetch { fetchSteam() }
        }
        .alert(tr("alert.title"), isPresented: Binding(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button(tr("alert.ok")) { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
        .sheet(isPresented: $showRemove) {
            RemoveSheet(
                game: draft,
                onRemove: { dir in
                    showRemove = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        performRemoval(dir)
                    }
                },
                onRecordOnly: {
                    showRemove = false
                    store.delete(id: draft.id)
                    onClose()
                },
                onCancel: { showRemove = false }
            )
            .environmentObject(store)
        }
    }

    // MARK: 圖片預覽與拖曳裁切

    @ViewBuilder
    private var previewImage: some View {
        if let img = previewImg {
            CroppedCover(image: img,
                         cropX: draft.cropX ?? 0.5,
                         cropY: draft.cropY ?? 0.5)
        } else {
            Rectangle()
                .fill(Color.gray.opacity(0.15))
                .overlay(Text(tr("cover.none")).foregroundStyle(.secondary))
        }
    }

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
            .onEnded { _ in dragStart = nil }
    }

    private func loadPreview() {
        previewImg = draft.imageURL.flatMap { ImageCache.image(at: $0, maxPixel: 1200) }
    }

    private func setImage(_ rel: String) {
        ImageCache.clear()
        draft.image = rel
        draft.cropX = nil
        draft.cropY = nil
        loadPreview()
    }

    // MARK: 環境變數勾選

    #if FULL_VERSION
    private var envToggles: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("env.section"))
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            envGroup(tr("env.group.sync"), EnvPresets.sync)
            envGroup(tr("env.group.graphics"), EnvPresets.graphics)
            VStack(alignment: .leading, spacing: 2) {
                Toggle("DLSS", isOn: .constant(false))
                    .disabled(true)
                Text(tr("env.dlss.note"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .onChange(of: envSelected) { _, newValue in
            draft.env = EnvPresets.compose(selected: newValue, original: draft.env)
        }
    }

    private func envGroup(_ title: String, _ options: [EnvPresets.Option]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(options) { opt in
                Toggle(isOn: Binding(
                    get: { envSelected.contains(opt.id) },
                    set: { on in
                        if on { envSelected.insert(opt.id) } else { envSelected.remove(opt.id) }
                    }
                )) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(opt.title)
                        Text("\(opt.key)=\(opt.value) · \(opt.note)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
    #endif

    // MARK: 綁定與選檔

    private func binding(_ keyPath: WritableKeyPath<GameItem, String?>) -> Binding<String> {
        Binding(
            get: { draft[keyPath: keyPath] ?? "" },
            set: { draft[keyPath: keyPath] = $0 }
        )
    }

    #if FULL_VERSION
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
    #endif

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

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            let allowed = ["jpg", "jpeg", "png", "webp", "gif"]
            guard allowed.contains(url.pathExtension.lowercased()) else {
                Task { @MainActor in store.message = tr("img.type") }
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

    // MARK: Mac App Store

    private func fetchMacApp() {
        let term = draft.name.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else {
            errorText = tr("edit.err.needTerm")
            return
        }
        busy = true
        status = tr("status.appstore.searching")

        Task {
            do {
                let r = try await AppStoreService.search(term)
                if let url = r.iconURL {
                    let rel = try await AppStoreService.saveIcon(url, trackID: r.trackID)
                    setImage(rel)
                }
                if let d = r.description, (draft.description ?? "").isEmpty {
                    draft.description = d
                }
                status = tr("status.appstore.got", r.name)
            } catch {
                status = ""
                errorText = error.localizedDescription
            }
            busy = false
        }
    }

    // MARK: Steam

    /// 有 AppID：用它抓圖，說明以 Steam 為準；無 AppID：用名稱比對，說明只在為空時填入
    private func fetchSteam() {
        let appid = typedAppID
        if let appid, !appid.allSatisfy({ $0.isNumber }) {
            errorText = tr("edit.err.appIDNumeric")
            return
        }

        let search = (draft.search ?? "").trimmingCharacters(in: .whitespaces)
        let term = search.isEmpty ? draft.name : search
        guard !term.isEmpty || appid != nil else {
            errorText = tr("edit.err.needTerm")
            return
        }

        let overwriteDesc = appid != nil
        busy = true
        status = appid != nil ? tr("status.fetchingID", appid!) : tr("status.matching")

        Task {
            do {
                let r = try await SteamService.fetch(appid: appid, searchTerm: term)
                draft.appid = r.appid
                setImage(r.imageRel)

                let nameNote: String
                if let en = r.englishName, !en.isEmpty {
                    draft.search = en
                    nameNote = tr("status.nameGot", langName(settings.storeLanguage), en)
                } else {
                    nameNote = tr("status.nameMissing", langName(settings.storeLanguage))
                }

                if let d = r.description, overwriteDesc || (draft.description ?? "").isEmpty {
                    draft.description = d
                }

                let langNote = tr("status.descLang", langName(settings.descriptionLanguage))
                if let name = r.matchedName, let score = r.score {
                    status = tr("status.matched", name, score, nameNote, langNote)
                } else {
                    status = tr("status.updated", nameNote, langNote)
                }
            } catch {
                status = ""
                errorText = error.localizedDescription
            }
            busy = false
        }
    }

    // MARK: 標籤

    private func toggleTag(_ tag: String) {
        var list = draft.tags ?? []
        if let i = list.firstIndex(of: tag) {
            list.remove(at: i)
        } else {
            list.append(tag)
        }
        draft.tags = list.isEmpty ? nil : list
    }

    /// 抓取候選標籤；已勾選的保留
    private func fetchTags() {
        guard let appid = typedAppID else { return }
        fetchingTags = true
        let lang = settings.storeLanguage
        Task {
            do {
                let fetched = try await SteamTags.fetch(appid: appid, language: lang)
                var merged = fetched
                for t in draft.tags ?? [] where !merged.contains(t) {
                    merged.append(t)
                }
                tagCandidates = merged
                status = fetched.isEmpty ? tr("tags.none") : tr("tags.fetched", fetched.count)
            } catch {
                status = tr("tags.failed", error.localizedDescription)
            }
            fetchingTags = false
        }
    }

    // MARK: 路徑更換與移除

    /// 以 .exe 為錨點，在所選位置背景搜尋同名執行檔
    private func startRelocate() {
        guard let a = Relocator.anchorPath(for: draft) else { return }
        let anchor = RelocateAnchor(relative: a.relative, fileName: a.fileName)

        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = tr("relocate.choose")
        guard panel.runModal() == .OK, let root = panel.url else { return }

        relocating = true
        relocateStatus = tr("relocate.searching")
        let snapshot = draft

        Task {
            let found: Relocator.Result? = await Task.detached(priority: .userInitiated) {
                Relocator.find(in: root, anchor: anchor)
            }.value

            relocating = false
            guard let found else {
                relocateStatus = tr("relocate.notFound", anchor.fileName)
                return
            }
            var updated = snapshot
            updated.exe = found.exe.path
            updated.gameDir = found.gameDir.path
            draft = updated
            StorageCache.clear()
            relocateStatus = tr("relocate.found", found.gameDir.path)
        }
    }

    /// 先檢查目錄，再在背景移動；成功後才從 games.json 移除
    private func performRemoval(_ dir: URL) {
        if let err = GameRemoval.validate(dir) {
            errorText = err
            return
        }
        let root = GameRemoval.trashRoot(for: dir)
        let id = draft.id
        removing = true
        status = tr("remove.working")

        Task {
            do {
                let dest = try await Task.detached(priority: .userInitiated) {
                    try GameRemoval.move(dir, to: root)
                }.value
                store.delete(id: id)
                store.message = tr("remove.done", dest.path)
                onClose()
            } catch {
                removing = false
                status = ""
                errorText = tr("remove.failed", error.localizedDescription)
            }
        }
    }

    // MARK: 儲存

    private func save() {
        var item = draft
        item.name = item.name.trimmingCharacters(in: .whitespaces)
        item.link = item.link.trimmingCharacters(in: .whitespaces)
        item.exe = clean(item.exe)
        item.bottle = clean(item.bottle)
        item.launchArgs = clean(item.launchArgs)
        item.search = clean(item.search)
        item.description = clean(item.description)
        item.appid = clean(item.appid)

        guard !item.name.isEmpty else {
            errorText = tr("edit.err.nameEmpty")
            return
        }
        guard item.exe != nil || item.hasApp else {
            errorText = tr("edit.err.needPath")
            return
        }
        if let appid = item.appid, !appid.allSatisfy({ $0.isNumber }) {
            errorText = tr("edit.err.appIDNumericOrEmpty")
            return
        }

        var warnings: [String] = []
        if item.exe != nil, !FileManager.default.fileExists(atPath: item.expandedExe) {
            warnings.append(tr("warn.exeMissing"))
        }
        if item.hasApp, !FileManager.default.fileExists(atPath: item.expandedLink) {
            warnings.append(tr("warn.appMissing"))
        }

        store.commit(item, isNew: isNew)
        if !warnings.isEmpty {
            store.message = tr("warn.saved", warnings.joined(separator: tr("warn.sep")))
        }
        onClose()
    }

    private func clean(_ s: String?) -> String? {
        let t = (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}

// MARK: - 系統驗證

struct AuthPrompt: View {
    let game: GameItem
    let onSuccess: () -> Void
    let onCancel: () -> Void

    @State private var message = tr("auth.checking")
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(tr("auth.title"), systemImage: "lock.fill")
                .font(.title3.bold())
            Text(game.name)
                .font(.callout)
                .foregroundStyle(.secondary)
            Text(message)
                .font(.callout)
                .foregroundStyle(failed ? .red : .secondary)
            HStack {
                Spacer()
                Button(tr("common.cancel")) { onCancel() }
                    .keyboardShortcut(.cancelAction)
                Button(tr("auth.retry")) { authenticate() }
                    .buttonStyle(.borderedProminent)
                    .disabled(!failed)
            }
        }
        .padding(20)
        .frame(width: 380)
        .onAppear { authenticate() }
    }

    private func authenticate() {
        let context = LAContext()
        var error: NSError?
        let policy: LAPolicy = .deviceOwnerAuthentication

        guard context.canEvaluatePolicy(policy, error: &error) else {
            failed = true
            message = tr("auth.unavailable", error?.localizedDescription ?? tr("auth.unknownError"))
            return
        }

        failed = false
        message = tr("auth.prompt")
        context.evaluatePolicy(policy, localizedReason: tr("auth.reason", game.name)) { success, err in
            DispatchQueue.main.async {
                if success {
                    onSuccess()
                } else {
                    failed = true
                    message = (err as? LAError)?.code == .userCancel
                        ? tr("auth.canceled")
                        : tr("auth.failed")
                }
            }
        }
    }
}

// MARK: - 標籤排版

struct TagFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        var totalWidth: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            totalWidth = max(totalWidth, x)
        }
        return CGSize(width: min(totalWidth, maxWidth), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct TagChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if selected {
                    Image(systemName: "checkmark").font(.caption2.bold())
                }
                Text(title).font(.caption)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(selected ? Color.accentColor : Color.gray.opacity(0.15), in: Capsule())
            .foregroundStyle(selected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }
}
