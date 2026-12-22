# GameLauncher

A native macOS launcher for organizing and opening local Mac apps, and (in the Full build) Windows games run through CrossOver. Built with SwiftUI. Data is stored locally as JSON, Steam covers and descriptions can be fetched automatically, and the app is fully keyboard-navigable.

## Editions

The project has two builds, selected with an Xcode compilation condition:

| Edition | Condition | Contents |
|---|---|---|
| **General** | none (default for Debug / Release) | Mac App launching, Steam integration, backup and restore, locking, hiding, menu bar, keyboard navigation |
| **Full** | `FULL_VERSION` | Everything in General, plus the CrossOver / EXE data model and settings |

> EXE launching is temporarily disabled. The code (`launchEXE`) is kept, but the main window and menu bar do not show EXE buttons. Dropping a `.exe` file can still add an entry, but it cannot be launched from the app yet.

To switch editions, set **Run** and **Archive** in **Product → Scheme → Edit Scheme** to **Release** (General) or **Full** (Full).

## Features

### Browsing and layout

- **Grid / List**: switch between a card grid and a single-column list in the toolbar. Your choice is saved.
- **Grid layout**: fixed at 4 columns. Card width is calculated from the window width so the grid fills the content area edge to edge and is centered.
- **Search**: a search bar stays fixed above the list. It filters by display name or description, across both Favorites and All Games.
- **★ Favorites**: pinned to the top. Marking a game as a favorite moves it to the front.
- **All Games order**: NEW items first, then the order from `games.json`. Launching a game does not reorder the list.
- **NEW badge**: items added within the last 24 hours show a NEW badge.

### Focus and keyboard navigation

- **Click or keyboard focus**: click a card or row to focus it, or move focus with the arrow keys.
- **Expanded focus card (grid)**: the focused card takes a full row, with the width of a whole row of cards. The other cards are re-flowed around it.
- **Enlarged row (list)**: the focused row's cover height doubles. Other rows keep their size.
- **Auto-scroll**: moving focus scrolls the item to the top of the visible area.

| Key | Action |
|---|---|
| ← → ↑ ↓ | Move focus (grid follows the layout; list follows the order) |
| Return | Launch the focused item's APP |
| Home / End | First / last item |
| Page Up / Page Down | Move about one screen |
| ↓ (in the search box) | Move focus into the list |

### Card layout

- **Normal card**: cover on top, then name, description (4 lines), statistics, and buttons.
- **Focused card**: full-width background cover, a gradient fading into the card color from the middle down, and the text block lower on the card. Description is limited to 2 lines.
- **List row**: cover on the left (width based on the aspect ratio, at most one third of the row width), with name, description, statistics, and buttons on the right.
- **Covers**: list rows show the full image (scaled to fit). Cards crop to fill. Crop position is stored as coordinates (`cropX`, `cropY`) and the original image is never modified.
- **Equal heights**: cards in the same row have the same height. Long names are truncated with an ellipsis.

### Launching

- **APP**: opens a Mac application (`.app`).
- **Path check**: the app checks whether a path exists before launching. If the file is missing, the button turns orange and clicking it opens the editor with the missing path shown.
- Only one button is shown when only one path is set.
- **Menu bar**: click the game controller icon in the menu bar to launch favorites quickly. The number shown is set in Settings. Locked and hidden games are not listed.

### Adding and dropping

- **+ Add**: toolbar button. New items are placed at the top.
- **Drop a .app**: drag onto the main window or the Dock icon to open the Add window with the path and name filled in.
- **Drop a .exe**: not accepted while EXE support is disabled.
- **Duplicate check**: if the path already exists, you are asked whether to open the existing entry, add anyway, or cancel.

### Editing and images

- **Crop by dragging**: drag the preview to adjust the visible area. "Reset Position" returns to center.
- **Upload**: choose a file or drag an image onto the preview (JPG, PNG, WEBP, GIF).
- **Delete**: removes the entry and any image no other game uses.
- **Image cache**: each image is decoded once and reused. Overwritten files are reloaded automatically.

