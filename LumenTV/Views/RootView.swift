import SwiftUI

enum LumenTab: Hashable {
    case live
    case channels
    case guide
    case library
    case search
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player

    @State private var selectedTab: LumenTab = .live
    @State private var selectedGroup: String = "All"
    @State private var searchText: String = ""

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                Tab("Live", systemImage: "sparkles.tv", value: .live) {
                    LiveHomeView(
                        selectedTab: $selectedTab,
                        selectedGroup: $selectedGroup
                    )
                }

                Tab("Channels", systemImage: "square.grid.2x2", value: .channels) {
                    ChannelsView(selectedGroup: $selectedGroup)
                }

                Tab("Guide", systemImage: "calendar.day.timeline.leading", value: .guide) {
                    EPGGuideView()
                }

                Tab("Library", systemImage: "books.vertical", value: .library) {
                    LibraryView()
                }

                Tab(value: .search, role: .search) {
                    SearchView(searchText: $searchText)
                }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            .tabViewBottomAccessory {
                if player.hasActiveMedia {
                    MiniPlayerAccessory()
                } else {
                    IdleAccessoryBar {
                        selectedTab = .channels
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Channels, shows, or categories")
            .onSubmit(of: .search) {
                store.addRecentSearch(searchText)
            }

            // Floating Liquid Glass toast banner
            if let toast = store.activeToast {
                ToastOverlay(toast: toast)
                    .padding(.top, 12)
                    .zIndex(100)
                    .allowsHitTesting(false)
            }

            // Sync progress indicator
            if store.isSyncing, let status = store.syncStatusMessage {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text(status)
                        .font(.subheadline.weight(.medium))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .glassEffect(.regular, in: .capsule)
                .padding(.top, 12)
                .zIndex(99)
            }
        }
        .fullScreenCover(isPresented: Bindable(player).isFullScreenPresented) {
            FullPlayerView()
        }
        .alert("Notice", isPresented: Binding(
            get: { store.lastErrorMessage != nil },
            set: { if !$0 { store.lastErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { store.lastErrorMessage = nil }
        } message: {
            Text(store.lastErrorMessage ?? "")
        }
    }
}

private struct IdleAccessoryBar: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "play.tv.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
                Text("Pick a channel to start watching")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
