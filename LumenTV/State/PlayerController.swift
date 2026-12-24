import SwiftUI
import AVFoundation
import AVKit
import MediaPlayer
import Observation

struct StreamTrackOption: Identifiable, Hashable {
    let id: String
    let displayName: String
    let languageCode: String?
    let option: AVMediaSelectionOption?
}

struct StreamStats: Equatable {
    var resolutionText: String = "—"
    var bitrateText: String = "—"
    var bufferSeconds: Double = 0
    var droppedFrames: Int = 0
    var serverAddress: String = "—"
    var isLive: Bool = true
}

@MainActor
@Observable
final class PlayerController {
    let player = AVPlayer()

    var currentChannel: Channel?
    var currentVOD: VODItem?
    var isFullScreenPresented = false
    var isPlaying = false
    var isBuffering = false
    var isMuted = false
    var errorMessage: String?

    var aspectMode: VideoAspectPreference = .fit
    var playbackRate: Float = 1.0
    var sleepTimerRemaining: Int?
    var currentTime: Double = 0
    var duration: Double = 0
    var isSeekable = false
    var isPiPActive = false

    var audioTracks: [StreamTrackOption] = []
    var subtitleTracks: [StreamTrackOption] = []
    var selectedAudioID: String?
    var selectedSubtitleID: String?
    var stats = StreamStats()

    var retryAttempt = 0
    var maxRetries = 3
    var showZapBanner = false

    private var statusObservation: NSKeyValueObservation?
    private var timeControlObservation: NSKeyValueObservation?
    private var timeObserver: Any?
    private var sleepTask: Task<Void, Never>?
    private var statsTask: Task<Void, Never>?
    private var zapBannerTask: Task<Void, Never>?
    private var isDemoPreviewOnly = false

    var hasActiveMedia: Bool {
        currentChannel != nil || currentVOD != nil
    }

    var activeTitle: String {
        currentChannel?.name ?? currentVOD?.title ?? ""
    }

    var activeSubtitle: String {
        currentChannel?.groupTitle ?? currentVOD?.groupTitle ?? ""
    }

    var videoGravity: AVLayerVideoGravity {
        switch aspectMode {
        case .fit: return .resizeAspect
        case .fill: return .resizeAspectFill
        case .stretch: return .resize
        }
    }

