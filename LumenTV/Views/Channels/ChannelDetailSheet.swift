import SwiftUI

struct ChannelDetailSheet: View {
    let channel: Channel
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        let upcoming = store.programs(for: channel).filter { $0.stop >= Date() }.prefix(8)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Header
                    SurfaceCard(cornerRadius: 24) {
                        HStack(spacing: 16) {
                            ChannelLogoView(channel: channel, size: 76, cornerRadius: 18)
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    LiveBadge()
                                    if let num = channel.channelNumber {
                                        Text("CH \(num)")
                                            .font(.caption.weight(.bold).monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Text(channel.name)
                                    .font(.title2.weight(.bold))
                                    .lineLimit(2)
                                Text(channel.groupTitle)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(16)
                    }

                    // Primary Actions
                    HStack(spacing: 12) {
                        Button {
                            dismiss()
                            player.play(channel: channel, store: store)
                        } label: {
                            Label("Watch Live", systemImage: "play.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.glassProminent)

                        Button {
                            store.toggleFavorite(channel)
                        } label: {
                            Label(
                                store.isFavorite(channel) ? "Saved" : "Favorite",
                                systemImage: store.isFavorite(channel) ? "star.fill" : "star"
                            )
                            .font(.headline)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 8)
                        }
                        .buttonStyle(.glass)
                    }

                    // External Players
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView(title: "External Players", systemImage: "arrow.up.forward.app")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(ExternalPlayer.allCases.filter { $0 != .builtIn }) { ext in
                                    Button {
                                        if let url = ext.buildURL(for: channel.streamURL, title: channel.name) {
                                            openURL(url)
                                        }
                                    } label: {
                                        Label(ext.shortName, systemImage: ext.symbolName)
                                            .font(.subheadline.weight(.semibold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 4)
                                    }
                                    .buttonStyle(.glass)
                                }
                            }
                        }
                    }

                    // Technical Info
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView(title: "Stream Metadata", systemImage: "waveform.path.ecg")
                        SurfaceCard(cornerRadius: 18) {
                            VStack(spacing: 10) {
                                detailRow("Format", value: channel.isLikelyHLS ? "HLS (.m3u8)" : (channel.isRawTransportStream ? "Transport Stream (use VLC/Infuse recommended)" : "HTTP Stream"))
                                Divider()
                                detailRow("Host", value: channel.streamURL.host ?? "—")
                                if let tvg = channel.tvgID {
                                    Divider()
                                    detailRow("EPG ID", value: tvg)
                                }
                                if let days = channel.catchupDays, days > 0 {
                                    Divider()
                                    detailRow("Catchup", value: "\(days) days available")
                                }
                                if let ua = channel.userAgent {
                                    Divider()
                                    detailRow("User-Agent", value: ua)
                                }
                                Divider()
                                HStack {
                                    Text("Stream URL")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Button("Copy URL", systemImage: "doc.on.doc") {
                                        UIPasteboard.general.string = channel.streamURL.absoluteString
                                        store.showToast("Copied stream URL", systemImage: "doc.on.doc.fill")
                                    }
                                    .font(.caption.weight(.semibold))
                                }
                            }
                            .padding(14)
                        }
                    }

                    // Upcoming Schedule
                    if !upcoming.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeaderView(title: "Coming Up", systemImage: "calendar.badge.clock")
                            SurfaceCard(cornerRadius: 18) {
                                VStack(spacing: 0) {
                                    ForEach(Array(upcoming.enumerated()), id: \.element.id) { idx, prog in
                                        HStack(alignment: .top, spacing: 12) {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(prog.timeRangeText)
                                                    .font(.caption.weight(.semibold).monospacedDigit())
                                                    .foregroundStyle(prog.isLive() ? store.settings.accentTheme.color : .secondary)
                                                Text(prog.title)
                                                    .font(.subheadline.weight(.semibold))
                                                if let desc = prog.descriptionText {
                                                    Text(desc)
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                        .lineLimit(2)
                                                }
                                            }
                                            Spacer()
                                            if prog.isLive() {
                                                LiveBadge(compact: true)
                                            } else {
                                                Button {
                                                    store.toggleReminder(program: prog, channel: channel)
                                                } label: {
                                                    Image(systemName: store.hasReminder(for: prog) ? "bell.fill" : "bell")
                                                        .foregroundStyle(store.hasReminder(for: prog) ? .yellow : .secondary)
                                                }
                                                .buttonStyle(.plain)
                                            }
                                        }
                                        .padding(14)
                                        if idx < upcoming.count - 1 {
                                            Divider().padding(.horizontal, 14)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .background(AmbientBackdrop(accent: store.settings.accentTheme))
            .navigationTitle("Channel Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func detailRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.weight(.medium))
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
    }
}
