import SwiftUI

struct ChannelRowView: View {
    let channel: Channel
    let currentProgram: EPGProgram?
    let nextProgram: EPGProgram?
    let isFavorite: Bool
    var showNumber: Bool = true
    var showProgress: Bool = true
    var isPlaying: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            ChannelLogoView(channel: channel, size: 50, cornerRadius: 12)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    if showNumber, let num = channel.channelNumber {
                        Text("\(num)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text(channel.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if isPlaying {
                        Image(systemName: "waveform")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.tint)
                            .symbolEffect(.variableColor.iterative)
                    }
                    Spacer(minLength: 0)
                    if isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                    }
                }

                if let current = currentProgram {
                    HStack {
                        Text(current.title)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Text("\(current.minutesRemaining())m")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }
                    if showProgress {
                        ProgressBarView(progress: current.progress(), height: 3)
                    }
                    if let next = nextProgram {
                        Text("Next: \(next.title)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                } else {
                    HStack(spacing: 6) {
                        Text(channel.groupTitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if channel.supportsCatchup {
                            Text("• Catchup \(channel.catchupDays ?? 0)d")
                                .font(.caption2)
                                .foregroundStyle(.tint)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}