    init() {
        configureAudioSession()
        configureRemoteCommands()
        observePlayer()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, policy: .longFormVideo)
        try? session.setActive(true)
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.play() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
    }

    private func observePlayer() {
        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] avPlayer, _ in
            Task { @MainActor in
                guard let self else { return }
                switch avPlayer.timeControlStatus {
                case .playing:
                    self.isPlaying = true
                    self.isBuffering = false
                    self.retryAttempt = 0
                case .waitingToPlayAtSpecifiedRate:
                    self.isBuffering = true
                case .paused:
                    self.isPlaying = false
                    self.isBuffering = false
                @unknown default:
                    break
                }
            }
        }

        let interval = CMTime(seconds: 1, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                self.currentTime = time.seconds.isFinite ? time.seconds : 0
                if let item = self.player.currentItem {
                    let dur = item.duration.seconds
                    if dur.isFinite && dur > 0 {
                        self.duration = dur
                        self.isSeekable = true
                    } else {
                        self.duration = 0
                        self.isSeekable = !item.seekableTimeRanges.isEmpty
                    }
                }
            }
        }
    }

    /// Seeds a channel into the mini-player without triggering live network traffic (useful for demo/UI tests).
    func seedMiniPlayerPreview(channel: Channel) {
        currentChannel = channel
        currentVOD = nil
        isPlaying = true
        isBuffering = false
        errorMessage = nil
        isDemoPreviewOnly = true
        stats = StreamStats(
            resolutionText: "1920 × 1080 • 60fps",
            bitrateText: "8.4 Mbps",
            bufferSeconds: 4.2,
            droppedFrames: 0,
            serverAddress: "edge-hls.demo",
            isLive: true
        )
    }

    func play(channel: Channel, store: AppStore, presentFullScreen: Bool = true) {
        isDemoPreviewOnly = false
        currentVOD = nil
        currentChannel = channel
        aspectMode = store.settings.defaultAspect
        maxRetries = store.settings.autoRetryCount
        retryAttempt = 0
        errorMessage = nil
        store.recordWatch(channel)

        if presentFullScreen {
            isFullScreenPresented = true
        }

        // Flash brief zap banner when switching channels
        showZapBannerTemporarily()

        if ProcessInfo.processInfo.arguments.contains("--demo-mode") {
            seedMiniPlayerPreview(channel: channel)
            return
        }

        loadURL(
            channel.streamURL,
            title: channel.name,
            subtitle: channel.groupTitle,
            headers: channel.effectiveHeaders,
            defaultUserAgent: store.settings.customUserAgent
        )
    }

    func play(vod: VODItem, store: AppStore) {
        isDemoPreviewOnly = false
        currentChannel = nil
        currentVOD = vod
        aspectMode = store.settings.defaultAspect
        maxRetries = store.settings.autoRetryCount
        retryAttempt = 0
        errorMessage = nil
        isFullScreenPresented = true

        if ProcessInfo.processInfo.arguments.contains("--demo-mode") {
            isPlaying = true
            isBuffering = false
            isSeekable = true
            duration = Double((vod.durationMinutes ?? 12) * 60)
            currentTime = 95
            return
        }

        loadURL(
            vod.streamURL,
            title: vod.title,
            subtitle: vod.groupTitle,
            headers: [:],
            defaultUserAgent: store.settings.customUserAgent
        )
    }

    func playDirectURL(_ url: URL, title: String = "Direct Stream", userAgent: String? = nil) {
        let temp = Channel(
            id: "direct::\(url.absoluteString)",
            playlistID: UUID(),
            name: title,
            groupTitle: "Direct Stream",
            streamURL: url,
            userAgent: userAgent
        )
        isDemoPreviewOnly = false
        currentVOD = nil
        currentChannel = temp
        isFullScreenPresented = true
        loadURL(url, title: title, subtitle: "Direct Stream", headers: temp.effectiveHeaders, defaultUserAgent: userAgent)
    }

    private func loadURL(_ url: URL, title: String, subtitle: String, headers: [String: String], defaultUserAgent: String?) {
        var resolvedHeaders = headers
        if resolvedHeaders["User-Agent"] == nil, let ua = defaultUserAgent?.nilIfEmpty {
            resolvedHeaders["User-Agent"] = ua
        }

        var options: [String: Any] = [:]
        if !resolvedHeaders.isEmpty {
            options["AVURLAssetHTTPHeaderFieldsKey"] = resolvedHeaders
        }

        let asset = AVURLAsset(url: url, options: options)
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = 5.0

        statusObservation?.invalidate()
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] playerItem, _ in
            Task { @MainActor in
                guard let self else { return }
                switch playerItem.status {
                case .readyToPlay:
                    self.errorMessage = nil
                    self.isBuffering = false
                    await self.refreshTracks(for: playerItem)
                case .failed:
                    if self.retryAttempt < self.maxRetries {
                        self.retryAttempt += 1
                        try? await Task.sleep(for: .seconds(Double(self.retryAttempt) * 1.2))
                        self.loadURL(url, title: title, subtitle: subtitle, headers: headers, defaultUserAgent: defaultUserAgent)
                    } else {
                        self.errorMessage = playerItem.error?.localizedDescription ?? "Stream could not be played by AVPlayer. Try opening in VLC or Infuse."
                        self.isBuffering = false
                        self.isPlaying = false
                    }
                default:
                    break
                }
            }
        }

        isBuffering = true
        player.replaceCurrentItem(with: item)
        player.isMuted = isMuted
        player.play()
        player.rate = playbackRate
        updateNowPlayingInfo(title: title, subtitle: subtitle)
        startStatsPolling()
    }

    func togglePlayPause() {
        if isDemoPreviewOnly {
            isPlaying.toggle()
            return
        }
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        if isDemoPreviewOnly { isPlaying = true; return }
        player.play()
        player.rate = playbackRate
    }

    func pause() {
        if isDemoPreviewOnly { isPlaying = false; return }
        player.pause()
    }

    func toggleMute() {
        isMuted.toggle()
        player.isMuted = isMuted
    }

    func stop() {
        statusObservation?.invalidate()
        statsTask?.cancel()
        sleepTask?.cancel()
        player.pause()
        player.replaceCurrentItem(with: nil)
        currentChannel = nil
        currentVOD = nil
        isPlaying = false
        isBuffering = false
        isFullScreenPresented = false
        errorMessage = nil
        sleepTimerRemaining = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func retry(store: AppStore) {
        if let ch = currentChannel {
            play(channel: ch, store: store, presentFullScreen: isFullScreenPresented)
        } else if let vod = currentVOD {
            play(vod: vod, store: store)
        }
    }

    func seek(by seconds: Double) {
        guard isSeekable else { return }
        let target = max(0, currentTime + seconds)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
    }

    func seek(to seconds: Double) {
        guard isSeekable else { return }
        player.seek(to: CMTime(seconds: max(0, seconds), preferredTimescale: 600))
    }

    func cycleAspectMode() {
        let all = VideoAspectPreference.allCases
        if let idx = all.firstIndex(of: aspectMode) {
            aspectMode = all[(idx + 1) % all.count]
        }
    }

    func setPlaybackRate(_ rate: Float) {
        playbackRate = rate
        if isPlaying {
            player.rate = rate
        }
    }

    func setSleepTimer(minutes: Int?) {
        sleepTask?.cancel()
        sleepTimerRemaining = minutes
        guard let minutes else { return }
        sleepTask = Task { [weak self] in
            var remaining = minutes
            while remaining > 0 {
                try? await Task.sleep(for: .seconds(60))
                if Task.isCancelled { return }
                remaining -= 1
                await MainActor.run {
                    self?.sleepTimerRemaining = remaining > 0 ? remaining : nil
                }
            }
            await MainActor.run {
                self?.pause()
                self?.sleepTimerRemaining = nil
            }
        }
    }

    func zapNext(in channels: [Channel], store: AppStore) {
        guard !channels.isEmpty else { return }
        if let current = currentChannel, let idx = channels.firstIndex(where: { $0.id == current.id }) {
            let next = channels[(idx + 1) % channels.count]
            play(channel: next, store: store, presentFullScreen: isFullScreenPresented)
        } else {
            play(channel: channels[0], store: store, presentFullScreen: isFullScreenPresented)
        }
    }

    func zapPrevious(in channels: [Channel], store: AppStore) {
        guard !channels.isEmpty else { return }
        if let current = currentChannel, let idx = channels.firstIndex(where: { $0.id == current.id }) {
            let prev = channels[(idx - 1 + channels.count) % channels.count]
            play(channel: prev, store: store, presentFullScreen: isFullScreenPresented)
        } else {
            play(channel: channels[0], store: store, presentFullScreen: isFullScreenPresented)
        }
    }

    private func showZapBannerTemporarily() {
        zapBannerTask?.cancel()
        withAnimation(.bouncy(duration: 0.3)) {
            showZapBanner = true
        }
        zapBannerTask = Task {
            try? await Task.sleep(for: .seconds(2.8))
            if !Task.isCancelled {
                withAnimation(.easeOut(duration: 0.3)) {
                    showZapBanner = false
                }
            }
        }
    }

    private func refreshTracks(for item: AVPlayerItem) async {
        var newAudio: [StreamTrackOption] = []
        if let audioGroup = try? await item.asset.loadMediaSelectionGroup(for: .audible) {
            let selected = item.currentMediaSelection.selectedMediaOption(in: audioGroup)
            for (idx, opt) in audioGroup.options.enumerated() {
                let id = "audio_\(idx)_\(opt.displayName)"
                newAudio.append(StreamTrackOption(id: id, displayName: opt.displayName, languageCode: opt.extendedLanguageTag, option: opt))
                if opt == selected { selectedAudioID = id }
            }
        }
        audioTracks = newAudio

        var newSubs: [StreamTrackOption] = [StreamTrackOption(id: "off", displayName: "Off", languageCode: nil, option: nil)]
        selectedSubtitleID = "off"
        if let legibleGroup = try? await item.asset.loadMediaSelectionGroup(for: .legible) {
            let selected = item.currentMediaSelection.selectedMediaOption(in: legibleGroup)
            for (idx, opt) in legibleGroup.options.enumerated() {
                let id = "sub_\(idx)_\(opt.displayName)"
                newSubs.append(StreamTrackOption(id: id, displayName: opt.displayName, languageCode: opt.extendedLanguageTag, option: opt))
                if opt == selected { selectedSubtitleID = id }
            }
        }
        subtitleTracks = newSubs
    }

    func selectAudio(_ track: StreamTrackOption) async {
        guard let item = player.currentItem,
              let group = try? await item.asset.loadMediaSelectionGroup(for: .audible) else { return }
        item.select(track.option, in: group)
        selectedAudioID = track.id
    }

    func selectSubtitle(_ track: StreamTrackOption) async {
        guard let item = player.currentItem,
              let group = try? await item.asset.loadMediaSelectionGroup(for: .legible) else { return }
        item.select(track.option, in: group)
        selectedSubtitleID = track.id
    }

    private func startStatsPolling() {
        statsTask?.cancel()
        statsTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.5))
                guard let self, !Task.isCancelled else { break }
                if let item = self.player.currentItem {
                    let size = item.presentationSize
                    let res = (size.width > 0 && size.height > 0) ? "\(Int(size.width)) × \(Int(size.height))" : "—"
                    let event = item.accessLog()?.events.last
                    let bitrateMbps = event.map { $0.observedBitrate / 1_000_000.0 } ?? 0
                    let bitrateText = bitrateMbps > 0 ? String(format: "%.1f Mbps", bitrateMbps) : "—"
                    let buffer: Double = item.loadedTimeRanges.first?.timeRangeValue.duration.seconds ?? 0
                    self.stats = StreamStats(
                        resolutionText: res,
                        bitrateText: bitrateText,
                        bufferSeconds: buffer.isFinite ? buffer : 0,
                        droppedFrames: event?.numberOfDroppedVideoFrames ?? 0,
                        serverAddress: event?.serverAddress ?? (self.currentChannel?.streamURL.host ?? "—"),
                        isLive: self.currentChannel != nil
                    )
                }
            }
        }
    }

    private func updateNowPlayingInfo(title: String, subtitle: String) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: subtitle,
            MPNowPlayingInfoPropertyIsLiveStream: currentChannel != nil
        ]
        if isSeekable && duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