### Steam integration

- **Fetch by AppID**: enter an AppID and click **Steam Update** to fetch the cover and description.
- **Fetch by name**: without an AppID, click **Steam Fetch** to match the name against Steam's search.
- **Name update**: after a successful fetch, the game name is replaced with the Steam English name.
- **Store link**: the link icon on a card opens the Steam store page.
- **Languages**: the store language and description language are set in Settings (English, 繁體中文, 简体中文, 日本語, 한국어, Deutsch, Français, Español, and more).

### Mac App Store lookup

- In the editor, when an `.app` path is set, **Find Mac App** searches the Mac App Store by name and fills in the icon and description.

### Locking and hiding

- **Lock**: hides the APP button. Opening the editor requires macOS authentication (Touch ID or your login password).
- **Hide**: removes the entry from the main view and search.
- **Show hidden temporarily**: in Settings, turn on "Show hidden games temporarily". This resets when the app restarts.

### Backup, restore, and clear

From the **Data** menu in the toolbar:

- **Backup**: exports `GameLauncher-backup-<time>.zip`, containing `games.json` and `images/`.
- **Restore**: choose a zip. The file is validated first (safe paths, location of `games.json`, JSON format, required fields, image paths). You are asked to confirm only after validation passes.
- **Clear**: deletes all games and images. A safety backup is saved to `backups/` first.

Only the 20 most recent zip files in `backups/` are kept.

### Languages

- **Interface language**: Settings offers "Follow System", "繁體中文", or "English".
- **Live switching**: the main window, Settings, editor, and help window update immediately.
- **Menu bar and Help menu titles**: these update after a restart.
- **Standard macOS menus** (App, Edit, View, Window) follow the system language. This is a macOS limitation.

### Settings (⌘,)

- Interface language
- Data folder
- Card text size (name, description)
- Steam store and description languages, match threshold, timeout
- Number of favorites shown in the menu bar
- Hidden game count and the temporary-show switch
- **CrossOver section** (Full edition only): enable switch, wine path, default bottle
- Reset to defaults (does not change the interface language)

The menu bar dropdown also has **Settings…** (⌘,), which opens the Settings window via `SettingsLink`.

### Help

- **Help → GameLauncher Help** (⌘?): the help text can be selected and copied.

## Requirements

