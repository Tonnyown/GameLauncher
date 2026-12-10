# GameLauncher

一個 macOS 原生應用程式與遊戲啟動器，用來整理與啟動本機的 Mac App，以及透過 CrossOver 執行的 Windows 遊戲（完整版）。
使用 SwiftUI 製作，資料以 JSON 保存在本機，可以自動抓取 Steam 封面與說明，並支援鍵盤操作。

## 版本

本專案分為兩個版本，透過 Xcode 的編譯條件區分：

| 版本 | 編譯條件 | 內容 |
|---|---|---|
| **一般版** | 無（Debug / Release 預設） | Mac App 啟動、Steam 整合、備份、上鎖、隱藏、選單列、鍵盤操作 |
| **完整版** | `FULL_VERSION` | 包含一般版所有功能，並保留 CrossOver / EXE 的資料結構與設定 |

> 目前 EXE 的啟動功能已暫時停用（程式碼保留於 `launchEXE`，但主畫面與選單列不提供 EXE 按鈕）。拖入 `.exe` 仍可新增項目，但無法從 App 啟動。

切換版本：Scheme 的 **Run** 與 **Archive** 中，分別選擇 **Release**（一般版）或 **Full**（完整版）。

## 功能

### 瀏覽與排列

- **並排 / 橫列**：工具列切換卡片網格或單行清單，選擇會保存
- **並排版面**：固定 4 欄，卡片寬度依視窗寬度自動平均分配，左右貼齊邊界並置中
- **搜尋**：搜尋列固定在清單上方，依顯示名稱或說明過濾，同時套用到「我的最愛」與「全部遊戲」
- **★ 我的最愛**：置頂顯示，設為最愛時自動移到清單最前面
- **全部遊戲順序**：NEW 置頂，其餘保持 `games.json` 的原本順序（啟動不會改變位置）
- **NEW 標記**：新增後 24 小時內的項目顯示 NEW

### 焦點與鍵盤操作

- **點擊或鍵盤選取**：點擊卡片或橫列即可設為焦點
- **焦點卡片展開**：並排模式下，焦點卡片獨佔一列，寬度與一整排卡片相同，其餘卡片重新分列
- **橫列放大**：焦點橫列的封面高度加倍，其他橫列不變
- **自動捲動**：焦點移動時，卡片會捲到清單頂端附近
- **鍵盤**：

| 按鍵 | 動作 |
|---|---|
| ← → ↑ ↓ | 移動焦點（並排依排版，橫列依清單順序） |
| Return | 啟動焦點項目的 APP |
| Home / End | 移到第一筆 / 最後一筆 |
| Page Up / Page Down | 一次移動約一屏 |
| ↓（搜尋框中） | 從搜尋框移到清單 |

### 卡片版面

- **一般卡片**：上方封面、下方名稱、說明（4 行）、統計、按鈕列
- **焦點卡片**：全寬背景封面，下半部漸層淡入卡片底色，文字區位於下方，說明最多 2 行
- **橫列**：左側封面（寬度依比例，最多為列寬的 1/3），右側名稱、說明、統計與按鈕
- **封面**：依原圖比例完整顯示（橫列）或以裁切填滿（卡片），拖曳裁切只記錄座標，不修改原圖
- **等高卡片**：同一排卡片高度一致，名稱超出以「…」省略

### 啟動

- **APP**：啟動 Mac 應用程式（.app）
- **路徑檢查**：啟動前確認檔案是否存在，遺失時按鈕變為橘色警告，點擊會開啟編輯視窗並顯示遺失的路徑
- 只設定 APP 路徑時，只顯示 APP 按鈕
- **選單列**：點選單列的遊戲手柄圖示，快速啟動最愛遊戲，數量由設定控制；上鎖與隱藏的遊戲不會出現

### 新增與拖放

- **＋ 新增**：工具列按鈕，新項目放在最前面
- **拖入 .app**：拖到主視窗或 Dock 圖示，開啟新增視窗並預填路徑與名稱
- **拖入 .exe**：目前不接受（EXE 功能暫停）
- **重複檢查**：拖入已存在的路徑時，詢問「開啟既有項目」、「仍然新增」或「取消」

### 編輯與圖片

- **拖曳裁切**：在預覽區拖曳即可調整封面顯示範圍，「重設位置」回到置中
- **上傳圖片**：按按鈕選擇，或直接拖入預覽區（JPG、PNG、WEBP、GIF）
- **刪除遊戲**：清除未被其他遊戲使用的圖片
- **圖片快取**：圖片只解碼一次，覆蓋同名檔案時會自動更新

### Steam 整合

