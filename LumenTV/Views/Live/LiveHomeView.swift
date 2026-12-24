import SwiftUI

struct LiveHomeView: View {
    @Binding var selectedTab: LumenTab
    @Binding var selectedGroup: String

    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player
    @Environment(\.openURL) private var openURL

    @State private var showAddPlaylist = false
    @State private var showQuickStream = false
    @State private var showSettings = false
    @State private var detailChannel: Channel?

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackdrop(accent: store.settings.accentTheme)

                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        if store.visibleChannels.isEmpty {
                            emptyOnboardingCard
                        } else {
                            // Hero Banner
                            if let hero = store.favoriteChannels.first ?? store.visibleChannels.first {
                                heroBanner(for: hero)
                            }

                            // Stats Strip
                            statsStrip

                            // Favorites Rail
                            if !store.favoriteChannels.isEmpty {
                                VStack(alignment: .leading, spacing: 12) {
                                    SectionHeaderView(
                                        title: "Favorites",
                                        subtitle: "Pinned live channels",
                                        systemImage: "star.fill",
                                        actionTitle: "See All"
                                    ) {
                                        selectedGroup = "Favorites"
                                        selectedTab = .channels
                                    }
                                    .padding(.horizontal, 16)

                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 12) {
                                            ForEach(store.favoriteChannels.prefix(10)) { ch in
                                                miniChannelTile(ch)
                                            }
                                        }
                                        .padding(.horizontal, 16)
                                    }
                                }
                            }

                            // Recently Watched Rail
                            if !store.recentlyWatchedChannels.isEmpty {
                                VStack(alignment: .leading, spacing: 12) {
                                    SectionHeaderView(
                                        title: "Continue Watching",
                                        subtitle: "Pick up where you left off",
                                        systemImage: "clock.arrow.circlepath"
                                    )
                                    .padding(.horizontal, 16)

                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 12) {
                                            ForEach(store.recentlyWatchedChannels.prefix(10)) { ch in
                                                miniChannelTile(ch)
                                            }
                                        }
                                        .padding(.horizontal, 16)
                                    }
                                }
                            }

                            // Categories Grid
                            VStack(alignment: .leading, spacing: 12) {
                                SectionHeaderView(
                                    title: "Browse Categories",
                                    subtitle: "\(store.allGroups.count) groups available",
                                    systemImage: "square.grid.2x2"
                                )
                                .padding(.horizontal, 16)

                                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                                    ForEach(store.allGroups.prefix(8), id: \.self) { group in
                                        let count = store.visibleChannels.filter { $0.groupTitle == group }.count
                                        categoryTile(title: group, count: count)
                                    }
                                }
                                .padding(.horizontal, 16)
                            }

                            // On Air Right Now
                            VStack(alignment: .leading, spacing: 12) {
                                SectionHeaderView(
                                    title: "On Air Now",
                                    subtitle: "Live highlights",
                                    systemImage: "dot.radiowaves.left.and.right",
                                    actionTitle: "TV Guide"
                                ) {
                                    selectedTab = .guide
                                }
                                .padding(.horizontal, 16)

                                VStack(spacing: 10) {
                                    ForEach(store.visibleChannels.prefix(5)) { ch in
                                        Button {
                                            player.play(channel: ch, store: store)
                                        } label: {
                                            SurfaceCard(cornerRadius: 18) {
                                                ChannelRowView(
                                                    channel: ch,
                                                    currentProgram: store.currentProgram(for: ch),
                                                    nextProgram: store.nextProgram(for: ch),
                                                    isFavorite: store.isFavorite(ch),
                                                    showNumber: store.settings.showChannelNumbers,
                                                    showProgress: store.settings.showEPGProgress,
                                                    isPlaying: player.currentChannel?.id == ch.id
                                                )
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 6)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 130)
                }
                .refreshable {
                    await store.refreshAllPlaylists()
                }
            }
            .navigationTitle("LumenTV")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showQuickStream = true
                    } label: {
                        Image(systemName: "play.rectangle.on.rectangle")
                    }
                    .accessibilityLabel("Play Direct URL")

                    Button {
                        showAddPlaylist = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add Playlist")

                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .sheet(isPresented: $showAddPlaylist) {
                AddPlaylistSheet()
            }
            .sheet(isPresented: $showQuickStream) {
                QuickStreamSheet()
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(item: $detailChannel) { ch in
                ChannelDetailSheet(channel: ch)
            }
        }
    }

    private func heroBanner(for channel: Channel) -> some View {
        let colors = LumenPalette.gradient(for: channel.name)
        let current = store.currentProgram(for: channel)

        return ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [colors[0], colors[1].opacity(0.85), Color.black.opacity(0.75)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .overlay(
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 220, height: 220)
                        .blur(radius: 50)
                        .offset(x: 110, y: -60)

                    Image(systemName: "sparkles.tv")
                        .font(.system(size: 130, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.14))
                        .offset(x: 105, y: -15)
                }
            )
            .backgroundExtensionEffect()

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    LiveBadge()
                    Text(channel.groupTitle.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.18), in: Capsule())
                    Spacer()
                    if let num = channel.channelNumber {
                        Text("CH \(num)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(channel.name)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    if let current {
                        Text(current.title)
                            .font(.headline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.92))
                            .lineLimit(1)
                        if let desc = current.descriptionText {
                            Text(desc)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.78))
                                .lineLimit(2)
                        }
                    } else {
                        Text("Adaptive live broadcast ready to stream in HD")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.82))
                    }
                }

                if let current {
                    HStack(spacing: 10) {
                        ProgressBarView(progress: current.progress(), height: 4)
                            .tint(.white)
                        Text("\(current.minutesRemaining())m left")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.88))
                    }
                }

                GlassEffectContainer(spacing: 10) {
                    HStack(spacing: 10) {
                        Button {
                            player.play(channel: channel, store: store)
                        } label: {
                            Label("Watch Now", systemImage: "play.fill")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                        }
                        .buttonStyle(.glassProminent)

                        Button {
                            store.toggleFavorite(channel)
                        } label: {
                            Image(systemName: store.isFavorite(channel) ? "star.fill" : "star")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(store.isFavorite(channel) ? .yellow : .white)
                                .padding(6)
                        }
                        .buttonStyle(.glass)
                        .accessibilityLabel("Favorite featured channel")

                        Button {
                            detailChannel = channel
                        } label: {
                            Image(systemName: "info.circle")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(6)
                        }
                        .buttonStyle(.glass)
                        .accessibilityLabel("Channel details")
                    }
                }
            }
            .padding(20)
        }
        .frame(minHeight: 240)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
        )
        .shadow(color: colors[0].opacity(0.35), radius: 22, y: 10)
        .padding(.horizontal, 16)
    }

    private var statsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    let srcCount = store.playlists.filter(\.isEnabled).count
                    statPill(value: "\(store.visibleChannels.count)", label: store.visibleChannels.count == 1 ? "Channel" : "Channels", symbol: "tv")
                    statPill(value: "\(store.allGroups.count)", label: store.allGroups.count == 1 ? "Group" : "Groups", symbol: "folder")
                    statPill(value: "\(srcCount)", label: srcCount == 1 ? "Source" : "Sources", symbol: "server.rack")
                    statPill(value: "\(store.epgByChannel.count)", label: "EPG Feeds", symbol: "calendar")
                    if !store.vodItems.isEmpty {
                        statPill(value: "\(store.vodItems.count)", label: "VOD", symbol: "film")
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private func statPill(value: String, label: String, symbol: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tint)
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .glassEffect(.regular, in: .capsule)
    }

    private func miniChannelTile(_ channel: Channel) -> some View {
        let current = store.currentProgram(for: channel)
        return Button {
            player.play(channel: channel, store: store)
        } label: {
            SurfaceCard(cornerRadius: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        ChannelLogoView(channel: channel, size: 44, cornerRadius: 12)
                        Spacer()
                        LiveBadge(compact: true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(channel.name)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text(current?.title ?? channel.groupTitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if let current {
                        ProgressBarView(progress: current.progress(), height: 3)
                    }
                }
                .padding(12)
                .frame(width: 170)
            }
        }
        .buttonStyle(.plain)
    }

    private func categoryTile(title: String, count: Int) -> some View {
        let colors = LumenPalette.gradient(for: title)
        return Button {
            selectedGroup = title
            selectedTab = .channels
        } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 36, height: 36)
                    .overlay(
                        Image(systemName: iconForGroup(title))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("\(count) channels")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }

    private func iconForGroup(_ group: String) -> String {
        let lower = group.lowercased()
        if lower.contains("movie") || lower.contains("cinema") { return "film" }
        if lower.contains("sport") { return "sportscourt" }
        if lower.contains("news") { return "newspaper" }
        if lower.contains("music") { return "music.note" }
        if lower.contains("doc") || lower.contains("nature") { return "globe.americas" }
        if lower.contains("kid") || lower.contains("anim") { return "teddybear" }
        if lower.contains("entertain") || lower.contains("sci") { return "sparkles.tv" }
        return "tv"
    }

    private var emptyOnboardingCard: some View {
        SurfaceCard(cornerRadius: 28) {
            VStack(spacing: 18) {
                Image(systemName: "sparkles.tv")
                    .font(.system(size: 56, weight: .light))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [store.settings.accentTheme.color, store.settings.accentTheme.secondaryColor],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .padding(.top, 8)

                VStack(spacing: 6) {
                    Text("Welcome to LumenTV")
                        .font(.title2.weight(.bold))
                    Text("A native iOS 26 Liquid Glass IPTV streamer with M3U8 playlists, Xtream Codes, XMLTV EPG, PiP, and external player handoff.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 10) {
                    Button {
                        showAddPlaylist = true
                    } label: {
                        Label("Sign In with Xtream Codes", systemImage: "server.rack")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent)

                    Button {
                        store.loadDemoPack()
                    } label: {
                        Label("Try Demo Channels", systemImage: "sparkles.tv")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glass)

                    Button {
                        showQuickStream = true
                    } label: {
                        Label("Play Direct Stream URL", systemImage: "play.rectangle")
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding(.top, 4)
                }
            }
            .padding(24)
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
    }
}
