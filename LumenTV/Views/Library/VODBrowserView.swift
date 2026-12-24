import SwiftUI

struct VODBrowserView: View {
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player

    @State private var selectedKind: VODKind = .movie
    @State private var selectedSeries: VODItem?

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        let items = store.vodItems.filter { $0.kind == selectedKind }

        ZStack {
            AmbientBackdrop(accent: store.settings.accentTheme)

            VStack(spacing: 0) {
                if !store.vodItems.isEmpty {
                    Picker("Type", selection: $selectedKind) {
                        ForEach(VODKind.allCases) { kind in
                            Text(kind == .movie ? "Movies" : "Series").tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }

                if items.isEmpty {
                    ContentUnavailableView(
                        selectedKind == .movie ? "No Movies" : "No Series",
                        systemImage: selectedKind == .movie ? "film.stack" : "tv.and.mediabox",
                        description: Text("Xtream Codes accounts with VOD libraries and the Demo Pack appear here.")
                    )
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(items) { item in
                                Button {
                                    if item.kind == .series && item.seriesTitle == nil && item.streamURL.absoluteString.contains("get_series_info") {
                                        selectedSeries = item
                                    } else {
                                        player.play(vod: item, store: store)
                                    }
                                } label: {
                                    SurfaceCard(cornerRadius: 20) {
                                        VStack(alignment: .leading, spacing: 10) {
                                            let colors = LumenPalette.gradient(for: item.title)
                                            ZStack(alignment: .topTrailing) {
                                                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                                                    .frame(height: 150)
                                                    .overlay(
                                                        Image(systemName: item.kind == .movie ? "film" : "tv.and.mediabox")
                                                            .font(.system(size: 40, weight: .light))
                                                            .foregroundStyle(.white.opacity(0.45))
                                                    )
                                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                                if let rating = item.rating {
                                                    HStack(spacing: 3) {
                                                        Image(systemName: "star.fill")
                                                            .font(.caption2)
                                                            .foregroundStyle(.yellow)
                                                        Text(String(format: "%.1f", rating))
                                                            .font(.caption2.weight(.bold).monospacedDigit())
                                                            .foregroundStyle(.white)
                                                    }
                                                    .padding(.horizontal, 7)
                                                    .padding(.vertical, 3)
                                                    .background(Color.black.opacity(0.55), in: Capsule())
                                                    .padding(8)
                                                }
                                            }

                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(item.title)
                                                    .font(.subheadline.weight(.bold))
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                HStack(spacing: 6) {
                                                    Text(item.groupTitle)
                                                    if let year = item.year { Text("• \(year)") }
                                                    if let mins = item.durationMinutes { Text("• \(mins)m") }
                                                }
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                            }
                                        }
                                        .padding(10)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                        .padding(.bottom, 110)
                    }
                }
            }
        }
        .navigationTitle("Movies & Series")
        .sheet(item: $selectedSeries) { series in
            SeriesDetailSheet(series: series)
        }
    }
}

private struct SeriesDetailSheet: View {
    let series: VODItem
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss

    @State private var seasons: [XtreamSeason] = []
    @State private var isLoading = true
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Loading episodes...")
                } else if let errorText {
                    ContentUnavailableView("Couldn't Load Episodes", systemImage: "exclamationmark.triangle", description: Text(errorText))
                } else if seasons.isEmpty {
                    ContentUnavailableView("No Episodes Found", systemImage: "tv.slash")
                } else {
                    List {
                        ForEach(seasons) { season in
                            Section(season.name) {
                                ForEach(season.episodes) { ep in
                                    Button {
                                        dismiss()
                                        player.play(vod: ep, store: store)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack {
                                                Text(ep.title)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(.primary)
                                                Spacer()
                                                if let mins = ep.durationMinutes {
                                                    Text("\(mins)m")
                                                        .font(.caption2.monospacedDigit())
                                                        .foregroundStyle(.secondary)
                                                }
                                            }
                                            if let plot = ep.plot {
                                                Text(plot)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(2)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(series.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                await loadEpisodes()
            }
        }
    }

    private func loadEpisodes() async {
        defer { isLoading = false }
        guard let playlist = store.playlists.first(where: { $0.id == series.playlistID }),
              let info = playlist.xtreamInfo,
              let password = KeychainStore.load(for: playlist.id.uuidString),
              let seriesIDStr = series.id.split(separator: ":").last,
              let seriesID = Int(seriesIDStr) else {
            errorText = "Missing Xtream login credentials for this series."
            return
        }
        do {
            let client = try XtreamClient(
                serverURLString: info.serverURL,
                username: info.username,
                password: password,
                userAgent: playlist.customUserAgent ?? store.settings.customUserAgent
            )
            seasons = try await client.fetchSeriesSeasons(
                seriesID: seriesID,
                playlistID: playlist.id,
                seriesTitle: series.title,
                groupTitle: series.groupTitle
            )
        } catch {
            errorText = error.localizedDescription
        }
    }
}
