import Foundation
import Combine
import SwiftUI
import AppKit

// MARK: - 多國語言字串



/// 依目前介面語言取得字串，找不到時退回英文，再找不到就回傳 key。
/// 可帶入格式參數，例如 tr("card.stats", 3, "2026-12-01")
func tr(_ key: String, _ args: CVarArg...) -> String {
    let format = uiStrings[AppSettings.shared.uiLanguage]?[key]
        ?? uiStrings["en"]?[key]
        ?? key
    return args.isEmpty ? format : String(format: format, arguments: args)
}


/// 含有 %d 等格式的字串
func tr(_ key: String, _ arg: CVarArg) -> String {
    String(format: tr(key), arg)
}

let uiStrings: [String: [String: String]] = [
    "zh": [
        "app.name": "遊戲啟動器",
        "menu.empty": "尚無最愛遊戲",
        "menu.launchEXE": "啟動 EXE",
        "menu.launchAPP": "啟動 APP",
        "menu.openMain": "開啟主視窗",
        "menu.quit": "結束",
        "lang.system": "跟隨系統",
        "menu.help": "GameLauncher 說明",
        "guide.window": "GameLauncher 說明",
        "guide.title": "GameLauncher 使用說明",
        "guide.footer": "資料預設保存於 ~/Library/Application Support/GameLauncher/",
        "guide.s.add": "新增與編輯",
        "guide.s.search": "搜尋",
        "guide.s.launch": "啟動",
        "guide.s.steam": "Steam",
        "guide.s.image": "圖片",
        "guide.s.lock": "上鎖與隱藏",
        "guide.s.settings": "設定（⌘,）",
        "guide.add.1": "工具列的 ＋ 新增遊戲，新項目會放在最前面",
        "guide.add.2": "卡片上的鉛筆圖示編輯，上鎖的遊戲為鎖頭圖示",
        "guide.add.3": "編輯視窗中可設定顯示名稱、遊戲名稱（Steam 英文名）、說明、AppID、EXE、Bottle 與 .app 路徑",
        "guide.search.1": "上方搜尋框可依顯示名稱或說明過濾",
        "guide.search.2": "搜尋同時套用到「我的最愛」與「全部遊戲」",
        "guide.launch.1": "EXE 按鈕：用 CrossOver 的 wine 執行 Windows 遊戲",
        "guide.launch.2": "APP 按鈕：啟動 Mac 應用程式",
        "guide.launch.3": "只設定其中一種時，只顯示對應的按鈕",
        "guide.launch.4": "選單列圖示可快速啟動最愛遊戲",
        "guide.steam.3": "AppID 可從 Steam 商店網址 store.steampowered.com/app/ 後面的數字取得",
        "guide.steam.4": "卡片上的連結圖示可直接開啟 Steam 商店頁",
        "guide.image.1": "可拖曳圖片到預覽區，或按「上傳圖片」選擇",
        "guide.image.2": "拖曳預覽區可調整封面顯示範圍，「重設位置」回到置中",
        "guide.image.3": "裁切只記錄座標，不會修改原圖",
        "guide.lock.1": "上鎖：隱藏 EXE / APP 按鈕，編輯前需通過 macOS 系統驗證（Touch ID 或登入密碼）",
        "guide.lock.3": "暫時顯示：到設定（⌘,）打開「暫時顯示隱藏遊戲」，重新啟動後恢復隱藏",
        "guide.settings.1": "CrossOver wine 路徑與預設 Bottle",
        "guide.settings.2": "資料夾位置（變更後需自行搬移 games.json 與 images/）",
        "guide.settings.3": "Steam 商店語言與說明語言、比對門檻、逾時秒數",
        "guide.settings.4": "選單列顯示最愛的數量",
        "guide.lock.2": "隱藏：勾選「隱藏」後，主畫面與搜尋不顯示",
        "guide.steam.1": "填入 AppID 後按「Steam 更新」，用 AppID 抓取封面與說明",
        "guide.steam.2": "未填 AppID 時按「Steam 抓圖＆說明」，用遊戲名稱比對 Steam",
        "section.language": "介面語言",
        "ui.language": "語言",
        "section.data": "資料",
        "data.folder": "資料夾",
        "choose": "選擇…",
        "data.note": "變更後請把 games.json 與 images/ 移到新資料夾，再按工具列「重新載入」。",
        "section.card": "卡片文字",
        "card.nameSize": "名稱大小",
        "card.descSize": "說明大小",
        "section.steam": "Steam",
        "steam.storeLang": "商店語言",
        "steam.descLang": "說明語言",
        "steam.threshold": "比對門檻",
        "steam.timeout": "逾時（秒）",
        "section.crossover": "CrossOver",
        "cx.wine": "wine 執行檔路徑",
        "cx.bottle": "預設 Bottle 名稱",
        "section.menu": "選單列",
        "menu.count": "顯示最愛數量：%d 筆",
        "menu.note": "點選單列的遊戲圖示即可快速啟動最愛遊戲。",
        "section.hidden": "隱藏遊戲",
        "hidden.count": "隱藏中的遊戲",
        "hidden.unit": "%d 筆",
        "hidden.show": "暫時顯示隱藏遊戲",
        "hidden.note": "此開關不會保存，重新啟動後會恢復隱藏。",
        "reset": "恢復預設值",
        "steam.err.invalidAppID": "AppID 必須是純數字",
        "steam.err.notFound": "Steam 找不到相近遊戲（搜尋詞：%@）",
        "steam.err.noCover": "AppID %@ 沒有可用封面，請確認 AppID 是否正確",
        "steam.err.http": "Steam 回應錯誤（HTTP %d）",
        "store.loadFailed": "無法讀取 games.json：%@",
        "store.saveFailed": "儲存失敗：%@",
        "store.imageDeleteFailed": "圖片刪除失敗：%@",
        "store.appNotFound": "找不到 .app，連結可能已失效：\n%@",
        "store.launchFailed": "啟動失敗：%@",
        "store.exeNotFound": "找不到 EXE：\n%@",
        "store.wineNotFound": "找不到 CrossOver wine，請到設定（⌘,）確認路徑：\n%@",
        "store.exeLaunchFailed": "啟動 EXE 失敗：%@",
        "store.uploadFailed": "上傳失敗：%@",
        "search.placeholder": "搜尋顯示名稱或說明",
        "help.clear": "清除",
        "section.favorites": "★ 我的最愛（%d）",
        "section.all": "全部遊戲（%d）",
        "empty.none": "沒有可顯示的遊戲",
        "empty.noMatch": "沒有符合「%@」的遊戲",
        "toolbar.layout": "排列",
        "layout.grid": "並排",
        "layout.list": "橫列",
        "help.layout": "切換並排卡片或橫列清單",
        "toolbar.reload": "重新載入",
        "toolbar.add": "新增",
        "alert.title": "提示",
        "alert.ok": "好",
        "drop.needApp": "請拖入 .app 檔案",
        "img.type": "僅支援 JPG、PNG、WEBP、GIF",
        "help.locked": "已上鎖",
        "help.hidden": "已隱藏",
        "card.stats": "啟動 %d 次・最後：%@",
        "stats.never": "從未啟動",
        "help.unfav": "取消最愛",
        "help.fav": "加入最愛",
        "help.openSteam": "在 Steam 開啟商店頁",
        "help.edit": "編輯",
        "help.editAuth": "編輯（需驗證）",
        "cover.none": "無圖片",
        "help.lock": "上鎖：隱藏 EXE / APP 按鈕，編輯需驗證",
        "auth.title": "需要驗證身分",
        "auth.checking": "正在驗證…",
        "common.cancel": "取消",
        "auth.retry": "重試",
        "auth.prompt": "請使用 Touch ID 或輸入登入密碼",
        "auth.canceled": "已取消驗證",
        "auth.failed": "驗證失敗，請再試一次",
        "auth.unavailable": "無法使用系統驗證：%@",
        "auth.unknownError": "未知錯誤",
        "auth.reason": "編輯「%@」",
        "edit.titleNew": "新增遊戲",
        "edit.titleEdit": "編輯遊戲",
        "edit.uploadImage": "上傳圖片",
        "edit.resetCrop": "重設位置",
        "edit.cropHint": "拖曳圖片可調整顯示範圍\n可將圖片拖到左側區域\n支援 JPG、PNG、WEBP、GIF",
        "edit.displayName": "顯示名稱",
        "edit.gameName": "遊戲名稱",
        "help.copyToDisplay": "複製到顯示名稱",
        "edit.desc": "內容說明（%@）",
        "edit.appid": "AppID",
        "edit.fetchNew": "Steam 抓圖＆說明",
        "edit.fetchUpdate": "Steam 更新",
        "edit.noAppIDHint": "未填 AppID：按「%@」會用搜尋詞比對。",
        "edit.appIDHelp": "也可以到 Steam 商店頁，網址 store.steampowered.com/app/ 後面的數字就是 AppID。",
        "edit.openSteamSearch": "開啟 Steam 搜尋此遊戲",
        "edit.hasAppIDHint": "已填 AppID：按「%@」會用此 AppID 抓圖與說明",
        "edit.sectionPC": "PC 遊戲（CrossOver）",
        "edit.exePath": "EXE 完整路徑",
        "edit.bottle": "Bottle 名稱（留空預設 Steam）",
        "edit.sectionApp": "Mac App（.app）",
        "edit.appPath": ".app 完整路徑（可留空）",
        "edit.thisGame": "此遊戲",
        "edit.hide": "隱藏",
        "edit.lock": "上鎖",
        "common.delete": "刪除",
        "common.save": "儲存",
        "edit.err.appIDNumeric": "AppID 必須是純數字",
        "edit.err.appIDNumericOrEmpty": "AppID 必須是純數字，或留空",
        "edit.err.needTerm": "請先填入名稱、搜尋詞或 AppID",
        "edit.err.nameEmpty": "名稱不可為空",
        "edit.err.needPath": "請至少填入 EXE 或 .app 路徑",
        "warn.exeMissing": "EXE 路徑不存在",
        "warn.appMissing": ".app 路徑不存在",
        "warn.sep": "、",
        "warn.saved": "注意：%@，已照樣儲存。",
        "status.fetchingID": "使用 AppID %@ 抓取中…",
        "status.matching": "依搜尋詞比對 Steam 中…",
        "status.nameGot": "遊戲名稱（%@）：%@",
        "status.nameMissing": "Steam 未提供遊戲名稱（%@），未變更",
        "status.descLang": "說明(%@)",
        "status.matched": "比對到：%@（相似度 %.2f）。%@，%@，請按儲存",
        "status.updated": "已更新。%@，%@，請按儲存",
        "guide.s.layout": "排列",
        "guide.s.card": "卡片",
        "guide.s.edit": "編輯視窗",
        "guide.add.4": "把 .app 拖到主視窗或 Dock 圖示上，會開啟新增視窗並自動填入路徑與名稱",
        "guide.layout.1": "工具列的「並排／橫列」可切換卡片排列方式，選擇會保存",
        "guide.launch.5": "選單列中，同時有 EXE 與 APP 的遊戲會顯示子選單；只有一種時直接顯示遊戲名稱",
        "guide.card.1": "名稱超出寬度會以「…」省略；同一排的卡片高度一致",
        "guide.edit.1": "編輯視窗的「遊戲名稱」旁，按 ↑ 圖示可把它複製到顯示名稱",
        "guide.edit.2": "未填 AppID 時，編輯視窗會提供「在 Steam 搜尋此遊戲」連結，方便查找 AppID",
        "guide.edit.3": "編輯視窗底部的「此遊戲」列可勾選「隱藏」與「上鎖」",
        "guide.steam.5": "抓取後，遊戲名稱會自動換成 Steam 英文名；說明語言依設定中的選擇",
        "guide.lock.4": "上鎖與隱藏的遊戲不會出現在選單列",
        "guide.settings.5": "介面語言可選繁體中文或 English，設定與主視窗會即時切換；選單列標題需重新啟動",
        "guide.settings.6": "卡片文字大小：可在設定的「卡片文字」中調整名稱與說明的字體大小",
        "status.appstore.got": "已取得 Mac App Store 資料：%@，請按儲存",
        "toolbar.backup": "備份",
        "backup.noFile": "找不到 games.json，無法備份：%@",
        "backup.done": "已備份：%@",
        "backup.failed": "備份失敗：%@",
        "drop.unsupported": "請拖入 .app 或 .exe 檔案",
        "drop.noWine": "找不到 CrossOver wine，請到設定（⌘,）確認路徑：%@",
        "badge.new": "新入庫",
        "cx.enable": "啟用 CrossOver / EXE 功能",
        "dup.title": "已存在相同的項目",
        "dup.message": "「%@」已經在清單中。",
        "dup.openExisting": "開啟既有項目",
        "dup.addAnyway": "仍然新增",
        "menu.settings": "設定…",
        "toolbar.data": "資料",
        "toolbar.restore": "還原",
        "toolbar.clearData": "清空",
        "help.data": "備份、還原與清空",
        "help.restoreZip": "從 zip 備份還原（會先確認）",
        "help.clearData": "清空所有遊戲與圖片（會先自動備份）",
        "backup.zip.fail": "壓縮失敗：%@",
        "restore.noJSON": "壓縮檔中找不到 games.json",
        "restore.badFormat": "games.json 格式錯誤：%@",
        "restore.unsafe": "壓縮檔含有不安全的路徑，已取消還原",
        "restore.confirmTitle": "還原備份",
        "restore.confirm": "將以備份取代目前的 %d 筆資料與所有圖片，是否繼續？",
        "restore.done": "已還原 %d 筆資料（%d 筆圖片遺失，已清除圖片設定）",
        "clear.title": "清空所有資料",
        "clear.confirm": "將刪除所有遊戲與圖片。清空前會先自動備份到 backups/，是否繼續？",
        "clear.done": "已清空。安全備份：%@",
        "common.continue": "繼續",
        "edit.launchArgs": "啟動參數（選填，例如 -windowed）",
        "section.imageCache": "圖片快取",
        "imageCache.enable": "啟用圖片快取",
        "imageCache.note": "關閉後每次顯示都會從磁碟讀取圖片，記憶體用量較低但捲動可能較慢。",
        "imageCache.clear": "清除快取",
        "section.autoCycle": "自動循環",
        "autoCycle.enable": "無操作後自動移到下一個",
        "autoCycle.seconds": "等待秒數",
        "folder.noExe": "「%@」中找不到可用的 .exe",
        "exe.pick.title": "選擇執行檔",
        "exe.pick.hint": "找到多個 .exe，請選擇要作為執行目標的檔案。",
        "exe.pick.confirm": "選擇",
        "remove.setting": "移除區（留空＝遊戲所在磁碟的「遊戲移除區」）",
        "remove.button": "移除遊戲…",
        "remove.title": "移除遊戲",
        "remove.source": "遊戲目錄（將被移動）",
        "remove.destination": "移除區",
        "remove.note": "遊戲目錄會被移到移除區（不是刪除），並從 games.json 移除此項目。",
        "remove.noDir": "找不到遊戲目錄，請手動選擇",
        "remove.related": "有 %d 筆其他項目位於此目錄，移動後會失效",
        "remove.chooseDir": "選擇目錄…",
        "remove.pickHint": "選擇要移動的遊戲目錄",
        "remove.confirm": "移除",
        "remove.working": "移動中…",
        "remove.done": "已移除，目錄位於：%@",
        "remove.failed": "移除失敗：%@\n可到設定（⌘,）→ 資料 更改移除區位置。",
        "remove.err.forbidden": "不允許移動此路徑：%@",
        "remove.err.tooShallow": "路徑層級太淺，無法移動：%@",
        "remove.err.missing": "目錄不存在：%@",
        "remove.err.inTrash": "目錄已在移除區內：%@",
        "remove.recordOnly": "只刪除記錄",
        "storage.pathInvalid": "路徑無效，可在編輯視窗中自動更換路徑",
        "relocate.section": "路徑",
        "relocate.auto": "自動更換路徑",
        "relocate.searching": "在所選位置搜尋中…",
        "relocate.found": "找到新位置：%@",
        "relocate.notFound": "在所選位置找不到同名的 EXE（%@）",
        "relocate.choose": "選擇搜尋位置…",
        "relocate.apply": "套用",
        "relocate.ok": "路徑正常",
        "batch.title": "批次導入（%d 筆）",
        "batch.recheckAll": "全部重新搜尋",
        "batch.legend": "綠勾＝已比對　橘問號＝需選執行檔　紅＝找不到 exe",
        "batch.name": "名稱",
        "batch.appid": "AppID",
        "batch.searchAgain": "重新搜尋",
        "batch.commit": "導入 %d 筆",
        "batch.done": "已導入 %d 筆，略過 %d 筆",
        "tags.section": "分類標籤（Steam）",
        "tags.fetch": "從 Steam 取得標籤",
        "tags.none": "尚未取得標籤，請先填入 AppID 後按「從 Steam 取得標籤」",
        "tags.count": "已選 %d 個",
        "tags.fetched": "已取得 %d 個標籤，請勾選分類",
        "tags.failed": "取得標籤失敗：%@",
        "filter.tags": "標籤篩選",
        "filter.tagsCount": "標籤（%d）",
        "filter.clear": "清除篩選",
        "filter.noTags": "尚無標籤",
        "filter.help": "依 Steam 標籤篩選（可複選，需同時符合）",
        "env.section": "執行環境（macOS）",
        "env.group.sync": "同步",
        "env.group.graphics": "圖形",
        "env.msync.note": "降低 CPU 同步開銷",
        "env.dxvkAsync.note": "非同步著色器編譯，減少卡頓",
        "env.hud.note": "顯示幀率",
        "env.dxmt.note": "Metal 轉譯路徑，依 CrossOver 版本支援",
        "env.dlss.note": "DLSS 需要 NVIDIA 硬體與驅動，macOS 無法使用，已停用",
        "env.raw": "環境變數（原始字串）",
        "focus.cells.full": "全寬",
        "focus.cells.n": "%d 格",
        "focus.play": "輪流展示",
        "grid.cols": "欄數",
        "grid.cols.n": "%d 欄",
    ],
    "en": [
        "app.name": "Game Launcher",
        "menu.empty": "No favorite games yet",
        "menu.launchEXE": "Launch EXE",
        "menu.launchAPP": "Launch APP",
        "menu.openMain": "Open Main Window",
        "menu.quit": "Quit",
        "lang.system": "Follow System",
        "menu.help": "GameLauncher Help",
        "guide.window": "GameLauncher Help",
        "guide.title": "GameLauncher User Guide",
        "guide.footer": "Data is stored by default in ~/Library/Application Support/GameLauncher/",
        "guide.s.add": "Add & Edit",
        "guide.s.search": "Search",
        "guide.s.launch": "Launch",
        "guide.s.steam": "Steam",
        "guide.s.image": "Images",
        "guide.s.lock": "Lock & Hide",
        "guide.s.settings": "Settings (⌘,)",
        "guide.add.1": "Use the + button in the toolbar to add a game; new items go to the top",
        "guide.add.2": "Click the pencil icon on a card to edit; locked games show a lock icon",
        "guide.add.3": "The edit window lets you set display name, game name (Steam English name), description, AppID, EXE, Bottle, and .app path",
        "guide.search.1": "The search bar above filters by display name or description",
        "guide.search.2": "Search applies to both Favorites and All Games",
        "guide.launch.1": "EXE button: runs a Windows game via CrossOver's wine",
        "guide.launch.2": "APP button: launches a Mac application",
        "guide.launch.3": "If only one option is set, only its button is shown",
        "guide.launch.4": "The menu bar icon quickly launches favorite games",
        "guide.steam.3": "The AppID is the number after store.steampowered.com/app/ in the Steam store URL",
        "guide.steam.4": "The link icon on a card opens the Steam store page",
        "guide.image.1": "Drag an image onto the preview, or click Upload Image",
        "guide.image.2": "Drag the preview to adjust the visible area; Reset Position returns to center",
        "guide.image.3": "Cropping only stores coordinates and never modifies the original image",
        "guide.lock.1": "Lock: hides EXE / APP buttons; editing requires macOS authentication (Touch ID or login password)",
        "guide.lock.3": "Show temporarily: in Settings (⌘,), enable “Show hidden games temporarily”; hidden again after restart",
        "guide.settings.1": "CrossOver wine path and default bottle",
        "guide.settings.2": "Data folder (after changing, move games.json and images/ yourself)",
        "guide.settings.3": "Steam store and description languages, match threshold, timeout",
        "guide.settings.4": "Number of favorites shown in the menu bar",
        "guide.lock.2": "Hide: check “Hidden” to remove the game from the main view and search",
        "guide.steam.1": "Enter an AppID and click Steam Update to fetch the cover and description by AppID",
        "guide.steam.2": "Without an AppID, click Steam Fetch to match Steam by game name",
        "section.language": "Interface Language",
        "ui.language": "Language",
        "section.data": "Data",
        "data.folder": "Folder",
        "choose": "Choose…",
        "data.note": "After changing the folder, move games.json and images/ to the new location, then press Reload in the toolbar.",
        "section.card": "Card Text",
        "card.nameSize": "Name size",
        "card.descSize": "Description size",
        "section.steam": "Steam",
        "steam.storeLang": "Store language",
        "steam.descLang": "Description language",
        "steam.threshold": "Match threshold",
        "steam.timeout": "Timeout (sec)",
        "section.crossover": "CrossOver",
        "cx.wine": "wine executable path",
        "cx.bottle": "Default bottle name",
        "section.menu": "Menu Bar",
        "menu.count": "Favorites shown: %d",
        "menu.note": "Click a game in the menu bar to launch it quickly.",
        "section.hidden": "Hidden Games",
        "hidden.count": "Hidden games",
        "hidden.unit": "%d",
        "hidden.show": "Show hidden games temporarily",
        "hidden.note": "This switch is not saved. Hidden games are hidden again after restart.",
        "reset": "Reset to Defaults",
        "steam.err.invalidAppID": "AppID must be numeric only",
        "steam.err.notFound": "No matching game found on Steam (search: %@)",
        "steam.err.noCover": "AppID %@ has no usable cover image. Please check the AppID.",
        "steam.err.http": "Steam returned an error (HTTP %d)",
        "store.loadFailed": "Unable to read games.json: %@",
        "store.saveFailed": "Save failed: %@",
        "store.imageDeleteFailed": "Failed to delete image: %@",
        "store.appNotFound": ".app not found. The link may be broken:\n%@",
        "store.launchFailed": "Launch failed: %@",
        "store.exeNotFound": "EXE not found:\n%@",
        "store.wineNotFound": "CrossOver wine not found. Check the path in Settings (⌘,):\n%@",
        "store.exeLaunchFailed": "Failed to launch EXE: %@",
        "store.uploadFailed": "Upload failed: %@",
        "search.placeholder": "Search name or description",
        "help.clear": "Clear",
        "section.favorites": "★ Favorites (%d)",
        "section.all": "All Games (%d)",
        "empty.none": "No games to show",
        "empty.noMatch": "No games match “%@”",
        "toolbar.layout": "Layout",
        "layout.grid": "Grid",
        "layout.list": "List",
        "help.layout": "Switch between grid and list",
        "toolbar.reload": "Reload",
        "toolbar.add": "Add",
        "alert.title": "Notice",
        "alert.ok": "OK",
        "drop.needApp": "Please drop a .app file",
        "img.type": "Only JPG, PNG, WEBP, and GIF are supported",
        "help.locked": "Locked",
        "help.hidden": "Hidden",
        "card.stats": "Launched %d times · Last: %@",
        "stats.never": "Never",
        "help.unfav": "Remove from favorites",
        "help.fav": "Add to favorites",
        "help.openSteam": "Open Steam store page",
        "help.edit": "Edit",
        "help.editAuth": "Edit (authentication required)",
        "cover.none": "No image",
        "help.lock": "Lock: hides EXE / APP buttons; editing requires authentication",
        "auth.title": "Authentication Required",
        "auth.checking": "Verifying…",
        "common.cancel": "Cancel",
        "auth.retry": "Retry",
        "auth.prompt": "Use Touch ID or enter your login password",
        "auth.canceled": "Authentication canceled",
        "auth.failed": "Authentication failed. Please try again.",
        "auth.unavailable": "System authentication unavailable: %@",
        "auth.unknownError": "Unknown error",
        "auth.reason": "Edit “%@”",
        "edit.titleNew": "New Game",
        "edit.titleEdit": "Edit Game",
        "edit.uploadImage": "Upload Image",
        "edit.resetCrop": "Reset Position",
        "edit.cropHint": "Drag the image to adjust the visible area\nYou can also drop an image onto the preview\nSupports JPG, PNG, WEBP, GIF",
        "edit.displayName": "Display Name",
        "edit.gameName": "Game Name",
        "help.copyToDisplay": "Copy to display name",
        "edit.desc": "Description (%@)",
        "edit.appid": "AppID",
        "edit.fetchNew": "Steam Fetch",
        "edit.fetchUpdate": "Steam Update",
        "edit.noAppIDHint": "No AppID: “%@” will match by search term.",
        "edit.appIDHelp": "You can also find it on the Steam store page: the number after store.steampowered.com/app/ is the AppID.",
        "edit.openSteamSearch": "Search this game on Steam",
        "edit.hasAppIDHint": "AppID set: “%@” will fetch the image and description with this AppID.",
        "edit.sectionPC": "PC Game (CrossOver)",
        "edit.exePath": "EXE full path",
        "edit.bottle": "Bottle name (default: Steam)",
        "edit.sectionApp": "Mac App (.app)",
        "edit.appPath": ".app full path (optional)",
        "edit.thisGame": "This game",
        "edit.hide": "Hidden",
        "edit.lock": "Locked",
        "common.delete": "Delete",
        "common.save": "Save",
        "edit.err.appIDNumeric": "AppID must be numeric only",
        "edit.err.appIDNumericOrEmpty": "AppID must be numeric, or left empty",
        "edit.err.needTerm": "Enter a name, search term, or AppID first",
        "edit.err.nameEmpty": "Name cannot be empty",
        "edit.err.needPath": "Enter at least an EXE or .app path",
        "warn.exeMissing": "EXE path does not exist",
        "warn.appMissing": ".app path does not exist",
        "warn.sep": ", ",
        "warn.saved": "Note: %@. Saved anyway.",
        "status.fetchingID": "Fetching with AppID %@…",
        "status.matching": "Matching Steam by search term…",
        "status.nameGot": "Game name (%@): %@",
        "status.nameMissing": "Steam did not provide a game name (%@); unchanged",
        "status.descLang": "Description (%@)",
        "status.matched": "Matched: %@ (similarity %.2f). %@, %@. Click Save.",
        "status.updated": "Updated. %@, %@. Click Save.",
        "guide.s.layout": "Layout",
        "guide.s.card": "Cards",
        "guide.s.edit": "Edit Window",
        "guide.add.4": "Drag a .app onto the main window or the Dock icon to open the Add window with the path and name filled in",
        "guide.layout.1": "Use the Grid / List switch in the toolbar to change the card layout; your choice is saved",
        "guide.launch.5": "In the menu bar, games with both EXE and APP open a submenu; with only one option, the game name launches directly",
        "guide.card.1": "Long names are truncated with “…”; cards in the same row have equal height",
        "guide.edit.1": "In the Edit window, click the ↑ button next to Game Name to copy it to Display Name",
        "guide.edit.2": "Without an AppID, the Edit window offers a “Search this game on Steam” link to help you find it",
        "guide.edit.3": "The “This game” row at the bottom of the Edit window has Hidden and Locked checkboxes",
        "guide.steam.5": "After fetching, the game name is replaced with the Steam English name; the description language follows Settings",
        "guide.lock.4": "Locked and hidden games do not appear in the menu bar",
        "guide.settings.5": "Interface language can be 繁體中文 or English; the settings and main window switch immediately, menu bar titles update after restart",
        "guide.settings.6": "Card text size: adjust the name and description font sizes under “Card Text” in Settings",
        "status.appstore.got": "Fetched Mac App Store data: %@. Click Save.",
        "toolbar.backup": "Backup",
        "backup.noFile": "games.json not found; cannot back up: %@",
        "backup.done": "Backed up: %@",
        "backup.failed": "Backup failed: %@",
        "drop.unsupported": "Please drop a .app or .exe file",
        "drop.noWine": "CrossOver wine not found. Check the path in Settings (⌘,): %@",
        "badge.new": "NEW",
        "cx.enable": "Enable CrossOver / EXE features",
        "dup.title": "Duplicate Found",
        "dup.message": "“%@” is already in your list.",
        "dup.openExisting": "Open Existing",
        "dup.addAnyway": "Add Anyway",
        "menu.settings": "Settings…",
        "help.backup": "Export backup zip (games.json + images)",
        "toolbar.data": "Data",
        "toolbar.restore": "Restore",
        "toolbar.clearData": "Clear",
        "help.data": "Backup, restore, and clear",
        "help.restoreZip": "Restore from a zip backup (asks first)",
        "help.clearData": "Delete all games and images (backs up first)",
        "backup.zip.fail": "Zip failed: %@",
        "restore.noJSON": "games.json not found in the zip",
        "restore.badFormat": "Invalid games.json: %@",
        "restore.unsafe": "The zip contains unsafe paths. Restore cancelled.",
        "restore.confirmTitle": "Restore Backup",
        "restore.confirm": "This will replace the current %d games and all images with the backup. Continue?",
        "restore.done": "Restored %d games (%d images missing; image settings cleared)",
        "clear.title": "Clear All Data",
        "clear.confirm": "This deletes all games and images. A backup is saved to backups/ first. Continue?",
        "clear.done": "Cleared. Safety backup: %@",
        "common.continue": "Continue",
        "edit.launchArgs": "Launch arguments (optional, e.g. -windowed)",
        "section.imageCache": "Image Cache",
        "imageCache.enable": "Enable image cache",
        "imageCache.note": "When off, images are read from disk on every draw. Uses less memory but scrolling may be slower.",
        "imageCache.clear": "Clear Cache",
        "section.autoCycle": "Auto Cycle",
        "autoCycle.enable": "Move to next item after idle",
        "autoCycle.seconds": "Idle seconds",
        "folder.noExe": "No usable .exe found in “%@”",
        "exe.pick.title": "Choose Executable",
        "exe.pick.hint": "Multiple .exe files were found. Choose the one to launch.",
        "exe.pick.confirm": "Choose",
        "remove.setting": "Removal folder (empty = “遊戲移除區” on the game's volume)",
        "remove.button": "Remove Game…",
        "remove.title": "Remove Game",
        "remove.source": "Game folder (will be moved)",
        "remove.destination": "Removal folder",
        "remove.note": "The game folder is moved to the removal folder (not deleted), and this entry is removed from games.json.",
        "remove.noDir": "Game folder not found. Please choose it.",
        "remove.related": "%d other entries are inside this folder and will break",
        "remove.chooseDir": "Choose Folder…",
        "remove.pickHint": "Choose the game folder to move",
        "remove.confirm": "Remove",
        "remove.working": "Moving…",
        "remove.done": "Removed. Folder moved to: %@",
        "remove.failed": "Removal failed: %@\nYou can change the removal folder in Settings (⌘,).",
        "remove.err.forbidden": "Not allowed to move this path: %@",
        "remove.err.tooShallow": "Path is too shallow to move: %@",
        "remove.err.missing": "Folder does not exist: %@",
        "remove.err.inTrash": "Folder is already in the removal folder: %@",
        "remove.recordOnly": "Delete Record Only",
        "storage.pathInvalid": "Path is invalid. Use Relocate in the editor to fix it.",
        "relocate.section": "Path",
        "relocate.auto": "Relocate Path Automatically",
        "relocate.searching": "Searching the chosen location…",
        "relocate.found": "Found new location: %@",
        "relocate.notFound": "No matching EXE found in the chosen location (%@)",
        "relocate.choose": "Choose Search Location…",
        "relocate.apply": "Apply",
        "relocate.ok": "Path OK",
        "batch.title": "Batch Import (%d)",
        "batch.recheckAll": "Recheck All",
        "batch.legend": "Green check = matched   Orange ? = choose exe   Red = no exe found",
        "batch.name": "Name",
        "batch.appid": "AppID",
        "batch.searchAgain": "Search Again",
        "batch.commit": "Import %d",
        "batch.done": "Imported %d, skipped %d",
        "tags.section": "Tags (Steam)",
        "tags.fetch": "Fetch Tags from Steam",
        "tags.none": "No tags yet. Enter an AppID and click Fetch Tags from Steam.",
        "tags.count": "%d selected",
        "tags.fetched": "Fetched %d tags. Select the categories.",
        "tags.failed": "Failed to fetch tags: %@",
        "filter.tags": "Tags",
        "filter.tagsCount": "Tags (%d)",
        "filter.clear": "Clear Filter",
        "filter.noTags": "No tags yet",
        "filter.help": "Filter by Steam tags (multiple, all must match)",
        "env.section": "Runtime (macOS)",
        "env.group.sync": "Sync",
        "env.group.graphics": "Graphics",
        "env.msync.note": "Lower CPU sync overhead",
        "env.dxvkAsync.note": "Async shader compile, less stutter",
        "env.hud.note": "Show frame rate",
        "env.dxmt.note": "Metal translation path, depends on CrossOver version",
        "env.dlss.note": "DLSS needs NVIDIA hardware and drivers and is not available on macOS, so it is disabled",
        "env.raw": "Environment variables (raw)",
        "focus.cells.full": "Full width",
        "focus.cells.n": "%d cells",
        "focus.play": "Rotate",
        "grid.cols": "Columns",
        "grid.cols.n": "%d columns",
    ],
]