- **AppID 抓取**：填入 AppID 後按「Steam 更新」，用 AppID 抓取封面與說明
- **名稱比對**：未填 AppID 時按「Steam 抓圖＆說明」，用遊戲名稱模糊比對
- **自動更新名稱**：抓取後，遊戲名稱會換成 Steam 英文名稱
- **商店頁連結**：卡片上的連結圖示可開啟 Steam 商店頁
- **語言**：商店語言與說明語言可在設定中選擇（English、繁體中文、簡體中文、日本語、한국어、Deutsch、Français、Español 等）

### Mac App Store 資料

- 編輯視窗中，有 `.app` 路徑時可按「Find Mac App」，依名稱搜尋 Mac App Store，取得圖示與說明

### 上鎖與隱藏

- **上鎖**：隱藏 APP 按鈕，編輯前需通過 macOS 系統驗證（Touch ID 或登入密碼）
- **隱藏**：勾選後主畫面與搜尋不顯示
- **暫時顯示**：設定中打開「暫時顯示隱藏遊戲」，重新啟動後恢復隱藏

### 備份、還原與清空

工具列的「資料」選單：

- **備份**：匯出 `GameLauncher-backup-時間.zip`，內含 `games.json` 與 `images/`
- **還原**：選擇 zip，先驗證格式（安全路徑、games.json 位置、JSON 格式、必填欄位、圖片路徑），通過後才詢問是否取代目前資料
- **清空**：刪除所有遊戲與圖片，清空前自動備份到 `backups/safety-時間.zip`

`backups/` 只保留最近 20 份 zip。

### 多語言

- **介面語言**：設定中可選「跟隨系統」、「繁體中文」或「English」
- **即時切換**：主視窗、設定、編輯與說明視窗會立即切換
- **選單列與 Help 選單**：標題需重新啟動才會更新
- **macOS 標準選單**（App、Edit、View、Window）依系統語言顯示，這是 macOS 的限制

### 設定（⌘,）

- 介面語言
- 資料夾位置
- 卡片文字大小（名稱、說明）
- Steam 商店語言與說明語言、比對門檻、逾時秒數
- 選單列顯示最愛的數量
- 隱藏遊戲數量與暫時顯示開關
- **CrossOver 區塊**（僅完整版）：啟用開關、wine 路徑、預設 Bottle
- 一鍵恢復預設值（不會改變介面語言）

選單列下拉選單中也有「設定…」（⌘,），使用 `SettingsLink` 開啟。

### 說明

- **Help → GameLauncher 說明**（⌘?）：內容文字可選取並複製

## 系統需求

