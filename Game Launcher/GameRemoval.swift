import Foundation
import SwiftUI

enum GameRemoval {
    /// 遊戲目錄所屬卷冊的根目錄，例如 /Volumes/SSD_1TB；不在 /Volumes 下時用使用者家目錄
    static func volumeRoot(for dir: URL) -> URL {
        let comps = dir.standardizedFileURL.pathComponents
        // ["/", "Volumes", "SSD_1TB", ...]
        if comps.count >= 3, comps[1] == "Volumes" {
            return URL(fileURLWithPath: "/Volumes/\(comps[2])", isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    /// 移除區：設定中有填寫時使用它（覆蓋用），否則放在遊戲所在卷冊根目錄下
    static func trashRoot(for dir: URL) -> URL {
        let custom = AppSettings.shared.removalDirectory.trimmingCharacters(in: .whitespaces)
        if !custom.isEmpty {
            return URL(fileURLWithPath: (custom as NSString).expandingTildeInPath, isDirectory: true)
        }
        return volumeRoot(for: dir).appendingPathComponent("遊戲移除區", isDirectory: true)
    }

    /// 常見的子資料夾，exe 位於其中時往上一層才是遊戲目錄
    private static let subfolders: Set<String> = [
        "bin", "binaries", "win64", "win32", "x64", "x86", "release", "retail",
    ]

    /// 遊戲目錄：優先使用匯入時記錄的 gameDir；舊資料則由 exe 位置推算
    static func gameDirectory(for item: GameItem) -> URL? {
        if let dir = item.gameDir, !dir.isEmpty {
            return URL(fileURLWithPath: (dir as NSString).expandingTildeInPath, isDirectory: true)
        }
        guard item.hasEXE else { return nil }
        var folder = URL(fileURLWithPath: item.expandedExe).deletingLastPathComponent()
        var climbs = 0
        while climbs < 3, subfolders.contains(folder.lastPathComponent.lowercased()) {
            folder = folder.deletingLastPathComponent()
            climbs += 1
        }
        return folder
    }

    /// 檢查是否允許移動；回傳錯誤文字，允許則為 nil
    static func validate(_ dir: URL) -> String? {
        let std = dir.standardizedFileURL
        let path = std.path
        let root = trashRoot(for: std).standardizedFileURL.path
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
        let volume = volumeRoot(for: std).standardizedFileURL.path
        let forbidden = ["/", "/Volumes", "/Applications", "/Users", "/System", home, volume, root]

        if forbidden.contains(path) { return tr("remove.err.forbidden", path) }
        if path.hasPrefix(root + "/") { return tr("remove.err.inTrash", path) }
        if std.pathComponents.count < 4 { return tr("remove.err.tooShallow", path) }
        if !FileManager.default.fileExists(atPath: path) { return tr("remove.err.missing", path) }
        return nil
    }


    
    /// 不依賴 GameStore，可在背景執行緒安全呼叫
    nonisolated static func timestampString() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.string(from: Date())
    }
    
    
    /// 把遊戲目錄移到移除區；同名時加上時間戳。回傳新位置。
    /// 把遊戲目錄移到移除區；同名時加上時間戳。回傳新位置。
    nonisolated static func move(_ dir: URL, to root: URL) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)

        let name = dir.lastPathComponent
        var dest = root.appendingPathComponent(name, isDirectory: true)
        if fm.fileExists(atPath: dest.path) {
            dest = root.appendingPathComponent("\(name) \(timestampString())", isDirectory: true)
        }
        try fm.moveItem(at: dir, to: dest)
        return dest
    }
}

/// 移除確認視窗：顯示來源與目的地，允許手動更改來源目錄
struct RemoveSheet: View {
    @EnvironmentObject var store: GameStore
    let game: GameItem

    let onRemove: (URL) -> Void
    let onRecordOnly: () -> Void
    let onCancel: () -> Void

    @State private var dir: URL?

    init(game: GameItem,
         onRemove: @escaping (URL) -> Void,
         onRecordOnly: @escaping () -> Void,
         onCancel: @escaping () -> Void) {
        self.game = game
        self.onRemove = onRemove
        self.onRecordOnly = onRecordOnly
        self.onCancel = onCancel
        _dir = State(initialValue: GameRemoval.gameDirectory(for: game))
    }

    /// 目前目錄的問題；無問題則為 nil
    private var problem: String? {
        guard let dir else { return tr("remove.noDir") }
        return GameRemoval.validate(dir)
    }

    /// 其他項目位於同一目錄，移動後會失效
    private var related: [GameItem] {
        guard let dir else { return [] }
        let prefix = dir.standardizedFileURL.path + "/"
        return store.apps.filter { other in
            other.id != game.id &&
            (other.expandedExe.hasPrefix(prefix) || other.expandedLink.hasPrefix(prefix))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(tr("remove.title"), systemImage: "trash")
                .font(.title3.bold())
            Text(game.name)
                .font(.callout)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                Text(tr("remove.source"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(dir?.path ?? tr("remove.noDir"))
                    .font(.callout)
                    .textSelection(.enabled)
                    .lineLimit(3)
                    .truncationMode(.middle)

                Text(tr("remove.destination"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                Text(GameRemoval.trashRoot(for: dir ?? URL(fileURLWithPath: "/")).path)
                    .font(.callout)
                    .textSelection(.enabled)
            }

            if let problem {
                Text(problem)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if !related.isEmpty {
                Text(tr("remove.related", related.count))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Text(tr("remove.note"))
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Button(tr("remove.chooseDir")) { chooseDir() }
                Button(tr("remove.recordOnly")) { onRecordOnly() }
                Spacer()
                Button(tr("common.cancel")) { onCancel() }
                    .keyboardShortcut(.cancelAction)
                Button(tr("remove.confirm"), role: .destructive) {
                    if let dir { onRemove(dir) }
                }
                .disabled(dir == nil || problem != nil)
                .keyboardShortcut(.defaultAction)
            }
            
        }
        .padding(20)
        .frame(width: 560)
    }

    private func chooseDir() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = tr("remove.pickHint")
        if panel.runModal() == .OK {
            dir = panel.url
        }
    }
}
