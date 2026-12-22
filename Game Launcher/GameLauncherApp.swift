import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let file = urls.first(where: { ["app", "exe"].contains($0.pathExtension.lowercased()) }) else { return }
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.post(name: .openAddWithApp, object: file)
    }
}

@main
struct GameLauncherApp: App {
    @StateObject private var store = GameStore()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 700, minHeight: 500)
        }
        .defaultSize(width: 1000, height: 760)
        .commands {
            CommandGroup(replacing: .help) {
                Button(tr("menu.help")) {
                    HelpWindowController.shared.show()
                }
                .keyboardShortcut("?", modifiers: .command)
            }
        }

        MenuBarExtra(tr("app.name"), systemImage: "gamecontroller") {
            MenuBarContent()
                .environmentObject(store)
        }

        Settings {
            SettingsView()
                .environmentObject(store)
        }
    }
}

/// 選單列下拉內容
struct MenuBarContent: View {
    @EnvironmentObject var store: GameStore
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.openWindow) private var openWindow

    private var favorites: [GameItem] {
        Array(store.apps.filter { $0.isFavorite && !$0.isLocked && !$0.isHidden }
            .prefix(settings.menuFavoriteCount))
    }

    var body: some View {
        if favorites.isEmpty {
            Text(tr("menu.empty"))
        } else {
            ForEach(favorites) { game in
                
                
                if game.hasEXE && game.hasApp {
                    Menu(game.name) {
                        #if FULL_VERSION
                        Button(tr("menu.launchEXE")) { store.launchEXE(id: game.id) }
                        #endif
                        Button(tr("menu.launchAPP")) { store.launchApp(id: game.id) }
                    }
                } else if game.hasEXE {
                    #if FULL_VERSION
                    Button(game.name) { store.launchEXE(id: game.id) }
                    #endif
                } else if game.hasApp {
                    Button(game.name) { store.launchApp(id: game.id) }
                }
            }
        }

        Divider()

        SettingsLink {
            Text(tr("menu.settings"))
        }
        .keyboardShortcut(",")

        Button(tr("menu.openMain")) {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        .keyboardShortcut("o")

        Button(tr("menu.quit")) {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
    
    /// 打開設定視窗（macOS 14 以上使用 SettingsLink 的替代做法）
    private func openSettingsWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if #available(macOS 14, *) {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        } else {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }
    
    
}



/// 用 NSWindow 顯示說明，避免 .commands 內無法使用 openWindow 的限制
@MainActor
final class HelpWindowController {
    static let shared = HelpWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let hosting = NSHostingController(rootView: HelpView())
            let w = NSWindow(contentViewController: hosting)
            w.styleMask = [.titled, .closable, .resizable]
            w.setContentSize(NSSize(width: 560, height: 640))
            w.isReleasedWhenClosed = false
            window = w
        }
        window?.title = tr("guide.window")
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct HelpView: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(tr("guide.title"))
                    .font(.title2.bold())
                    .textSelection(.enabled)

                section("guide.s.add", ["guide.add.1", "guide.add.2", "guide.add.3", "guide.add.4"])
                section("guide.s.search", ["guide.search.1", "guide.search.2"])
                section("guide.s.layout", ["guide.layout.1"])
                section("guide.s.card", ["guide.card.1"])
                section("guide.s.edit", ["guide.edit.1", "guide.edit.2", "guide.edit.3"])
                section("guide.s.launch", ["guide.launch.1", "guide.launch.2",
                                           "guide.launch.3", "guide.launch.4",
                                           "guide.launch.5"])
                section("guide.s.steam", ["guide.steam.1", "guide.steam.2",
                                          "guide.steam.3", "guide.steam.4",
                                          "guide.steam.5"])
                section("guide.s.image", ["guide.image.1", "guide.image.2", "guide.image.3"])
                section("guide.s.lock", ["guide.lock.1", "guide.lock.2",
                                         "guide.lock.3", "guide.lock.4"])
                section("guide.s.settings", ["guide.settings.1", "guide.settings.2",
                                             "guide.settings.3", "guide.settings.4",
                                             "guide.settings.5", "guide.settings.6"])

                Text(tr("guide.footer"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            .padding(24)
        }
        .frame(minWidth: 480, minHeight: 500)
    }

    private func section(_ titleKey: String, _ itemKeys: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr(titleKey)).font(.headline)
            ForEach(itemKeys, id: \.self) { key in
                HStack(alignment: .top, spacing: 6) {
                    Text("•")
                    Text(tr(key))
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                .font(.body)
            }
        }
    }
}