- macOS 14 or later (latest recommended)
- Xcode 15 or later
- [CrossOver](https://www.codeweavers.com/crossover) (Full edition only, and only if you run Windows games)

## Install and run

1. Open `GameLauncher.xcodeproj` in Xcode.
2. Select the **GameLauncher** target and set your Team under **Signing & Capabilities**.
3. Choose the edition under **Product → Scheme → Edit Scheme**.
4. Press **⌘R** to run, or use **Product → Archive** for a release build.

> App Sandbox is currently disabled, because reading local folders and launching CrossOver are not allowed in a sandbox.

### Drag .exe to the Dock icon (Full edition, optional)

In Xcode, go to **TARGETS → GameLauncher → Info → Document Types** and add:

- **Name**: Windows Executable
- **Extensions**: `exe`
- **Role**: Viewer

Dragging to the main window does not need this setting.

## Download

Download the latest `GameLauncher-x.y.z.dmg` from [Releases](../../releases), open it, and drag `GameLauncher` into Applications.

The first time you open the app, macOS may block it because it has not been notarized. In Finder, right-click the app → **Open** → **Open** again. Or run:

```bash
xattr -dr com.apple.quarantine /Applications/GameLauncher.app
```

## Data location

Default folder:

```
~/Library/Application Support/GameLauncher/
├── games.json      # game list
├── images/         # cover images
└── backups/        # backup zips and safety backups
```

If `games.json` does not exist on first run, the app starts with an empty list and shows no error.

You can change the folder in Settings (⌘,). After changing it, move the files yourself and press **Reload** in the toolbar.

### games.json format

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

| Field | Description |
|---|---|
| `name` | Display name |
| `search` | Game name (Steam English name), updated after fetching |
| `description` | Description text |
| `link` | Full path to the `.app`, optional |
| `exe` | Full path to the EXE, optional (currently unused) |
| `bottle` | CrossOver bottle name (currently unused) |
| `launchArgs` | Extra launch arguments (currently unused) |
| `appid` | Steam AppID (numbers only), used for covers and descriptions |
| `image` | Cover path, relative to the data folder |
| `cropX` / `cropY` | Cover position, 0 to 1. Omit for centered |
| `launch_count` | Number of launches |
| `last_launched` | Time of last launch |
| `created_at` | Time the entry was added, used for the NEW badge |
| `favorite` | Favorite flag |
| `locked` | Locked flag |
| `hidden` | Hidden flag |

## How to use

- **Add**: the + button in the toolbar, or drag a `.app` onto the main window or the Dock icon
- **Search**: type in the search bar. Press ↓ to move into the list
- **Switch layout**: Grid / List in the toolbar
- **Select**: click a card or row, or use the arrow keys
- **Launch APP**: press Return, or click the APP button
- **Edit**: the pencil icon on a card (locked games show a lock icon and require authentication)
- **Steam fetch / update**: buttons in the editor
  - With an AppID: fetches by AppID, and the description comes from Steam
  - Without an AppID: matches by name, and the description is only filled if empty
- **★ Favorite**: the star on the left of a card
- **Lock**: the checkbox next to the Lock label in the editor header
- **Hide**: the checkbox in the "This game" row at the bottom of the editor
- **Crop**: drag the preview in the editor
- **Data menu**: backup, restore, and clear
- **Menu bar**: click the controller icon to launch favorites; choose Settings… to open preferences
- **Help**: Help → GameLauncher Help (⌘?)

## Project structure

```
GameLauncher/
├── GameLauncherApp.swift   # app entry point, AppDelegate, menu bar, help window
├── ContentView.swift       # search, layout, focus and keyboard navigation, cards, rows, editor, authentication
├── Models.swift            # data model and GameStore (launching, path checks, NEW)
├── ImageCache.swift        # image cache
├── Backup.swift            # backup, restore (with validation), and clear
├── Settings.swift          # settings, translated strings (uiStrings), settings view
├── SteamService.swift      # Steam API and fuzzy matching
├── AppStoreService.swift   # Mac App Store lookup
└── scripts/
    └── make_dmg.sh         # DMG packaging script
```

## Sandbox and App Store

The current version does **not** use App Sandbox, because launching other apps and CrossOver is not permitted in a sandbox. Publishing on the Mac App Store would require a separate sandboxed build that removes EXE support, uses user-granted bookmarks for external paths, and moves data into the sandbox container. The App Store also requires the Apple Developer Program (USD 99 per year) and review.

## Known limitations

- Steam's `appdetails` and `storesearch` endpoints are not officially documented APIs. Their format may change and need updates.
- Fuzzy matching uses Levenshtein distance. Very different names may not match. Use the AppID in that case.
- Locking and hiding only control the interface. `games.json` is plain text and can be read directly.
- Only local files are supported. Folders are not scanned automatically.
- Path checks happen when the view redraws. After a drive is unmounted, press Reload to see the warning.
- EXE launching is disabled, and the app cannot control the CrossOver window's stacking order.
- After moving the data folder, move `games.json`, `images/`, and `backups/` yourself.
- Menu bar and Help menu titles update after a restart.
- The description on a focused card shows at most 2 lines and is truncated.
- The menu bar icon uses text only, because macOS menus have limited support for custom icons.

## Support the developer

If you find GameLauncher useful, you can support its development via PayPal:

**[paypal.me/fAkram977](https://paypal.me/fAkram977)**

Donations are voluntary and do not unlock features or create obligations.

## License and disclaimer

This project is intended for personal learning and for organizing games on your own computer.

- Game cover art and descriptions belong to Valve and the respective publishers. Do not publish fetched content.
- This project is not affiliated with Valve, Steam, CodeWeavers, or CrossOver.
- For Windows games, make sure you own a valid license.

## License

MIT License (change this if you prefer a different license).