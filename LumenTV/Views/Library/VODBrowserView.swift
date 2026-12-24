import SwiftUI

struct VODBrowserView: View {
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ZStack {
            AmbientBackdrop(accent: store.settings.accentTheme)

            if store.vodItems.isEmpty {
                ContentUnavailableView(
                    "No Movies or Series",
                    systemImage: "film.stack",
                    description: Text("Xtream Codes playlists with VOD libraries and the Demo Pack appear here.")
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(store.vodItems) { item in
                            Button {
                                player.play(vod: item, store: store)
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
        .navigationTitle("Movies & VOD")
    }
}