- macOS 14 以上（建議使用最新版）
- Xcode 15 以上
- [CrossOver](https://www.codeweavers.com/crossover)（僅完整版且需要執行 Windows 遊戲時才需要）

## 安裝與執行

1. 用 Xcode 開啟 `GameLauncher.xcodeproj`
2. 選擇 **GameLauncher** Target，在 **Signing & Capabilities** 中設定你的 Team
3. 在 **Product → Scheme → Edit Scheme** 中選擇版本（Release 為一般版，Full 為完整版）
4. 按 **⌘R** 執行，或用 **Product → Archive** 產生正式版

> 本專案目前已關閉 App Sandbox，以便讀取本機資料夾與啟動 CrossOver。

## 下載

到 [Releases](../../releases) 下載最新的 `GameLauncher-x.y.z.dmg`，打開後把 `GameLauncher` 拖進「應用程式」。

第一次開啟時，macOS 可能會阻擋（因為尚未經過 Apple 公證）：
在 Finder 對 App 按右鍵 → **打開** → 再按一次 **打開**。
或在終端機執行：

```bash
xattr -dr com.apple.quarantine /Applications/GameLauncher.app
```

## 資料位置

預設資料夾為：

```
~/Library/Application Support/GameLauncher/
├── games.json      # 遊戲清單
├── images/         # 封面圖片
└── backups/        # 備份 zip 與清空前的安全備份
```

第一次使用時若 `games.json` 不存在，會視為空清單，不會顯示錯誤。

可在設定（⌘,）中更改資料夾位置。更改後需自行把檔案移到新位置，再按工具列的「重新載入」。

### games.json 格式

```json
{
  "apps": [
    {
      "name": "Dave the Diver",
      "link": "/Applications/Dave the Diver.app",
      "image": "images/1868140.jpg",
      "description": "Dive into the Blue Hole...",
      "search": "Dave the Diver",
      "appid": "1868140",
      "exe": "/Volumes/SSD/Games/Dave/Dave.exe",
      "bottle": "Steam",
      "launchArgs": "-windowed",
      "cropX": 0.5,
      "cropY": 0.5,
      "launch_count": 3,
      "last_launched": "2026-12-01 20:15:00",
      "created_at": "2026-12-01 18:00:00",
      "favorite": true,
      "locked": false,
      "hidden": false
    }
  ]
}
```

| 欄位 | 說明 |
|---|---|
| `name` | 顯示名稱 |
| `search` | 遊戲名稱（Steam 英文名），抓取後會更新 |
| `description` | 內容說明 |
| `link` | .app 完整路徑，可留空 |
| `exe` | EXE 完整路徑，可留空（目前暫停使用） |
| `bottle` | CrossOver Bottle 名稱（目前暫停使用） |
| `launchArgs` | 額外啟動參數（目前暫停使用） |
| `appid` | Steam AppID（純數字），用於抓圖與說明 |
| `image` | 封面相對路徑（相對於資料夾） |
| `cropX` / `cropY` | 封面顯示位置 0～1，省略則置中 |
| `launch_count` | 啟動次數 |
| `last_launched` | 最後啟動時間 |
| `created_at` | 新增時間，用於 24 小時內的 NEW 標記 |
| `favorite` | 是否為最愛 |
| `locked` | 是否上鎖 |
| `hidden` | 是否隱藏 |

## 使用方式

- **新增**：工具列的 ＋，或把 .app 拖到主視窗或 Dock 圖示
- **搜尋**：上方搜尋框輸入關鍵字；按 ↓ 可移到清單
- **切換排列**：工具列的「並排 / 橫列」
- **選取**：點擊卡片或橫列，或用方向鍵移動焦點
- **啟動 APP**：按 Return，或點 APP 按鈕
- **編輯**：卡片上的鉛筆圖示（上鎖的遊戲為鎖頭圖示，需先驗證）
- **Steam 抓圖＆說明 / 更新**：編輯視窗中的按鈕
  - 有 AppID：用 AppID 抓取，說明以 Steam 為準
  - 沒有 AppID：用遊戲名稱比對，說明只在為空時填入
- **★ 最愛**：卡片左側的星號
- **上鎖**：編輯視窗「基本資料」標題列右側的勾選框
- **隱藏**：編輯視窗底部「此遊戲」列的勾選框
- **拖曳裁切**：在預覽區拖曳即可移動封面的顯示範圍
- **資料選單**：工具列的「資料」可備份、還原與清空
- **選單列**：點選單列的遊戲手柄圖示，快速啟動最愛遊戲；點「設定…」開啟設定
- **說明**：Help → GameLauncher 說明（⌘?）

## 專案結構

```
GameLauncher/
├── GameLauncherApp.swift   # App 進入點、AppDelegate、選單列、說明視窗
├── ContentView.swift       # 搜尋、排列、焦點與鍵盤導覽、卡片、橫列、編輯視窗、驗證視窗
├── Models.swift            # 資料模型與 GameStore（啟動、路徑檢查、NEW）
├── ImageCache.swift        # 圖片快取
├── Backup.swift            # 備份、還原（含格式驗證）與清空
├── Settings.swift          # 設定、多語言字串（uiStrings）、設定畫面
├── SteamService.swift      # Steam API 與模糊比對
├── AppStoreService.swift   # Mac App Store 查詢
└── scripts/
    └── make_dmg.sh         # 打包 DMG 腳本
```

## 沙盒與上架

目前版本**未開啟 App Sandbox**，因為啟動外部 App 與 CrossOver 在沙盒下無法使用。若要上架 Mac App Store，需要另外做一個沙盒版本，移除 EXE 功能，改用使用者授權的書籤存取外部路徑，並把資料移到沙盒容器內。Mac App Store 也要求 Apple Developer Program（年費 USD 99）與審核。

## 已知限制

- Steam 的 `appdetails` 與 `storesearch` 不是官方公開文件的 API，格式變動時可能需要調整。
- 模糊比對使用 Levenshtein 距離，名稱差異很大時可能找不到，請改用 AppID。
- 上鎖與隱藏只是介面門禁，`games.json` 仍是明文，可直接打開檔案查看。
- 只支援本機檔案，不會自動掃描資料夾。
- 路徑檢查只在畫面重繪時進行，磁碟卸載後需要重新整理才會顯示警告。
- EXE 啟動目前暫停，CrossOver 視窗是否在最前面也無法從外部控制。
- 變更資料夾位置後，需自行搬移 `games.json`、`images/` 與 `backups/`。
- 選單列與 Help 選單的標題需重新啟動才會更新語言。
- 焦點卡片的說明最多顯示 2 行，超出部分會截斷。
- 選單列的圖示目前只使用文字，因為 macOS 選單對自訂圖示支援有限。

## 授權與聲明

本專案僅供個人學習與整理本機遊戲使用。

- 遊戲封面與說明的版權屬於 Valve 與各遊戲發行商，請勿公開散布抓取的內容。
- 本專案與 Valve、Steam、CodeWeavers、CrossOver 均無關聯。
- Windows 遊戲請確保你擁有合法授權。



## Support

If you find GameLauncher useful, you can support its development via PayPal:

**[paypal.me/fAkram977](https://paypal.me/fAkram977)**

Donations are voluntary and do not unlock features or create obligations.




## 授權條款

MIT License（如需其他授權，請自行修改）。