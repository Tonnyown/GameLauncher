import SwiftUI

@main
struct GameLauncherApp: App {
    @StateObject private var store = GameStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 700, minHeight: 500)
        }
        .defaultSize(width: 1000, height: 760)

        Settings {
            SettingsView()
        }
    }
}
