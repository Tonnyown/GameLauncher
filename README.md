# GameLauncher

一個 macOS 原生遊戲與應用程式啟動器，用來整理與啟動本機的 PC 遊戲（透過 CrossOver）與 Mac App。
使用 SwiftUI 製作，資料以 JSON 保存在本機，可以自動抓取 Steam 封面與說明。

## 功能

### 瀏覽與排列

- **並排 / 橫列**：工具列切換卡片網格或單行清單，選擇會保存
- **搜尋**：上方搜尋框可依顯示名稱或說明過濾，同時套用到「我的最愛」與「全部遊戲」
- **★ 我的最愛**：置頂顯示，設為最愛時自動移到清單最前面
- **全部遊戲排序**：依最後啟動時間由近到遠排列，從未啟動的放在最後
- **NEW 標記**：新增後 24 小時內的遊戲會顯示 NEW，並排在「全部遊戲」最前面
- **等高卡片**：同一排的卡片高度一致，名稱超出以「…」省略

### 啟動

- **EXE**：使用 CrossOver 的 wine 直接執行 Windows 遊戲，可指定 Bottle
- **APP**：啟動 Mac 應用程式（.app）
- 只設定其中一種時，只顯示對應的按鈕
- **選單列**：點選單列的遊戲手柄圖示，快速啟動最愛遊戲，數量由設定控制；上鎖與隱藏的遊戲不會出現

### 新增與拖放

- **＋ 新增**：工具列按鈕，新項目放在最前面
- **拖入 .app**：拖到主視窗或 Dock 圖示，開啟新增視窗並預填路徑與名稱
- **拖入 .exe**：拖到主視窗，自動填入 EXE 路徑，並以所在資料夾名稱作為遊戲名稱（若在 `bin`、`Win64` 等子資料夾，會往上一層取名）；若找不到 CrossOver wine 會提示

### 編輯與圖片

- **拖曳裁切**：在預覽區拖曳即可調整封面顯示範圍，「重設位置」回到置中
- **預覽與卡片一致**：編輯預覽與卡片封面使用相同的 340 × 170 比例
- **上傳圖片**：按按鈕選擇，或直接拖入預覽區（支援 JPG、PNG、WEBP、GIF）
- **刪除遊戲**：會清除未被其他遊戲使用的圖片
- **復原**：拖曳裁切只記錄座標，不修改原圖

### Steam 整合

- **AppID 抓取**：填入 AppID 後按「Steam 更新」，用 AppID 抓取封面與說明
- **名稱比對**：未填 AppID 時按「Steam 抓圖＆說明」，用遊戲名稱模糊比對 Steam
- **自動更新名稱**：抓取後，遊戲名稱會換成 Steam 英文名稱
- **商店頁連結**：卡片上的連結圖示可直接開啟 Steam 商店頁
- **語言**：商店語言與說明語言可在設定中選擇，支援多種語言（English、繁體中文、簡體中文、日本語、한국어、Deutsch、Français、Español 等）

### 上鎖與隱藏

- **上鎖**：隱藏 EXE / APP 按鈕，編輯前需通過 macOS 系統驗證（Touch ID 或登入密碼）
- **隱藏**：勾選「隱藏」後，主畫面與搜尋不顯示
- **暫時顯示**：設定中打開「暫時顯示隱藏遊戲」，重新啟動後恢復隱藏

### 備份

- **一鍵備份**：工具列的「備份」按鈕，把 `games.json` 複製到 `backups/`，檔名含時間戳
- 只保留最近 20 份，較舊的會自動刪除
- 備份不包含 `images/`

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
- CrossOver wine 路徑與預設 Bottle
- 選單列顯示最愛的數量
- 隱藏遊戲數量與暫時顯示開關
- 一鍵恢復預設值（不會改變介面語言）

### 說明

- **Help → GameLauncher 說明**（⌘?）：內容文字可選取並複製

## 系統需求

