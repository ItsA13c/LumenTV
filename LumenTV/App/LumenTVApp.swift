import SwiftUI

@main
struct LumenTVApp: App {
    @State private var store = AppStore()
    @State private var player = PlayerController()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(player)
                .tint(store.settings.accentTheme.color)
                .preferredColorScheme(store.settings.appearance.colorScheme)
                .task {
                    if store.isDemoMode, let first = store.visibleChannels.first {
                        player.seedMiniPlayerPreview(channel: first)
                    } else if store.settings.autoRefreshOnLaunch && !store.playlists.isEmpty {
                        await store.refreshAllPlaylists()
                    }
                }
        }
    }
}
