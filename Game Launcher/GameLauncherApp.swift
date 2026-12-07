import SwiftUI
import AppKit

@main
struct GameLauncherApp: App {
    @StateObject private var store = GameStore()

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 700, minHeight: 500)
        }
        .defaultSize(width: 1000, height: 760)

        MenuBarExtra("遊戲啟動器", systemImage: "gamecontroller") {
            MenuBarContent()
                .environmentObject(store)
        }

        Settings {
            SettingsView()
        }
    }
}

/// 選單列下拉內容：顯示前 N 筆最愛（數量由設定控制）
struct MenuBarContent: View {
    @EnvironmentObject var store: GameStore
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.openWindow) private var openWindow

    private var favorites: [GameItem] {
        Array(store.apps.filter { $0.isFavorite && !$0.isLocked }.prefix(settings.menuFavoriteCount))
    }

    var body: some View {
        if favorites.isEmpty {
            Text("尚無最愛遊戲")
        } else {
            ForEach(favorites) { game in
                if game.hasEXE && game.hasApp {
                    Menu(game.name) {
                        Button("啟動 EXE") { store.launchEXE(id: game.id) }
                        Button("啟動 APP") { store.launchApp(id: game.id) }
                    }
                } else if game.hasEXE {
                    Button(game.name) { store.launchEXE(id: game.id) }
                } else if game.hasApp {
                    Button(game.name) { store.launchApp(id: game.id) }
                }
            }
        }

        Divider()

        Button("開啟主視窗") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        .keyboardShortcut("o")

        Button("結束") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
