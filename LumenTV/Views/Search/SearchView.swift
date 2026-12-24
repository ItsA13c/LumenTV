import SwiftUI

struct SearchView: View {
    @Binding var searchText: String
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player

    var body: some View {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let matchedChannels = store.searchChannels(query: trimmed)
        let matchedPrograms = store.searchPrograms(query: trimmed)

        NavigationStack {
            ZStack {
                AmbientBackdrop(accent: store.settings.accentTheme)

                List {
                    if trimmed.isEmpty {
                        if !store.recentSearches.isEmpty {
                            Section {
                                ForEach(store.recentSearches, id: \.self) { term in
                                    Button {
                                        searchText = term
                                    } label: {
                                        Label(term, systemImage: "clock")
                                            .foregroundStyle(.primary)
                                    }
                                    .listRowBackground(Color.primary.opacity(0.05))
                                }
                            } header: {
                                HStack {
                                    Text("Recent Searches")
                                    Spacer()
                                    Button("Clear") { store.clearRecentSearches() }
                                        .font(.caption)
                                }
                            }
                        }

                        if !store.allGroups.isEmpty {
                            Section("Explore Categories") {
                                ForEach(store.allGroups, id: \.self) { group in
                                    Button {
                                        searchText = group
                                    } label: {
                                        HStack {
                                            Text(group).foregroundStyle(.primary)
                                            Spacer()
                                            Text("\(store.visibleChannels.filter { $0.groupTitle == group }.count)")
                                                .font(.caption.monospacedDigit())
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .listRowBackground(Color.primary.opacity(0.05))
                                }
                            }
                        }
                    } else if matchedChannels.isEmpty && matchedPrograms.isEmpty {
                        ContentUnavailableView.search(text: trimmed)
                            .listRowBackground(Color.clear)
                    } else {
                        if !matchedChannels.isEmpty {
                            Section("Channels (\(matchedChannels.count))") {
                                ForEach(matchedChannels) { ch in
                                    Button {
                                        store.addRecentSearch(trimmed)
                                        player.play(channel: ch, store: store)
                                    } label: {
                                        ChannelRowView(
                                            channel: ch,
                                            currentProgram: store.currentProgram(for: ch),
                                            nextProgram: store.nextProgram(for: ch),
                                            isFavorite: store.isFavorite(ch),
                                            showNumber: store.settings.showChannelNumbers,
                                            showProgress: store.settings.showEPGProgress,
                                            isPlaying: player.currentChannel?.id == ch.id
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .listRowBackground(Color.primary.opacity(0.05))
                                }
                            }
                        }

                        if !matchedPrograms.isEmpty {
                            Section("TV Guide Matches (\(matchedPrograms.count))") {
                                ForEach(matchedPrograms, id: \.1.id) { channel, prog in
                                    Button {
                                        store.addRecentSearch(trimmed)
                                        player.play(channel: channel, store: store)
                                    } label: {
                                        HStack(spacing: 12) {
                                            ChannelLogoView(channel: channel, size: 40, cornerRadius: 10)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(prog.title)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(.primary)
                                                Text("\(channel.name) • \(prog.timeRangeText)")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            if prog.isLive() {
                                                LiveBadge(compact: true)
                                            }
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .listRowBackground(Color.primary.opacity(0.05))
                                }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .contentMargins(.bottom, 110, for: .scrollContent)
            }
            .navigationTitle("Search")
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Channels, shows, or categories")
            .onSubmit(of: .search) {
                store.addRecentSearch(searchText)
            }
        }
    }
}