// MARK: - 設定

final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    static let defaultWine = "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine"
    static let defaultDataDir = "~/Library/Application Support/GameLauncher"


    /// 使用者選擇："system"（跟隨系統）、"zh"、"en"
    @Published var languageMode: String {
        didSet {
            UserDefaults.standard.set(languageMode, forKey: "languageMode")
            refreshUILanguage()
        }
    }

    /// 實際生效的介面語言："zh" 或 "en"，由 languageMode 計算，tr() 讀取這個值
    @Published private(set) var uiLanguage: String = "zh"

    /// 依 languageMode 決定實際語言；跟隨系統時看 macOS 的偏好語言
    func refreshUILanguage() {
        switch languageMode {
        case "zh", "en":
            uiLanguage = languageMode
        default:
            let sys = Locale.preferredLanguages.first ?? "en"
            uiLanguage = sys.hasPrefix("zh") ? "zh" : "en"
        }
    }
    
    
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
    /// 暫時顯示隱藏遊戲，不保存，重新啟動後恢復隱藏
    @Published var showHiddenNow = false
    @Published var listLayout: Bool {
        didSet { UserDefaults.standard.set(listLayout, forKey: "listLayout") }
    }
    @Published var nameSize: Double {
        didSet { UserDefaults.standard.set(nameSize, forKey: "nameSize") }
    }
    @Published var descSize: Double {
        didSet { UserDefaults.standard.set(descSize, forKey: "descSize") }
    }
    
    /// 移除遊戲時，遊戲目錄會移動到此資料夾
    @Published var removalDirectory: String {
        didSet { UserDefaults.standard.set(removalDirectory, forKey: "removalDirectory") }
    }

    /// 圖片快取開關：關閉時每次繪製都從磁碟讀取
    @Published var imageCacheEnabled: Bool {
        didSet { UserDefaults.standard.set(imageCacheEnabled, forKey: "imageCacheEnabled") }
    }
    
    
    
    /// 無操作後自動循環焦點
    @Published var autoCycleEnabled: Bool {
        didSet { UserDefaults.standard.set(autoCycleEnabled, forKey: "autoCycleEnabled") }
    }

    /// 無操作等待秒數
    @Published var autoCycleSeconds: Double {
        didSet { UserDefaults.standard.set(autoCycleSeconds, forKey: "autoCycleSeconds") }
    }
    
    /// 清單欄數：1...5
    @Published var gridColumns: Int {
        didSet { UserDefaults.standard.set(gridColumns, forKey: "gridColumns") }
    }
    
    