- macOS 14 以上（建議使用最新版）
- Xcode 15 以上
- [CrossOver](https://www.codeweavers.com/crossover)（只有需要執行 Windows 遊戲時才需要）

## 安裝與執行

1. 用 Xcode 開啟 `GameLauncher.xcodeproj`
2. 選擇 **GameLauncher** Target，在 **Signing & Capabilities** 中設定你的 Team
3. 按 **⌘R** 執行，或用 **Product → Archive** 產生正式版

> 本專案已關閉 App Sandbox，以便讀取本機資料夾與啟動 CrossOver。

### 拖放 .exe 到 Dock 圖示（選用）

若要支援把 `.exe` 拖到 Dock 圖示，在 Xcode 的 **TARGETS → GameLauncher → Info → Document Types** 新增一項：

- **Name**：Windows Executable
- **Extensions**：`exe`
- **Role**：Viewer

拖到主視窗不需要此設定。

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
└── backups/        # games.json 備份
```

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
| `exe` | EXE 完整路徑，可留空 |
| `bottle` | CrossOver Bottle 名稱，留空則使用設定中的預設值 |
| `appid` | Steam AppID（純數字），用於抓圖與說明 |
| `image` | 封面相對路徑（相對於資料夾） |
| `cropX` / `cropY` | 封面顯示位置 0～1，省略則置中 |
| `launch_count` | 啟動次數 |
| `last_launched` | 最後啟動時間 |
| `created_at` | 新增時間，用於 24 小時內的 NEW 標記 |
| `favorite` | 是否為最愛 |
| `locked` | 是否上鎖，`true` 時隱藏 EXE / APP 按鈕，編輯需驗證 |
| `hidden` | 是否隱藏，`true` 時主畫面與搜尋不顯示 |

## 使用方式

- **新增**：工具列的 ＋；或把 .app / .exe 拖到主視窗
- **搜尋**：上方搜尋框輸入關鍵字，比對顯示名稱與說明
- **切換排列**：工具列的「並排 / 橫列」
- **編輯**：卡片上的鉛筆圖示（上鎖的遊戲為鎖頭圖示，需先驗證）
- **Steam 商店頁**：卡片上的連結圖示（需有 AppID）
- **Steam 抓圖＆說明 / 更新**：編輯視窗中的按鈕
  - 有 AppID：用 AppID 抓取，說明以 Steam 為準
  - 沒有 AppID：用遊戲名稱比對，說明只在為空時填入
  - 按鈕文字會標示目前使用的說明語言
  - 未填 AppID 時，編輯視窗會提供「在 Steam 搜尋此遊戲」連結
- **★ 最愛**：卡片左側的星號
- **上鎖**：編輯視窗「基本資料」標題列右側的「上鎖」勾選框
- **隱藏**：編輯視窗底部「此遊戲」列的「隱藏」勾選框
- **檢視隱藏遊戲**：到設定（⌘,）打開「暫時顯示隱藏遊戲」
- **拖曳裁切**：在預覽區拖曳即可移動封面的顯示範圍
- **備份**：工具列的「備份」按鈕
- **選單列**：點選單列的遊戲手柄圖示，快速啟動最愛遊戲
- **說明**：Help → GameLauncher 說明（⌘?）

## 專案結構

```
GameLauncher/
├── GameLauncherApp.swift   # App 進入點、AppDelegate、選單列、說明視窗
├── ContentView.swift       # 搜尋、排列、卡片、橫列、編輯視窗、驗證視窗
├── Models.swift            # 資料模型與 GameStore（含備份）
├── Settings.swift          # 設定、多語言字串（uiStrings）、設定畫面
├── SteamService.swift      # Steam API 與模糊比對
└── scripts/
    └── make_dmg.sh         # 打包 DMG 腳本
```

## 已知限制

- Steam 的 `appdetails` 與 `storesearch` 不是官方公開文件的 API，格式變動時可能需要調整。
- 模糊比對使用 Levenshtein 距離，名稱差異很大時可能找不到，請改用 AppID。
- 上鎖與隱藏只是介面門禁，`games.json` 仍是明文，可直接打開檔案查看。
- 只支援本機檔案，不會自動掃描資料夾。
- 無法偵測 CrossOver 中 Windows 遊戲是否真的啟動成功。
- 變更資料夾位置後，需自行搬移 `games.json`、`images/` 與 `backups/`。
- 備份不包含 `images/`。
- 選單列與 Help 選單的標題需重新啟動才會更新語言。
- NEW 標記不會自動在 24 小時後即時消失，需要重新整理才會更新。
- 選單列的圖示目前只使用文字，因為 macOS 選單對自訂圖示支援有限。

## 授權與聲明

本專案僅供個人學習與整理本機遊戲使用。

- 遊戲封面與說明的版權屬於 Valve 與各遊戲發行商，請勿公開散布抓取的內容。
- 本專案與 Valve、Steam、CodeWeavers、CrossOver 均無關聯。
- Windows 遊戲請確保你擁有合法授權。

## 授權條款

MIT License（如需其他授權，請自行修改）。