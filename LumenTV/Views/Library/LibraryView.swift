import SwiftUI

struct LibraryView: View {
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player

    @State private var showAddPlaylist = false
    @State private var addPlaylistMode: AddPlaylistSheet.Mode = .xtream
    @State private var editingXtream: Playlist?
    @State private var showQuickStream = false
    @State private var showSettings = false
    @State private var showVOD = false

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackdrop(accent: store.settings.accentTheme)

                List {
                    // Quick Actions
                    Section {
                        VStack(spacing: 10) {
                            Button {
                                addPlaylistMode = .xtream
                                showAddPlaylist = true
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "server.rack")
                                        .font(.headline.weight(.semibold))
                                    Text("Xtream Login")
                                        .font(.headline)
                                        .lineLimit(1)
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(.glassProminent)

                            HStack(spacing: 10) {
                                Button {
                                    addPlaylistMode = .m3uURL
                                    showAddPlaylist = true
                                } label: {
                                    Label("Add M3U", systemImage: "plus.circle")
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                }
                                .buttonStyle(.glass)

                                Button {
                                    showQuickStream = true
                                } label: {
                                    Label("Play URL", systemImage: "link")
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                }
                                .buttonStyle(.glass)
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 8, trailing: 16))
                    }

                    // Collections
                    Section("Collections") {
                        NavigationLink {
                            VODBrowserView()
                        } label: {
                            collectionRow("Movies & VOD", count: store.vodItems.count, symbol: "film.stack", color: .purple)
                        }
                        .listRowBackground(Color.primary.opacity(0.055))

                        NavigationLink {
                            RemindersListView()
                        } label: {
                            collectionRow("Reminders", count: store.reminders.count, symbol: "bell.badge", color: .orange)
                        }
                        .listRowBackground(Color.primary.opacity(0.055))

                        NavigationLink {
                            HistoryListView()
                        } label: {
                            collectionRow("Watch History", count: store.history.count, symbol: "clock.arrow.circlepath", color: .cyan)
                        }
                        .listRowBackground(Color.primary.opacity(0.055))

                        NavigationLink {
                            HiddenGroupsView()
                        } label: {
                            collectionRow("Hidden Categories", count: store.hiddenGroups.count, symbol: "eye.slash", color: .gray)
                        }
                        .listRowBackground(Color.primary.opacity(0.055))
                    }

                    // Playlists & Sources
                    Section {
                        if store.playlists.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("No playlists configured")
                                    .font(.subheadline.weight(.semibold))
                                Text("Add an M3U URL, import a local file, connect Xtream Codes, or load the demo pack.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Button("Load Demo Pack", systemImage: "sparkles.tv") {
                                    store.loadDemoPack()
                                }
                                .buttonStyle(.glass)
                                .padding(.top, 4)
                            }
                            .padding(.vertical, 6)
                            .listRowBackground(Color.primary.opacity(0.055))
                        } else {
                            ForEach(store.playlists) { playlist in
                                playlistRow(playlist)
                                    .listRowBackground(Color.primary.opacity(0.055))
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) {
                                            store.deletePlaylist(playlist)
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                        Button {
                                            Task { await store.refreshPlaylist(playlist) }
                                        } label: {
                                            Label("Refresh", systemImage: "arrow.clockwise")
                                        }
                                        .tint(.blue)
                                        if playlist.sourceType == .xtream {
                                            Button {
                                                editingXtream = playlist
                                            } label: {
                                                Label("Edit Login", systemImage: "person.badge.key")
                                            }
                                            .tint(.indigo)
                                        }
                                    }
                                    .contextMenu {
                                        Button("Refresh", systemImage: "arrow.clockwise") {
                                            Task { await store.refreshPlaylist(playlist) }
                                        }
                                        if playlist.sourceType == .xtream {
                                            Button("Edit Xtream Login", systemImage: "person.badge.key") {
                                                editingXtream = playlist
                                            }
                                        }
                                        Divider()
                                        Button("Delete", systemImage: "trash", role: .destructive) {
                                            store.deletePlaylist(playlist)
                                        }
                                    }
                            }
                        }
                    } header: {
                        HStack {
                            Text("Sources")
                            Spacer()
                            if !store.playlists.isEmpty {
                                Button("Refresh All") {
                                    Task { await store.refreshAllPlaylists() }
                                }
                                .font(.caption.weight(.semibold))
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .contentMargins(.bottom, 110, for: .scrollContent)
            }
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .sheet(isPresented: $showAddPlaylist) {
                AddPlaylistSheet(initialMode: addPlaylistMode)
            }
            .sheet(item: $editingXtream) { playlist in
                AddPlaylistSheet(initialMode: .xtream, editingPlaylist: playlist)
            }
            .sheet(isPresented: $showQuickStream) {
                QuickStreamSheet()
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
    }

    private func collectionRow(_ title: String, count: Int, symbol: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(title)
                .font(.body.weight(.medium))
            Spacer()
            Text("\(count)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func playlistRow(_ playlist: Playlist) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: playlist.sourceType.symbolName)
                    .foregroundStyle(.tint)
                Text(playlist.name)
                    .font(.headline)
                Spacer()
                Toggle("", isOn: Binding(
                    get: { playlist.isEnabled },
                    set: { _ in store.togglePlaylistEnabled(playlist) }
                ))
                .labelsHidden()
            }

            HStack(spacing: 10) {
                Text(playlist.sourceType.rawValue)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.08), in: Capsule())

                Text("\(playlist.channelCount) ch")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                if playlist.vodCount > 0 {
                    Text("\(playlist.vodCount) VOD")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer()
                if let updated = playlist.lastUpdated {
                    Text(updated, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            if let info = playlist.xtreamInfo {
                HStack(spacing: 12) {
                    Label(info.isActive ? "Active" : (info.status ?? "Unknown"), systemImage: "checkmark.seal.fill")
                        .font(.caption2)
                        .foregroundStyle(info.isActive ? .green : .orange)
                    Text("Exp: \(info.formattedExpiry)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("Conn: \(info.activeConnections)/\(info.maxConnections)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if let err = playlist.lastError {
                Text(err)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct RemindersListView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            if store.reminders.isEmpty {
                ContentUnavailableView("No Reminders", systemImage: "bell.slash", description: Text("Tap the bell icon on any upcoming show in the TV Guide."))
            } else {
                ForEach(store.reminders) { r in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(r.programTitle).font(.headline)
                        Text("\(r.channelName) • \(r.startDate.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            store.reminders.removeAll { $0.id == r.id }
                            NotificationManager.cancelReminder(programID: r.programID)
                            store.save()
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle("Reminders")
    }
}

private struct HistoryListView: View {
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player

    var body: some View {
        List {
            if store.history.isEmpty {
                ContentUnavailableView("No History", systemImage: "clock", description: Text("Channels you watch appear here."))
            } else {
                ForEach(store.history) { entry in
                    Button {
                        if let ch = store.channels.first(where: { $0.id == entry.channelID }) {
                            player.play(channel: ch, store: store)
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.channelName).font(.headline).foregroundStyle(.primary)
                                Text(entry.groupTitle).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(entry.watchedAt, style: .relative)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Watch History")
        .toolbar {
            if !store.history.isEmpty {
                Button("Clear") { store.clearHistory() }
            }
        }
    }
}

private struct HiddenGroupsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            if store.allRawGroups.isEmpty {
                ContentUnavailableView("No Groups", systemImage: "folder", description: Text("Add a playlist to manage category visibility."))
            } else {
                ForEach(store.allRawGroups, id: \.self) { group in
                    Toggle(group, isOn: Binding(
                        get: { !store.hiddenGroups.contains(group) },
                        set: { _ in store.toggleGroupVisibility(group) }
                    ))
                }
            }
        }
        .navigationTitle("Categories")
    }
}
