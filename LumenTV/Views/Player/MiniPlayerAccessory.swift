import SwiftUI

struct MiniPlayerAccessory: View {
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player

    var body: some View {
        let currentProg = player.currentChannel.flatMap { store.currentProgram(for: $0) }

        HStack(spacing: 10) {
            if let ch = player.currentChannel {
                ChannelLogoView(channel: ch, size: 32, cornerRadius: 8)
            } else {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.accentColor.gradient)
                    .frame(width: 32, height: 32)
                    .overlay(
                        Image(systemName: "film")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                    )
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    if player.currentChannel != nil {
                        Circle()
                            .fill(.red)
                            .frame(width: 5, height: 5)
                    }
                    Text(player.activeTitle)
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1)
                }
                Text(currentProg?.title ?? player.activeSubtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .layoutPriority(1)

            Spacer(minLength: 2)

            HStack(spacing: 2) {
                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")

                Button {
                    player.toggleMute()
                } label: {
                    Image(systemName: player.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.footnote.weight(.semibold))
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(player.isMuted ? "Unmute" : "Mute")

                Button {
                    player.stop()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close mini player")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        .onTapGesture {
            player.isFullScreenPresented = true
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("MiniPlayerAccessory")
    }
}