#if FULL_VERSION
    
    

    /// 完整版：CrossOver / EXE 功能可自由開關，預設關閉
    @Published var crossOverEnabled: Bool {
        didSet { UserDefaults.standard.set(crossOverEnabled, forKey: "crossOverEnabled") }
    }
#else
    /// 一般版：CrossOver 功能固定停用，不可更動
    var crossOverEnabled: Bool { false }
#endif
    
    
    private init() {
        let d = UserDefaults.standard
        languageMode = d.string(forKey: "languageMode") ?? "system"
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
        listLayout = d.bool(forKey: "listLayout")
        nameSize = d.object(forKey: "nameSize") == nil ? 22 : d.double(forKey: "nameSize")
        descSize = d.object(forKey: "descSize") == nil ? 15 : d.double(forKey: "descSize")
        
        
        removalDirectory = d.string(forKey: "removalDirectory") ?? ""
        
        
        
#if FULL_VERSION
        crossOverEnabled = d.object(forKey: "crossOverEnabled") == nil ? false : d.bool(forKey: "crossOverEnabled")


#endif
        imageCacheEnabled = d.object(forKey: "imageCacheEnabled") == nil ? true : d.bool(forKey: "imageCacheEnabled")
        
        autoCycleEnabled = d.bool(forKey: "autoCycleEnabled")
        autoCycleSeconds = d.object(forKey: "autoCycleSeconds") == nil ? 15 : d.double(forKey: "autoCycleSeconds")
        
        gridColumns = d.object(forKey: "gridColumns") == nil ? 3 : d.integer(forKey: "gridColumns")
 
        refreshUILanguage()
    }

    /// 資料夾的實際 URL（已展開 ~）
    var dataURL: URL {
        URL(fileURLWithPath: (dataDirectory as NSString).expandingTildeInPath, isDirectory: true)
    }

    /// 恢復預設值（不包含介面語言，避免切換後又跳回去）
    func resetToDefaults() {
        crossOverWine = Self.defaultWine
        defaultBottle = "Steam"
        dataDirectory = Self.defaultDataDir
        storeLanguage = "english"
        storeCountry = "US"
        descriptionLanguage = "english"
        descriptionCountry = "US"
        matchThreshold = 0.6
        requestTimeout = 15
        menuFavoriteCount = 10
        listLayout = false
        nameSize = 22
        descSize = 15
        imageCacheEnabled = true
        autoCycleEnabled = false
        autoCycleSeconds = 15
 
        gridColumns = 3
        
        removalDirectory = ""
        
    }
}

