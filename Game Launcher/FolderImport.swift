import Foundation
import SwiftUI

/// 拖入資料夾時，掃描其中可作為執行目標的 .exe
enum ExeScanner {
    /// 排除安裝程式、更新程式、崩潰回報等非遊戲本體的檔案
    private static let excludedKeywords = [
        "crashhandler", "unins", "setup", "installer", "update",
        "redist", "crashpad_handler", "helper", "install",
    ]

    /// 最多往下掃描 maxDepth 層
    static func scan(_ folder: URL, maxDepth: Int = 5) -> [URL] {
        let fm = FileManager.default
        let baseDepth = folder.standardizedFileURL.pathComponents.count
        guard let enumerator = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }

        var result: [URL] = []
        for case let url as URL in enumerator {
            let depth = url.standardizedFileURL.pathComponents.count - baseDepth
            if depth > maxDepth {
                enumerator.skipDescendants()
                continue
            }
            guard url.pathExtension.lowercased() == "exe" else { continue }
            let lower = url.lastPathComponent.lowercased()
            guard !excludedKeywords.contains(where: { lower.contains($0) }) else { continue }
            result.append(url)
        }

        // 較淺層的優先，同層依路徑排序
        return result.sorted {
            let d0 = $0.pathComponents.count
            let d1 = $1.pathComponents.count
            return d0 != d1 ? d0 < d1 : $0.path < $1.path
        }
    }

    /// 資料夾名稱作為遊戲名稱，去掉開頭的 [PC] 之類標籤
    static func gameName(from folder: URL) -> String {
        let raw = folder.lastPathComponent
        let cleaned = raw.replacingOccurrences(of: #"^\[[^\]]*\]\s*"#, with: "", options: .regularExpression)
        let trimmed = cleaned.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? raw : trimmed
    }
}


/// 批次導入：掃描多個資料夾，並依序自動比對 Steam
enum BatchImporter {
    /// 第一階段：掃描所有資料夾，不做網路查詢（快）
    static func scan(_ folders: [URL]) -> [ImportDraft] {
        folders.map { folder in
            let exes = ExeScanner.scan(folder)
            let name = ExeScanner.gameName(from: folder)
            var d = ImportDraft(folder: folder,
                                exes: exes,
                                exe: exes.count == 1 ? exes.first : nil,
                                name: name,
                                appid: nil,
                                searchTerm: name)
            if exes.isEmpty {
                d.status = .noExe
            } else if exes.count > 1 {
                d.status = .needsChoice
            }
            return d
        }
    }

    /// 第二階段：對需要比對的項目依序查詢 Steam（需在主執行緒呼叫 SteamService）
    @MainActor
    static func matchSteam(_ draft: ImportDraft) async -> ImportDraft {
        var d = draft
        guard d.exe != nil, d.status != .noExe else { return d }
        do {
            let r = try await SteamService.fetch(appid: nil, searchTerm: d.searchTerm)
            d.appid = r.appid
            if let en = r.englishName, !en.isEmpty { d.name = en }
            d.status = .matched
            if let name = r.matchedName, let score = r.score {
                d.note = String(format: "%@ (%.2f)", name, score)
            }
        } catch {
            d.status = .failed
            d.note = error.localizedDescription
        }
        return d
    }
}



/// 批次導入中的一筆草稿，可在預覽清單中修正
struct ImportDraft: Identifiable {
    let id = UUID()
    let folder: URL
    var exes: [URL]                // 掃描到的候選執行檔
    var exe: URL?                  // 目前選定的執行檔
    var name: String               // 顯示名稱
    var appid: String?             // Steam AppID（可為空）
    var searchTerm: String         // Steam 搜尋詞
    var status: Status = .pending
    var note: String = ""          // 比對結果或錯誤說明
    var included: Bool = true
    var tags: [String] = []

    enum Status {
        case pending               // 尚未比對
        case matched               // Steam 比對成功
        case needsChoice           // 有多個 exe，需要選擇
        case noExe                 // 找不到可用的 exe
        case failed                // Steam 比對失敗
    }
}


/// 批次導入預覽：逐筆顯示結果，可直接修正名稱、AppID、執行檔、搜尋詞，或排除
struct BatchImportSheet: View {
    @Binding var drafts: [ImportDraft]
    let onCommit: () -> Void
    let onCancel: () -> Void

