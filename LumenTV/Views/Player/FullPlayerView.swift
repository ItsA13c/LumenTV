import SwiftUI
import AVKit

struct FullPlayerView: View {
    @Environment(AppStore.self) private var store
    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var showControls = true
    @State private var showTracks = false
    @State private var showDrawer = false
    @State private var showStats = false
    @State private var pipController: AVPictureInPictureController?
    @State private var dragFeedbackIcon: String?
    @State private var dragFeedbackValue: Double = 0.5
    @State private var seekRipple: String?
    @State private var hideTask: Task<Void, Never>?

    var body: some View {
        let currentProg = player.currentChannel.flatMap { store.currentProgram(for: $0) }
        let nextProg = player.currentChannel.flatMap { store.nextProgram(for: $0) }
        let isDemo = ProcessInfo.processInfo.arguments.contains("--demo-mode")

        ZStack {
            // Video canvas (or rich simulated preview in --demo-mode UI test screenshots)
            if isDemo {
                demoPlayerCanvas
            } else {
                VideoLayerView(
                    player: player.player,
                    videoGravity: player.videoGravity,
                    isPiPActive: Bindable(player).isPiPActive,
                    autoPiP: store.settings.enablePiPAutomatically
                ) { pip in
                    pipController = pip
                }
                .ignoresSafeArea()
            }

            // Gestures Layer
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        showControls.toggle()
                    }
                    if showControls { scheduleAutoHide() }
                }
                .onTapGesture(count: 2) { location in
                    if player.isSeekable {
                        let delta = location.x < 180 ? -10.0 : 10.0
                        player.seek(by: delta)
                        flashSeek(delta < 0 ? "-10s" : "+10s")
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 35)
                        .onEnded { value in
                            guard abs(value.translation.height) > abs(value.translation.width) else { return }
                            if value.translation.height < -60 {
                                player.zapNext(in: store.visibleChannels, store: store)
                            } else if value.translation.height > 60 {
                                player.zapPrevious(in: store.visibleChannels, store: store)
                            }
                        }
                )