// MARK: - Steam 語言清單

struct SteamLanguage: Identifiable {
    let id: String     // Steam API 的 l 參數
    let cc: String     // 對應的地區代碼
    let label: String  // 選單顯示名稱
}

let steamLanguages: [SteamLanguage] = [
    SteamLanguage(id: "english",    cc: "US", label: "English"),
    SteamLanguage(id: "tchinese",   cc: "TW", label: "繁體中文"),
    SteamLanguage(id: "schinese",   cc: "CN", label: "简体中文"),
    SteamLanguage(id: "japanese",   cc: "JP", label: "日本語"),
    SteamLanguage(id: "koreana",    cc: "KR", label: "한국어"),
    SteamLanguage(id: "german",     cc: "DE", label: "Deutsch"),
    SteamLanguage(id: "french",     cc: "FR", label: "Français"),
    SteamLanguage(id: "spanish",    cc: "ES", label: "Español"),
    SteamLanguage(id: "latam",      cc: "MX", label: "Español (Latinoamérica)"),
    SteamLanguage(id: "italian",    cc: "IT", label: "Italiano"),
    SteamLanguage(id: "portuguese", cc: "PT", label: "Português"),
    SteamLanguage(id: "brazilian",  cc: "BR", label: "Português (Brasil)"),
    SteamLanguage(id: "russian",    cc: "RU", label: "Русский"),
    SteamLanguage(id: "polish",     cc: "PL", label: "Polski"),
    SteamLanguage(id: "czech",      cc: "CZ", label: "Čeština"),
    SteamLanguage(id: "hungarian",  cc: "HU", label: "Magyar"),
    SteamLanguage(id: "turkish",    cc: "TR", label: "Türkçe"),
    SteamLanguage(id: "thai",       cc: "TH", label: "ไทย"),
    SteamLanguage(id: "vietnamese", cc: "VN", label: "Tiếng Việt"),
    SteamLanguage(id: "indonesian", cc: "ID", label: "Bahasa Indonesia"),
    SteamLanguage(id: "arabic",     cc: "SA", label: "العربية"),
    SteamLanguage(id: "bulgarian",  cc: "BG", label: "Български"),
    SteamLanguage(id: "danish",     cc: "DK", label: "Dansk"),
    SteamLanguage(id: "dutch",      cc: "NL", label: "Nederlands"),
    SteamLanguage(id: "finnish",    cc: "FI", label: "Suomi"),
    SteamLanguage(id: "greek",      cc: "GR", label: "Ελληνικά"),
    SteamLanguage(id: "norwegian",  cc: "NO", label: "Norsk"),
    SteamLanguage(id: "romanian",   cc: "RO", label: "Română"),
    SteamLanguage(id: "swedish",    cc: "SE", label: "Svenska"),
    SteamLanguage(id: "ukrainian",  cc: "UA", label: "Українська"),
]