    @State private var editingID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(tr("batch.title", drafts.count))
                    .font(.title3.bold())
                Spacer()
                Button(tr("batch.recheckAll")) { recheckAll() }
            }

            List {
                ForEach($drafts) { $d in
                    row(for: $d)
                }
            }
            .frame(minHeight: 360)

            HStack {
                Text(tr("batch.legend"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(tr("common.cancel")) { onCancel() }
                    .keyboardShortcut(.cancelAction)
                Button(tr("batch.commit", drafts.filter { $0.included && $0.exe != nil }.count)) {
                    onCommit()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(drafts.filter { $0.included && $0.exe != nil }.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 760, height: 560)
    }

    @ViewBuilder
    private func row(for d: Binding<ImportDraft>) -> some View {
        let draft = d.wrappedValue
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Toggle("", isOn: d.included).labelsHidden()
                statusIcon(draft.status)
                TextField(tr("batch.name"), text: d.name)
                    .textFieldStyle(.roundedBorder)
                TextField(tr("batch.appid"), text: Binding(
                    get: { d.wrappedValue.appid ?? "" },
                    set: { d.wrappedValue.appid = $0.isEmpty ? nil : $0 }
                ))
                .frame(width: 110)
                .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 8) {
                Text(draft.folder.lastPathComponent)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()

                if draft.exes.count > 1 {
                    Picker("", selection: Binding(
                        get: { d.wrappedValue.exe ?? draft.exes[0] },
                        set: { d.wrappedValue.exe = $0 }
                    )) {
                        ForEach(draft.exes, id: \.self) { exe in
                            Text(exe.lastPathComponent).tag(exe)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 220)
                } else if let exe = draft.exe {
                    Text(exe.lastPathComponent)
                        .font(.caption)
                        .lineLimit(1)
                }

                Button(tr("batch.searchAgain")) {
                    retry(d)
                }
                .disabled(draft.exe == nil)
            }

            if !draft.note.isEmpty {
                Text(draft.note)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }

    private func statusIcon(_ s: ImportDraft.Status) -> some View {
        Group {
            switch s {
            case .matched:     Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            case .needsChoice: Image(systemName: "questionmark.circle.fill").foregroundStyle(.orange)
            case .noExe:       Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
            case .failed:      Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            case .pending:     Image(systemName: "circle.dashed").foregroundStyle(.secondary)
            }
        }
    }

    /// 單筆重新搜尋 Steam（修正錯誤時使用）
    private func retry(_ d: Binding<ImportDraft>) {
        let current = d.wrappedValue
        Task { @MainActor in
            d.wrappedValue.status = .pending
            let updated = await BatchImporter.matchSteam(current)
            d.wrappedValue = updated
        }
    }

    /// 全部重新搜尋
    private func recheckAll() {
        Task { @MainActor in
            for index in drafts.indices where drafts[index].exe != nil {
                drafts[index] = await BatchImporter.matchSteam(drafts[index])
                try? await Task.sleep(nanoseconds: 1_200_000_000)
            }
        }
    }
}




/// 多個 .exe 時的選擇請求
struct ExePick: Identifiable {
    let id = UUID()
    let folder: URL
    let exes: [URL]
}

/// 選擇執行目標的視窗
struct ExePickerSheet: View {
    let folder: URL
    let exes: [URL]
    let onPick: (URL) -> Void
    let onCancel: () -> Void

    @State private var selected: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("exe.pick.title"))
                .font(.title3.bold())
            Text(folder.lastPathComponent)
                .font(.callout)
                .foregroundStyle(.secondary)
            Text(tr("exe.pick.hint"))
                .font(.caption)
                .foregroundStyle(.secondary)

            List(exes, id: \.self, selection: $selected) { exe in
                VStack(alignment: .leading, spacing: 2) {
                    Text(exe.lastPathComponent)
                    Text(relativePath(exe))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            .frame(minHeight: 240)

            HStack {
                Spacer()
                Button(tr("common.cancel")) { onCancel() }
                    .keyboardShortcut(.cancelAction)
                Button(tr("exe.pick.confirm")) {
                    if let s = selected { onPick(s) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(selected == nil)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 520)
        .onAppear { selected = exes.first }
    }

    private func relativePath(_ url: URL) -> String {
        let base = folder.standardizedFileURL.path
        let full = url.standardizedFileURL.path
        return full.hasPrefix(base) ? String(full.dropFirst(base.count + 1)) : full
    }
}
