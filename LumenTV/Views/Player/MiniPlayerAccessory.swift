import SwiftUI

struct MiniPlayerAccessory: View {
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player

    var body: some View {
        let currentProg = player.currentChannel.flatMap { store.currentProgram(for: $0) }

        HStack(spacing: 12) {
            if let ch = player.currentChannel {
                ChannelLogoView(channel: ch, size: 36, cornerRadius: 9)
            } else {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.accentColor.gradient)
                    .frame(width: 36, height: 36)
                    .overlay(
                        Image(systemName: "film")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                    )
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    if player.currentChannel != nil {
                        Circle()
                            .fill(.red)
                            .frame(width: 6, height: 6)
                    }
                    Text(player.activeTitle)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
                Text(currentProg?.title ?? player.activeSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.body.weight(.semibold))
                        .frame(width: 32, height: 32)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")

                Button {
                    player.toggleMute()
                } label: {
                    Image(systemName: player.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 30, height: 30)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(player.isMuted ? "Unmute" : "Mute")

                Button {
                    player.stop()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close mini player")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture {
            player.isFullScreenPresented = true
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("MiniPlayerAccessory")
    }
}
