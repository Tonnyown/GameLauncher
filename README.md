# GameLauncher

一個 macOS 原生遊戲啟動器，用來整理與啟動本機的 PC 遊戲（透過 CrossOver）與 Mac App。
使用 SwiftUI 製作，資料以 JSON 保存在本機，可以自動抓取 Steam 封面與說明。

## 功能

- **兩種排列方式**
  - **並排**：卡片網格，每張卡片等高
  - **橫列**：每款遊戲一行，適合快速瀏覽與閱讀說明
  - 切換按鈕在工具列，設定會保存
- **搜尋**：上方搜尋框可依顯示名稱或說明過濾，同時套用到「我的最愛」與「全部遊戲」
- **兩種啟動方式**
  - **EXE**：使用 CrossOver 的 wine 直接執行 Windows 遊戲，可指定 Bottle
  - **APP**：啟動 Mac 應用程式（.app）
  - 只設定其中一種時，只顯示對應的按鈕
- **★ 我的最愛**：置頂顯示，設為最愛時自動移到清單最前面
- **上鎖**：上鎖的遊戲隱藏 EXE / APP 按鈕，要進入編輯前需通過 macOS 系統驗證（Touch ID 或登入密碼）
- **隱藏**：勾選「隱藏此遊戲」後，主畫面與搜尋不顯示；可在設定中暫時顯示，重新啟動後恢復隱藏
- **選單列**：點選單列的遊戲手柄圖示，快速啟動最愛遊戲，數量由設定控制；上鎖與隱藏的遊戲不會出現
- **拖放新增**：把 .app 拖到主視窗或 Dock 圖示上，會開啟新增視窗並預填路徑與名稱
- **Steam 整合**
  - 依 AppID 抓取封面與說明，或用搜尋詞模糊比對 Steam
  - 抓取後自動把搜尋詞更新為 Steam 英文名稱
  - 商店語言與說明語言可在設定中選擇（English、繁體中文、簡體中文、日本語、한국어）
- **圖片**
  - 可拖曳圖片到預覽區，或按按鈕選擇
  - 封面與預覽使用相同的 340 × 170 比例
  - 拖曳裁切位置只記錄座標（`cropX`、`cropY`），不修改原圖
  - 刪除遊戲時會清除未被其他遊戲使用的圖片
- **說明**：Help → GameLauncher 說明，內容文字可選取並複製
- **設定（⌘,）**
  - CrossOver wine 路徑、預設 Bottle
  - 資料夾位置
  - Steam 語言與地區、比對門檻、逾時秒數
  - 選單列顯示最愛的數量
  - 卡片文字大小（名稱、說明）
  - 隱藏數量與暫時顯示開關
  - 一鍵恢復預設值

## 系統需求

- macOS 14 以上（建議使用最新版）
- Xcode 15 以上
- [CrossOver](https://www.codeweavers.com/crossover)（只有需要執行 Windows 遊戲時才需要）

## 安裝與執行

1. 用 Xcode 開啟 `GameLauncher.xcodeproj`
2. 選擇 **GameLauncher** Target，在 **Signing & Capabilities** 中設定你的 Team
3. 按 **⌘R** 執行，或用 **Product → Archive** 產生正式版

> 本專案已關閉 App Sandbox，以便讀取本機資料夾與啟動 CrossOver。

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
└── images/         # 封面圖片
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
| `favorite` | 是否為最愛 |
| `locked` | 是否上鎖，`true` 時隱藏 EXE / APP 按鈕，編輯需驗證 |
| `hidden` | 是否隱藏，`true` 時主畫面與搜尋不顯示 |

## 使用方式

- **新增**：工具列的 ＋ 按鈕，新項目會放在最前面；也可以把 .app 拖到主視窗或 Dock 圖示上
- **搜尋**：上方搜尋框輸入關鍵字，比對顯示名稱與說明
- **切換排列**：工具列的「並排 / 橫列」
- **編輯**：卡片上的鉛筆圖示（上鎖的遊戲為鎖頭圖示，需先驗證）
- **Steam 商店頁**：卡片上的連結圖示（需有 AppID）
- **抓圖＆說明 / 更新**：編輯視窗中的按鈕
  - 有 AppID：用 AppID 抓取，說明以 Steam 為準
  - 沒有 AppID：用搜尋詞比對，說明只在為空時填入
  - 按鈕文字會標示目前使用的說明語言
  - 未填 AppID 時，編輯視窗會提供 Steam 搜尋連結，方便查找商店頁網址中的 AppID
- **★ 最愛**：卡片左側的星號
- **上鎖**：編輯視窗的「基本資料」標題列右側打開「上鎖」並儲存
- **隱藏**：編輯視窗中勾選「隱藏此遊戲」並儲存
- **檢視隱藏遊戲**：到設定（⌘,）打開「暫時顯示隱藏遊戲」，要編輯時也需先打開此開關
- **拖曳裁切**：在預覽區拖曳即可移動封面的顯示範圍，「重設位置」可回到置中
- **選單列**：點選單列的遊戲手柄圖示，快速啟動最愛遊戲
- **說明**：Help → GameLauncher 說明（⌘?）

## 專案結構

```
GameLauncher/
├── GameLauncherApp.swift   # App 進入點、AppDelegate、選單列、說明視窗
├── ContentView.swift       # 搜尋、排列、卡片、橫列、編輯視窗、驗證視窗
├── Models.swift            # 資料模型與 GameStore
├── Settings.swift          # 設定（UserDefaults）與設定畫面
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
- 變更資料夾位置後，需自行搬移 `games.json` 與 `images/`。
- 選單列的圖示目前只使用文字，因為 macOS 選單對自訂圖示支援有限。

## 授權與聲明

本專案僅供個人學習與整理本機遊戲使用。

- 遊戲封面與說明的版權屬於 Valve 與各遊戲發行商，請勿公開散布抓取的內容。
- 本專案與 Valve、Steam、CodeWeavers、CrossOver 均無關聯。
- Windows 遊戲請確保你擁有合法授權。

## 授權條款

MIT License（如需其他授權，請自行修改）。