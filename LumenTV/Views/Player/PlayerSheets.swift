import SwiftUI

struct TracksSheet: View {
    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Audio Track") {
                    if player.audioTracks.isEmpty {
                        Text("Default Audio")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(player.audioTracks) { track in
                            Button {
                                Task { await player.selectAudio(track) }
                            } label: {
                                HStack {
                                    Text(track.displayName).foregroundStyle(.primary)
                                    if let lang = track.languageCode {
                                        Text(lang.uppercased())
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if player.selectedAudioID == track.id {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.tint)
                                    }
                                }
                            }
                        }
                    }
                }

                Section("Subtitles & Captions") {
                    if player.subtitleTracks.isEmpty {
                        Text("None available")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(player.subtitleTracks) { track in
                            Button {
                                Task { await player.selectSubtitle(track) }
                            } label: {
                                HStack {
                                    Text(track.displayName).foregroundStyle(.primary)
                                    Spacer()
                                    if player.selectedSubtitleID == track.id {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.tint)
                                    }
                                }
                            }
                        }
                    }
                }

                if player.isSeekable {
                    Section("Playback Speed") {
                        let rates: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
                        HStack {
                            ForEach(rates, id: \.self) { rate in
                                Button(rate == 1.0 ? "1×" : String(format: "%g×", rate)) {
                                    player.setPlaybackRate(rate)
                                }
                                .buttonStyle(.bordered)
                                .tint(player.playbackRate == rate ? .accentColor : .gray)
                            }
                        }
                    }
                }

                Section("Sleep Timer") {
                    let options: [Int?] = [nil, 15, 30, 45, 60, 90]
                    ForEach(options, id: \.self) { mins in
                        Button {
                            player.setSleepTimer(minutes: mins)
                            dismiss()
                        } label: {
                            HStack {
                                Text(mins.map { "\($0) minutes" } ?? "Off")
                                    .foregroundStyle(.primary)
                                Spacer()
                                if player.sleepTimerRemaining == mins || (mins == nil && player.sleepTimerRemaining == nil) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.tint)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Audio & Options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct QuickChannelDrawer: View {
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.visibleChannels) { ch in
                    Button {
                        player.play(channel: ch, store: store, presentFullScreen: true)
                        dismiss()
                    } label: {
                        ChannelRowView(
                            channel: ch,
                            currentProgram: store.currentProgram(for: ch),
                            nextProgram: nil,
                            isFavorite: store.isFavorite(ch),
                            showNumber: store.settings.showChannelNumbers,
                            showProgress: true,
                            isPlaying: player.currentChannel?.id == ch.id
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .listStyle(.plain)
            .navigationTitle("Switch Channel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct StreamStatsOverlay: View {
    let stats: StreamStats
    let urlString: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "waveform.path.ecg")
                    .foregroundStyle(.tint)
                Text("Stream Telemetry")
                    .font(.caption.weight(.bold))
            }
            statRow("Resolution", stats.resolutionText)
            statRow("Bitrate", stats.bitrateText)
            statRow("Buffer", String(format: "%.1fs", stats.bufferSeconds))
            statRow("Dropped Frames", "\(stats.droppedFrames)")
            statRow("Edge Host", stats.serverAddress)
            if let urlString {
                Text(urlString)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.top, 2)
            }
        }
        .padding(12)
        .frame(width: 225, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
        .foregroundStyle(.white)
    }

    private func statRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.72))
            Spacer()
            Text(value)
                .font(.caption2.weight(.semibold).monospacedDigit())
        }
    }
}