            // Buffering / Error States
            if player.isBuffering && player.errorMessage == nil {
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.3)
                    Text(player.retryAttempt > 0 ? "Reconnecting (\(player.retryAttempt)/\(player.maxRetries))..." : "Buffering...")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(22)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
            }

            if let error = player.errorMessage {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title)
                        .foregroundStyle(.yellow)
                    Text("Playback Error")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                    HStack(spacing: 10) {
                        Button("Retry") {
                            player.retry(store: store)
                        }
                        .buttonStyle(.glassProminent)

                        if let ch = player.currentChannel {
                            Button("Open in VLC") {
                                if let url = ExternalPlayer.vlc.buildURL(for: ch.streamURL, title: ch.name) {
                                    openURL(url)
                                }
                            }
                            .buttonStyle(.glass)
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: 320)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
            }

            // Seek ripple feedback
            if let seekRipple {
                Text(seekRipple)
                    .font(.title2.weight(.bold).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .glassEffect(.regular, in: .capsule)
                    .transition(.scale.combined(with: .opacity))
            }

            // Stream Stats HUD
            if showStats {
                VStack {
                    HStack {
                        Spacer()
                        StreamStatsOverlay(
                            stats: player.stats,
                            urlString: player.currentChannel?.streamURL.absoluteString ?? player.currentVOD?.streamURL.absoluteString
                        )
                        .padding(.top, 118)
                        .padding(.trailing, 18)
                    }
                    Spacer()
                }
            }

            // Main Liquid Glass Controls Overlay
            if showControls {
                VStack {
                    topBar
                    Spacer()
                    centerTransport
                    Spacer()
                    bottomBar(currentProg: currentProg, nextProg: nextProg)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(
                    LinearGradient(
                        colors: [.black.opacity(0.62), .clear, .clear, .black.opacity(0.72)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                )
                .transition(.opacity)
            }
        }
        .statusBarHidden(!showControls)
        .onAppear {
            if !isDemo { scheduleAutoHide() }
        }
        .sheet(isPresented: $showTracks) {
            TracksSheet()
        }
        .sheet(isPresented: $showDrawer) {
            QuickChannelDrawer()
        }
    }

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    player.isFullScreenPresented = false
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.glass)
                .accessibilityLabel("Minimize Player")

                Spacer()

                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 6) {
                        if let ch = player.currentChannel {
                            Button {
                                store.toggleFavorite(ch)
                            } label: {
                                Image(systemName: store.isFavorite(ch) ? "star.fill" : "star")
                                    .foregroundStyle(store.isFavorite(ch) ? .yellow : .white)
                                    .frame(width: 34, height: 34)
                            }
                            .buttonStyle(.glass)
                            .accessibilityLabel("Favorite channel")
                        }

                        Button {
                            withAnimation(.snappy) { showStats.toggle() }
                        } label: {
                            Image(systemName: "info.circle")
                                .foregroundStyle(showStats ? store.settings.accentTheme.color : .white)
                                .frame(width: 34, height: 34)
                        }
                        .buttonStyle(.glass)
                        .accessibilityLabel("Stream Telemetry")

                        AirPlayButton()
                            .frame(width: 36, height: 36)
                            .glassEffect(.regular.interactive(), in: .circle)

                        if let pip = pipController, pip.isPictureInPicturePossible {
                            Button {
                                pip.startPictureInPicture()
                            } label: {
                                Image(systemName: "pip.enter")
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                            }
                            .buttonStyle(.glass)
                            .accessibilityLabel("Picture in Picture")
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                if player.currentChannel != nil {
                    LiveBadge(compact: true)
                }
                Text(player.activeTitle)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                Text(player.activeSubtitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
            }
            .padding(.horizontal, 4)
        }
    }

    private var centerTransport: some View {
        GlassEffectContainer(spacing: 18) {
            HStack(spacing: 26) {
                if player.currentChannel != nil {
                    Button {
                        player.zapPrevious(in: store.visibleChannels, store: store)
                    } label: {
                        Image(systemName: "backward.end.fill")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel("Previous Channel")
                } else {
                    Button {
                        player.seek(by: -15)
                    } label: {
                        Image(systemName: "gobackward.15")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                    }
                    .buttonStyle(.glass)
                }

                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 72, height: 72)
                }
                .buttonStyle(.glassProminent)
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")

                if player.currentChannel != nil {
                    Button {
                        player.zapNext(in: store.visibleChannels, store: store)
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel("Next Channel")
                } else {
                    Button {
                        player.seek(by: 15)
                    } label: {
                        Image(systemName: "goforward.15")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                    }
                    .buttonStyle(.glass)
                }
            }
        }
    }

    private func bottomBar(currentProg: EPGProgram?, nextProg: EPGProgram?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if player.isSeekable && player.duration > 0 {
                VStack(spacing: 4) {
                    Slider(
                        value: Binding(
                            get: { player.currentTime },
                            set: { player.seek(to: $0) }
                        ),
                        in: 0...max(1, player.duration)
                    )
                    .tint(store.settings.accentTheme.color)
                    HStack {
                        Text(formatTime(player.currentTime))
                        Spacer()
                        Text(formatTime(player.duration))
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.8))
                }
            } else if let current = currentProg {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("NOW: \(current.title)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        Text("\(current.minutesRemaining())m left")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    ProgressBarView(progress: current.progress(), height: 4)
                    if let next = nextProg {
                        Text("UP NEXT: \(next.title) • \(next.timeRangeText)")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                    }
                }
                .padding(14)
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
            }

            // Bottom Action Bar
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    if player.currentChannel != nil {
                        Button {
                            showDrawer = true
                        } label: {
                            Label("Guide", systemImage: "list.bullet")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .fixedSize()
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.glass)
                    }

                    Spacer(minLength: 0)

                    Button {
                        player.toggleMute()
                    } label: {
                        Image(systemName: player.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 32)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel(player.isMuted ? "Unmute" : "Mute")

                    Button {
                        player.cycleAspectMode()
                    } label: {
                        Label(player.aspectMode.rawValue, systemImage: "aspectratio")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glass)

                    Button {
                        showTracks = true
                    } label: {
                        Label("CC", systemImage: "captions.bubble")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glass)

                    if let url = player.currentChannel?.streamURL ?? player.currentVOD?.streamURL {
                        Menu {
                            ForEach(ExternalPlayer.allCases.filter { $0 != .builtIn }) { ext in
                                Button(ext.shortName, systemImage: ext.symbolName) {
                                    if let deepLink = ext.buildURL(for: url, title: player.activeTitle) {
                                        openURL(deepLink)
                                    }
                                }
                            }
                        } label: {
                            Image(systemName: "arrow.up.forward.app")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 36)
                        }
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .accessibilityLabel("Open in External Player")
                    }
                }
            }
        }
    }

    private var demoPlayerCanvas: some View {
        let colors = LumenPalette.gradient(for: player.activeTitle)
        return ZStack {
            LinearGradient(
                colors: [Color.black, colors[0].opacity(0.68), colors[1].opacity(0.45), Color.black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(colors[1].opacity(0.28))
                .frame(width: 300, height: 300)
                .blur(radius: 80)
                .offset(x: -70, y: -120)

            Circle()
                .fill(colors[0].opacity(0.32))
                .frame(width: 280, height: 280)
                .blur(radius: 85)
                .offset(x: 90, y: 110)

            VStack {
                Spacer()
                Text("1080p60 • HDR • Adaptive HLS")
                    .font(.caption.weight(.bold).monospaced())
                    .foregroundStyle(.white.opacity(0.55))
                    .tracking(1.1)
                    .padding(.bottom, 180)
            }
        }
    }

    private func scheduleAutoHide() {
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled && player.isPlaying {
                withAnimation(.easeInOut(duration: 0.25)) {
                    showControls = false
                }
            }
        }
    }

    private func flashSeek(_ text: String) {
        withAnimation(.snappy) { seekRipple = text }
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation(.easeOut) { seekRipple = nil }
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        let total = max(0, Int(seconds))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }
}
