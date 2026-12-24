import SwiftUI

struct ChannelCardView: View {
    let channel: Channel
    let currentProgram: EPGProgram?
    let isFavorite: Bool
    var showNumber: Bool = true
    var showProgress: Bool = true
    var onTap: () -> Void
    var onToggleFavorite: () -> Void
    var onShowInfo: () -> Void
    var onOpenExternal: (ExternalPlayer) -> Void

    var body: some View {
        Button(action: onTap) {
            SurfaceCard(cornerRadius: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    ZStack(alignment: .topTrailing) {
                        HStack(spacing: 10) {
                            ChannelLogoView(channel: channel, size: 46, cornerRadius: 12)
                            VStack(alignment: .leading, spacing: 2) {
                                if showNumber, let num = channel.channelNumber {
                                    Text("CH \(num)")
                                        .font(.caption2.weight(.bold).monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Text(channel.groupTitle)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.tint)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }

                        if isFavorite {
                            Image(systemName: "star.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.yellow)
                                .shadow(color: .yellow.opacity(0.4), radius: 4)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(channel.name)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if let program = currentProgram {
                            Text(program.title)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            if showProgress {
                                ProgressBarView(progress: program.progress())
                                    .padding(.top, 2)
                            }
                        } else {
                            Text("Live Broadcast")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }

                    HStack(spacing: 5) {
                        LiveBadge(compact: true)
                        if let days = channel.catchupDays, days > 0 {
                            Text("\(days)d DVR")
                                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .fixedSize()
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Color.primary.opacity(0.08), in: Capsule())
                        }
                        Spacer(minLength: 0)
                        if let program = currentProgram {
                            Text("\(program.minutesRemaining())m")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                }
                .padding(12)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(isFavorite ? "Remove Favorite" : "Add to Favorites", systemImage: isFavorite ? "star.slash" : "star.fill") {
                onToggleFavorite()
            }
            Button("Channel Details", systemImage: "info.circle") {
                onShowInfo()
            }
            Divider()
            Menu("Open in External Player", systemImage: "arrow.up.forward.app") {
                ForEach(ExternalPlayer.allCases.filter { $0 != .builtIn }) { ext in
                    Button(ext.shortName, systemImage: ext.symbolName) {
                        onOpenExternal(ext)
                    }
                }
            }
        }
    }
}
