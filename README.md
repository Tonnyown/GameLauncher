# GameLauncher

A native macOS launcher for organizing local Mac apps and, in the Full edition, Windows games run through CrossOver. Built with SwiftUI. Data is stored as local JSON, Steam covers and descriptions can be fetched automatically, and the whole library can be driven from the keyboard.

## Editions

| Edition | Build condition | Contents |
|---|---|---|
| **General** | none (default) | Mac App launching, Steam integration, backup and restore, lock, hide, menu bar, keyboard navigation |
| **Full** | `FULL_VERSION` | Everything in General, plus the CrossOver / EXE data model and settings |

> EXE launching is temporarily disabled. The `launchEXE` code is kept, but no EXE buttons are shown. A dropped `.exe` can still create an entry, but it cannot be launched yet.

To switch editions, set **Run** and **Archive** under **Product → Scheme → Edit Scheme…** to **Release** (General) or **Full** (Full).

## Features

### Layout

- **Grid or list**: toggle in the toolbar. The choice is saved.
- **Grid**: fixed at 4 columns. Card width is calculated from the window width, so the grid fills the content area edge to edge and stays centered.
- **Search**: a fixed bar above the list. It filters by name or description across Favorites and All Games.
- **Favorites**: pinned to the top.
- **All Games**: NEW items first, then the order from `games.json`. Launching a game does not reorder the list.
- **NEW badge**: shown for 24 hours after an item is added.

### Focus and keyboard

- **Click or arrow keys** move focus. Focus is highlighted with an accent border and a slight scale.
- **Focused card (grid)**: takes its own row at the width of a full row. Other cards reflow around it, and the card sits at the top of the visible area.
- **Focused row (list)**: the cover height doubles. Other rows keep their size.
- **Auto-scroll**: moving focus scrolls the item to the top of the visible area.

| Key | Action |
|---|---|
| ← → ↑ ↓ | Move focus (grid follows the layout; list follows the order) |
| Return | Launch the focused item's APP |
| Home / End | First / last item |
| Page Up / Page Down | Move about one screen |
| ↓ (in the search box) | Move focus into the list |

### Card design

- **Normal card**: cover on top, then name, description (4 lines), statistics, and buttons.
- **Focused card**: a full-width cover fills the card and fades into the card color through a gradient. The text block sits in the lower half, and the description is limited to 2 lines.
- **List row**: cover on the left, with width based on the image aspect ratio (at most one third of the row). Name, description, statistics, and buttons are on the right.
- **Cover cropping**: cards crop to fill. Rows show the full image. Dragging to crop only stores coordinates (`cropX`, `cropY`); the original file is never changed.
- **Equal heights**: cards in the same row share a height. Long names are truncated with an ellipsis.

### Launching

- **APP**: opens a Mac application (`.app`).
- **Path check**: before launching, the app checks that the file exists. If it is missing, the button turns orange and opens the editor with the missing path shown.
- Only one button appears when only one path is set.
- **Menu bar**: click the controller icon to launch favorites. The count is set in Settings. Locked and hidden games are excluded.

### Adding and dropping

- **+ Add**: toolbar button. New items go to the top.
- **Drop a `.app`** onto the main window or the Dock icon to open the Add window with the path and name filled in.
- **Drop a `.exe`**: not accepted while EXE support is disabled.
- **Duplicate check**: if the path already exists, you choose to open the existing entry, add anyway, or cancel.

### Editing and images

- **Crop**: drag the preview. "Reset Position" returns to center.
- **Upload**: a button, or drag an image onto the preview (JPG, PNG, WEBP, GIF).
- **Delete**: removes the entry and any image no other game uses.
- **Image cache**: thumbnails are decoded at display size and cached. A switch in Settings turns the cache off.

### Steam integration

- **Fetch by AppID**: enter an AppID and click **Steam Update**.
- **Fetch by name**: without an AppID, **Steam Fetch** matches the name against Steam.
- **Name update**: after a fetch, the name is replaced with the Steam English name.
- **Store link**: the link icon on a card opens the Steam store page.
- **Languages**: store and description languages are set in Settings.

### Mac App Store lookup

- In the editor, **Find Mac App** searches the Mac App Store by name and fills in the icon and description when an `.app` path is set.

### Lock and hide

- **Lock**: hides the APP button. Opening the editor requires macOS authentication (Touch ID or your login password).
- **Hide**: removes the entry from the main view and search.
- **Show hidden temporarily**: a Settings switch. It resets on restart.

### Backup, restore, and clear

From the **Data** menu in the toolbar:

- **Backup**: exports `GameLauncher-backup-<time>.zip` with `games.json` and `images/`.
- **Restore**: choose a zip. It is validated first (safe paths, `games.json` location, JSON format, required fields, image paths). You confirm only after validation passes.
- **Clear**: deletes all games and images. A safety backup is saved to `backups/` first.

Only the 20 most recent zips in `backups/` are kept.

### Languages

- **Interface**: Follow System, 繁體中文, or English.
- **Live switching**: the main window, Settings, editor, and help update immediately.
- **Menu bar and Help menu titles** update after a restart.
- **Standard macOS menus** follow the system language, which is a macOS limitation.

