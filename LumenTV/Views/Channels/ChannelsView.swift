import SwiftUI

struct ChannelsView: View {
    @Binding var selectedGroup: String
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player
    @Environment(\.openURL) private var openURL

    @State private var detailChannel: Channel?
    @State private var showAddPlaylist = false
    @State private var showQuickStream = false
    @Namespace private var chipNamespace

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        let groups = ["All", "Favorites"] + store.allGroups
        let displayed: [Channel] = {
            if selectedGroup == "Favorites" {
                return store.favoriteChannels
            }
            return store.channels(in: selectedGroup == "All" ? nil : selectedGroup)
        }()

        NavigationStack {
            ZStack {
                AmbientBackdrop(accent: store.settings.accentTheme)

                if store.visibleChannels.isEmpty {
                    ContentUnavailableView {
                        Label("No Channels Yet", systemImage: "tv.slash")
                    } description: {
                        Text("Add an M3U playlist, connect an Xtream server, or try the built-in demo pack.")
                    } actions: {
                        Button("Add Playlist", systemImage: "plus") {
                            showAddPlaylist = true
                        }
                        .buttonStyle(.glassProminent)

                        Button("Load Demo Channels", systemImage: "sparkles.tv") {
                            store.loadDemoPack()
                        }
                        .buttonStyle(.glass)
                    }
                } else {
                    VStack(spacing: 0) {
                        // Liquid Glass category chip rail
                        ScrollView(.horizontal, showsIndicators: false) {
                            GlassEffectContainer(spacing: 8) {
                                HStack(spacing: 8) {
                                    ForEach(groups, id: \.self) { group in
                                        let count: Int? = {
                                            if group == "All" { return store.visibleChannels.count }
                                            if group == "Favorites" { return store.favoriteChannels.count }
                                            return store.visibleChannels.filter { $0.groupTitle == group }.count
                                        }()
                                        GlassChip(
                                            title: group,
                                            systemImage: group == "Favorites" ? "star.fill" : nil,
                                            count: count,
                                            isSelected: selectedGroup == group,
                                            accent: store.settings.accentTheme.color
                                        ) {
                                            withAnimation(.snappy(duration: 0.25)) {
                                                selectedGroup = group
                                            }
                                        }
                                        .glassEffectID(group, in: chipNamespace)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                            }
                        }

                        if displayed.isEmpty {
                            ContentUnavailableView(
                                selectedGroup == "Favorites" ? "No Favorites Yet" : "No Channels",
                                systemImage: selectedGroup == "Favorites" ? "star" : "tv",
                                description: Text(selectedGroup == "Favorites" ? "Star channels to pin them here." : "Try picking a different category.")
                            )
                            Spacer()
                        } else if store.settings.channelLayout == .grid {
                            ScrollView {
                                LazyVGrid(columns: gridColumns, spacing: 12) {
                                    ForEach(displayed) { channel in
                                        ChannelCardView(
                                            channel: channel,
                                            currentProgram: store.currentProgram(for: channel),
                                            isFavorite: store.isFavorite(channel),
                                            showNumber: store.settings.showChannelNumbers,
                                            showProgress: store.settings.showEPGProgress,
                                            onTap: {
                                                player.play(channel: channel, store: store)
                                            },
                                            onToggleFavorite: {
                                                store.toggleFavorite(channel)
                                            },
                                            onShowInfo: {
                                                detailChannel = channel
                                            },
                                            onOpenExternal: { ext in
                                                if let url = ext.buildURL(for: channel.streamURL, title: channel.name) {
                                                    openURL(url)
                                                }
                                            }
                                        )
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.top, 4)
                                .padding(.bottom, 120)
                            }
                            .refreshable {
                                await store.refreshAllPlaylists()
                            }
                        } else {
                            List {
                                ForEach(displayed) { channel in
                                    Button {
                                        player.play(channel: channel, store: store)
                                    } label: {
                                        ChannelRowView(
                                            channel: channel,
                                            currentProgram: store.currentProgram(for: channel),
                                            nextProgram: store.nextProgram(for: channel),
                                            isFavorite: store.isFavorite(channel),
                                            showNumber: store.settings.showChannelNumbers,
                                            showProgress: store.settings.showEPGProgress,
                                            isPlaying: player.currentChannel?.id == channel.id
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .listRowBackground(Color.clear)
                                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                        Button {
                                            store.toggleFavorite(channel)
                                        } label: {
                                            Label(store.isFavorite(channel) ? "Unstar" : "Star", systemImage: store.isFavorite(channel) ? "star.slash" : "star.fill")
                                        }
                                        .tint(.yellow)
                                    }
                                    .swipeActions(edge: .trailing) {
                                        Button {
                                            detailChannel = channel
                                        } label: {
                                            Label("Info", systemImage: "info.circle")
                                        }
                                        .tint(.blue)
                                        Button(role: .destructive) {
                                            store.toggleGroupVisibility(channel.groupTitle)
                                            store.showToast("Hidden group \"\(channel.groupTitle)\"", systemImage: "eye.slash")
                                        } label: {
                                            Label("Hide Group", systemImage: "eye.slash")
                                        }
                                    }
                                }
                            }
                            .listStyle(.plain)
                            .scrollContentBackground(.hidden)
                            .contentMargins(.bottom, 100, for: .scrollContent)
                            .refreshable {
                                await store.refreshAllPlaylists()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Channels")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        withAnimation(.snappy) {
                            store.settings.channelLayout = store.settings.channelLayout == .grid ? .list : .grid
                            store.save()
                        }
                    } label: {
                        Image(systemName: store.settings.channelLayout == .grid ? "list.bullet" : "square.grid.2x2")
                    }
                    .accessibilityLabel("Toggle Layout")

                    Menu {
                        Picker("Sort By", selection: Binding(
                            get: { store.settings.sortOrder },
                            set: { store.settings.sortOrder = $0; store.save() }
                        )) {
                            ForEach(ChannelSortOrder.allCases) { order in
                                Text(order.rawValue).tag(order)
                            }
                        }
                        Divider()
                        Button("Play Stream URL...", systemImage: "play.rectangle") {
                            showQuickStream = true
                        }
                        Button("Add Playlist...", systemImage: "plus.circle") {
                            showAddPlaylist = true
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down.circle")
                    }
                    .accessibilityLabel("Sort and Actions")
                }
            }
            .sheet(item: $detailChannel) { ch in
                ChannelDetailSheet(channel: ch)
            }
            .sheet(isPresented: $showAddPlaylist) {
                AddPlaylistSheet()
            }
            .sheet(isPresented: $showQuickStream) {
                QuickStreamSheet()
            }
        }
    }
}