// MARK: - 設定畫面

struct SettingsView: View {
    @ObservedObject private var s = AppSettings.shared
    @EnvironmentObject var store: GameStore

    private var hiddenCount: Int {
        store.apps.filter { $0.isHidden }.count
    }

    var body: some View {
        Form {
            Section(tr("section.language")) {
                Picker(tr("ui.language"), selection: $s.languageMode) {
                    Text(tr("lang.system")).tag("system")
                    Text("繁體中文").tag("zh")
                    Text("English").tag("en")
                }
            }

            Section(tr("section.data")) {
                HStack {
                    TextField(tr("data.folder"), text: $s.dataDirectory)
                    Button(tr("choose")) {
                        if let p = pickPath(folder: true) { s.dataDirectory = p }
                    }
                }
                Text(tr("data.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                
                LabeledContent(tr("remove.setting")) {
                    HStack {
                        TextField("", text: $s.removalDirectory)
                            .frame(minWidth: 240)
                        Button(tr("choose")) {
                            if let p = pickPath(folder: true) { s.removalDirectory = p }
                        }
                    }
                }
                
                
            }

            Section(tr("section.card")) {
                LabeledContent(tr("card.nameSize")) {
                    HStack {
                        Slider(value: $s.nameSize, in: 12...30, step: 1)
                        Text("\(Int(s.nameSize))").monospacedDigit()
                            .frame(width: 36, alignment: .trailing)
                    }
                }
                LabeledContent(tr("card.descSize")) {
                    HStack {
                        Slider(value: $s.descSize, in: 12...30, step: 1)
                        Text("\(Int(s.descSize))").monospacedDigit()
                            .frame(width: 36, alignment: .trailing)
                    }
                }
                

                
            }

            Section(tr("section.steam")) {
                Picker(tr("steam.storeLang"), selection: languageBinding(\.storeLanguage, \.storeCountry)) {
                    ForEach(steamLanguages) { Text($0.label).tag($0.id) }
                }

                Picker(tr("steam.descLang"), selection: languageBinding(\.descriptionLanguage, \.descriptionCountry)) {
                    ForEach(steamLanguages) { Text($0.label).tag($0.id) }
                }

                LabeledContent(tr("steam.threshold")) {
                    HStack {
                        Slider(value: $s.matchThreshold, in: 0.3...1.0, step: 0.05)
                        Text(String(format: "%.2f", s.matchThreshold))
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }

                LabeledContent(tr("steam.timeout")) {
                    HStack {
                        Slider(value: $s.requestTimeout, in: 5...60, step: 5)
                        Text("\(Int(s.requestTimeout))")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }
            
#if FULL_VERSION
            Section(tr("section.crossover")) {
                Toggle(tr("cx.enable"), isOn: $s.crossOverEnabled)
                if s.crossOverEnabled {
                    HStack {
                        TextField(tr("cx.wine"), text: $s.crossOverWine)
                        Button(tr("choose")) {
                            if let p = pickPath(folder: false) { s.crossOverWine = p }
                        }
                    }
                    TextField(tr("cx.bottle"), text: $s.defaultBottle)
                }
            }
#endif


            Section(tr("section.imageCache")) {
                Toggle(tr("imageCache.enable"), isOn: $s.imageCacheEnabled)
                Text(tr("imageCache.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button(tr("imageCache.clear")) {
                    ImageCache.clear()
                }
            }
            
            Section(tr("section.autoCycle")) {
                Toggle(tr("autoCycle.enable"), isOn: $s.autoCycleEnabled)
                LabeledContent(tr("autoCycle.seconds")) {
                    HStack {
                        Slider(value: $s.autoCycleSeconds, in: 5...120, step: 5)
                        Text("\(Int(s.autoCycleSeconds))").monospacedDigit()
                            .frame(width: 36, alignment: .trailing)
                    }
                }
                .disabled(!s.autoCycleEnabled)
            }
            

            Section(tr("section.menu")) {
                Stepper(tr("menu.count", s.menuFavoriteCount),
                        value: $s.menuFavoriteCount, in: 1...30)
                Text(tr("menu.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section(tr("section.hidden")) {
                LabeledContent(tr("hidden.count")) {
                    Text(tr("hidden.unit", hiddenCount))
                        .monospacedDigit()
                }
                Toggle(tr("hidden.show"), isOn: $s.showHiddenNow)
                Text(tr("hidden.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Button(tr("reset"), role: .destructive) {
                    s.resetToDefaults()
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 580, height: 680)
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