### Settings (⌘,)

- Interface language and data folder
- Card text size (name and description)
- Image cache on or off, and clear cache
- Steam store and description languages, match threshold, timeout
- Menu bar favorite count
- Hidden game count and the temporary-show switch
- **CrossOver section** (Full edition only): enable switch, wine path, default bottle
- Reset to defaults (keeps the interface language)

### Help

- **Help → GameLauncher Help** (⌘?) opens a selectable reference of all features.

## Performance

Measured on a library of about 25 MB (`games.json` plus images):

| Stage | Memory |
|---|---|
| Original (full-resolution decoding, no cache limits) | about 715 MB |
| After thumbnail decoding, cache limits, and lazy layout | about 113 MB |

Most of the remaining memory is the SwiftUI and AppKit baseline. Covers are decoded only at the size they are displayed, and the cache is capped at about 80 MB.

## Requirements

- macOS 14 or later (latest recommended)
- Xcode 15 or later
- [CrossOver](https://www.codeweavers.com/crossover) (Full edition only, and only if you run Windows games)

## Install and run

1. Open `GameLauncher.xcodeproj` in Xcode.
2. Select the **GameLauncher** target and set your Team under **Signing & Capabilities**.
3. Choose the edition under **Product → Scheme → Edit Scheme…**.
4. Press **⌘R** to run, or use **Product → Archive** for a release build.

> App Sandbox is currently off, because reading local folders and launching CrossOver are not allowed in a sandbox.

### Optional: drop `.exe` onto the Dock icon (Full edition)

In **TARGETS → GameLauncher → Info → Document Types**, add:

- **Name**: Windows Executable
- **Extensions**: `exe`
- **Role**: Viewer

Dropping onto the main window does not require this.

## Download

Download the latest `GameLauncher-x.y.z.dmg` from [Releases](../../releases), open it, and drag `GameLauncher` into Applications.

The first time you open the app, macOS may block it because it has not been notarized. In Finder, right-click the app → **Open** → **Open** again, or run:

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

If `games.json` does not exist on the first run, the app starts with an empty list and shows no error.

You can change the folder in Settings. After changing it, move the files yourself and press **Reload** in the toolbar.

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
| `search` | Game name (Steam English name), updated after a fetch |
| `description` | Description text |
| `link` | Path to the `.app`, optional |
| `exe` | Path to the EXE, optional (currently unused) |
| `bottle` | CrossOver bottle name (currently unused) |
| `launchArgs` | Extra launch arguments (currently unused) |
| `appid` | Steam AppID (digits only) |
| `image` | Cover path, relative to the data folder |
| `cropX` / `cropY` | Cover position, 0 to 1. Omit for centered |
| `launch_count` | Launch count |
| `last_launched` | Time of last launch |
| `created_at` | Time the entry was added (NEW badge) |
| `favorite` | Favorite flag |
| `locked` | Locked flag |
| `hidden` | Hidden flag |

## Project structure

```
GameLauncher/
├── GameLauncherApp.swift   # app entry, AppDelegate, menu bar, help window
├── ContentView.swift       # search, layout, focus and keyboard, cards, rows, editor, authentication
├── Models.swift            # data model and GameStore (launching, path checks, NEW)
├── ImageCache.swift        # thumbnail decoding and cache
├── Backup.swift            # backup, restore (validated), and clear
├── Settings.swift          # settings, translated strings (uiStrings), settings view
├── SteamService.swift      # Steam API and fuzzy matching
├── AppStoreService.swift   # Mac App Store lookup
└── scripts/
    └── make_dmg.sh         # DMG packaging script
```

## Known limitations

- Steam's `appdetails` and `storesearch` endpoints are not documented public APIs. Their format may change.
- Fuzzy matching may not find very different names. Use the AppID instead.
- Locking and hiding are interface controls only. `games.json` is plain text.
- Only local files are supported. Folders are not scanned.
- Path checks run when the view redraws. After unmounting a drive, press Reload.
- EXE launching is disabled.
- After moving the data folder, move `games.json`, `images/`, and `backups/` yourself.
- Menu bar and Help menu titles update after a restart.
- A focused card shows at most 2 lines of description.
- The menu bar icon uses text only.

## Sandbox and App Store

This version does not use App Sandbox. Publishing to the Mac App Store would require a separate sandboxed build without EXE support, using user-granted bookmarks for external paths and storing data in the sandbox container. The App Store also requires the Apple Developer Program (USD 99 per year) and review.

## Support the developer

If GameLauncher is useful to you, you can support its development via PayPal:

**[paypal.me/fAkram977](https://paypal.me/fAkram977)**

Donations are voluntary and do not unlock features or create obligations.

## Disclaimer

This project is for personal use, for organizing games and apps on your own computer.

- Cover art and descriptions belong to Valve and the respective publishers. Do not redistribute fetched content.
- This project is not affiliated with Valve, Steam, CodeWeavers, or CrossOver.
- For Windows games, make sure you own a valid license.

## License

MIT License. Change this if you prefer a different license.