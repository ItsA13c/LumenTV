import SwiftUI
import Observation

@MainActor
@Observable
final class AppStore {
    let persistence: PersistenceStore

    var playlists: [Playlist] = []
    var channels: [Channel] = []
    var vodItems: [VODItem] = []
    var epgByChannel: [String: [EPGProgram]] = [:]
    var favoriteIDs: Set<String> = []
    var hiddenGroups: Set<String> = []
    var history: [WatchHistoryEntry] = []
    var reminders: [ProgramReminder] = []
    var recentSearches: [String] = []
    var settings: AppSettings = AppSettings()

    // Ephemeral UI / sync state
    var isSyncing = false
    var syncStatusMessage: String?
    var lastErrorMessage: String?
    var isParentalUnlocked = false
    var activeToast: ToastMessage?
    var isDemoMode = false

    // Lookup cache for fast EPG resolution
    private var normalizedEPGKeyMap: [String: String] = [:]

    init(persistence: PersistenceStore = PersistenceStore()) {
        self.persistence = persistence
        let args = ProcessInfo.processInfo.arguments

        if args.contains("--reset-state") {
            persistence.clearAll()
        }

        if args.contains("--demo-mode") {
            isDemoMode = true
            loadDemoPack(persist: false)
            // Seed a couple of favorites & watch history for rich screenshots
            let demoCh = channels
            if demoCh.count >= 4 {
                favoriteIDs = [demoCh[0].id, demoCh[1].id, demoCh[2].id, demoCh[4].id]
                history = [
                    WatchHistoryEntry(channelID: demoCh[0].id, channelName: demoCh[0].name, groupTitle: demoCh[0].groupTitle, watchedAt: Date().addingTimeInterval(-600)),
                    WatchHistoryEntry(channelID: demoCh[2].id, channelName: demoCh[2].name, groupTitle: demoCh[2].groupTitle, watchedAt: Date().addingTimeInterval(-3200)),
                    WatchHistoryEntry(channelID: demoCh[3].id, channelName: demoCh[3].name, groupTitle: demoCh[3].groupTitle, watchedAt: Date().addingTimeInterval(-8400))
                ]
            }
            recentSearches = ["Sports", "4K Cinema", "News", "Sci-Fi"]
            settings.appearance = .dark
            rebuildEPGIndex()
            return
        }

        let loaded = persistence.load()
        playlists = loaded.playlists
        channels = loaded.channels
        vodItems = loaded.vodItems
        epgByChannel = loaded.epgByChannel
        favoriteIDs = loaded.favoriteIDs
        hiddenGroups = loaded.hiddenGroups
        history = loaded.history
        reminders = loaded.reminders
        recentSearches = loaded.recentSearches
        settings = loaded.settings
        rebuildEPGIndex()
    }

    // MARK: - Persistence

    func save() {
        guard !isDemoMode else { return }
        let snapshot = PersistedState(
            playlists: playlists,
            channels: channels,
            vodItems: vodItems,
            epgByChannel: epgByChannel,
            favoriteIDs: favoriteIDs,
            hiddenGroups: hiddenGroups,
            history: history,
            reminders: reminders,
            recentSearches: recentSearches,
            settings: settings
        )
        persistence.save(snapshot)
    }

    // MARK: - Computed Channel Views

    var enabledPlaylistIDs: Set<UUID> {
        Set(playlists.filter(\.isEnabled).map(\.id))
    }

    var visibleChannels: [Channel] {
        let enabled = enabledPlaylistIDs
        return channels.filter { ch in
            guard enabled.contains(ch.playlistID) else { return false }
            if hiddenGroups.contains(ch.groupTitle) { return false }
            if settings.hideAdultGroups && ch.isAdult && !isParentalUnlocked { return false }
            return true
        }
    }

    var allGroups: [String] {
        var counts: [String: Int] = [:]
        for ch in visibleChannels {
            counts[ch.groupTitle, default: 0] += 1
        }
        return counts.keys.sorted { lhs, rhs in
            let lc = counts[lhs] ?? 0
            let rc = counts[rhs] ?? 0
            if lc != rc { return lc > rc }
            return lhs < rhs
        }
    }

    var allRawGroups: [String] {
        Array(Set(channels.map(\.groupTitle))).sorted()
    }

    var favoriteChannels: [Channel] {
        visibleChannels.filter { favoriteIDs.contains($0.id) }
    }

    var recentlyWatchedChannels: [Channel] {
        let map = Dictionary(uniqueKeysWithValues: visibleChannels.map { ($0.id, $0) })
        return history
            .sorted { $0.watchedAt > $1.watchedAt }
            .compactMap { map[$0.channelID] }
    }

    func channels(in group: String?, sortedBy sort: ChannelSortOrder? = nil) -> [Channel] {
        let filtered: [Channel]
        if let group, !group.isEmpty, group != "All" {
            filtered = visibleChannels.filter { $0.groupTitle == group }
        } else {
            filtered = visibleChannels
        }

        let order = sort ?? settings.sortOrder
        switch order {
        case .playlist:
            return filtered
        case .nameAZ:
            return filtered.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .nameZA:
            return filtered.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedDescending }
        case .number:
            return filtered.sorted { ($0.channelNumber ?? Int.max) < ($1.channelNumber ?? Int.max) }
        case .favoritesFirst:
            return filtered.sorted { lhs, rhs in
                let lf = favoriteIDs.contains(lhs.id)
                let rf = favoriteIDs.contains(rhs.id)
                if lf != rf { return lf }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }

    func searchChannels(query: String) -> [Channel] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        return visibleChannels.filter {
            $0.name.lowercased().contains(q)
                || $0.groupTitle.lowercased().contains(q)
                || (currentProgram(for: $0)?.title.lowercased().contains(q) ?? false)
        }
    }

    func searchPrograms(query: String) -> [(Channel, EPGProgram)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        let now = Date()
        var matches: [(Channel, EPGProgram)] = []
        for channel in visibleChannels {
            let progs = programs(for: channel)
            for prog in progs where prog.stop >= now {
                if prog.title.lowercased().contains(q) || (prog.descriptionText?.lowercased().contains(q) ?? false) {
                    matches.append((channel, prog))
                    break
                }
            }
            if matches.count >= 40 { break }
        }
        return matches
    }

    // MARK: - Favorites / Groups / History / Search

    func isFavorite(_ channel: Channel) -> Bool {
        favoriteIDs.contains(channel.id)
    }

    func toggleFavorite(_ channel: Channel) {
        if favoriteIDs.contains(channel.id) {
            favoriteIDs.remove(channel.id)
            showToast("Removed from Favorites", systemImage: "star.slash")
        } else {
            favoriteIDs.insert(channel.id)
            showToast("Added to Favorites", systemImage: "star.fill")
        }
        save()
    }

    func toggleGroupVisibility(_ group: String) {
        if hiddenGroups.contains(group) {
            hiddenGroups.remove(group)
        } else {
            hiddenGroups.insert(group)
        }
        save()
    }

    func recordWatch(_ channel: Channel) {
        history.removeAll { $0.channelID == channel.id }
        history.insert(
            WatchHistoryEntry(
                channelID: channel.id,
                channelName: channel.name,
                groupTitle: channel.groupTitle,
                watchedAt: Date()
            ),
            at: 0
        )
        if history.count > 50 {
            history = Array(history.prefix(50))
        }
        settings.lastPlayedChannelID = channel.id
        save()
    }

    func addRecentSearch(_ term: String) {
        let clean = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 2 else { return }
        recentSearches.removeAll { $0.caseInsensitiveCompare(clean) == .orderedSame }
        recentSearches.insert(clean, at: 0)
        if recentSearches.count > 10 {
            recentSearches = Array(recentSearches.prefix(10))
        }
        save()
    }

    func clearRecentSearches() {
        recentSearches.removeAll()
        save()
    }

    func clearHistory() {
        history.removeAll()
        save()
        showToast("Watch history cleared", systemImage: "clock.arrow.circlepath")
    }

    // MARK: - EPG Lookup

    private func rebuildEPGIndex() {
        var map: [String: String] = [:]
        for key in epgByChannel.keys {
            map[key.lowercased()] = key
            map[key.normalizedForMatching] = key
        }
        normalizedEPGKeyMap = map
    }

    func resolvedEPGKey(for channel: Channel) -> String? {
        if let tvg = channel.tvgID {
            if epgByChannel[tvg] != nil { return tvg }
            if let hit = normalizedEPGKeyMap[tvg.lowercased()] { return hit }
            if let hit = normalizedEPGKeyMap[tvg.normalizedForMatching] { return hit }
        }
        if let tvgName = channel.tvgName {
            if let hit = normalizedEPGKeyMap[tvgName.lowercased()] { return hit }
            if let hit = normalizedEPGKeyMap[tvgName.normalizedForMatching] { return hit }
        }
        if let hit = normalizedEPGKeyMap[channel.name.lowercased()] { return hit }
        return normalizedEPGKeyMap[channel.name.normalizedForMatching]
    }

    func programs(for channel: Channel) -> [EPGProgram] {
        guard let key = resolvedEPGKey(for: channel) else { return [] }
        return epgByChannel[key] ?? []
    }

    func currentProgram(for channel: Channel, at date: Date = Date()) -> EPGProgram? {
        programs(for: channel).first { $0.isLive(at: date) }
    }

    func nextProgram(for channel: Channel, at date: Date = Date()) -> EPGProgram? {
        let list = programs(for: channel)
        if let currentIndex = list.firstIndex(where: { $0.isLive(at: date) }), currentIndex + 1 < list.count {
            return list[currentIndex + 1]
        }
        return list.first { $0.start > date }
    }

    // MARK: - Reminders

    func hasReminder(for program: EPGProgram) -> Bool {
        reminders.contains { $0.programID == program.id }
    }

    func toggleReminder(program: EPGProgram, channel: Channel) {
        if let idx = reminders.firstIndex(where: { $0.programID == program.id }) {
            let removed = reminders.remove(at: idx)
            NotificationManager.cancelReminder(programID: removed.programID)
            showToast("Reminder removed", systemImage: "bell.slash")
            save()
        } else {
            let reminder = ProgramReminder(
                programID: program.id,
                channelID: channel.id,
                channelName: channel.name,
                programTitle: program.title,
                startDate: program.start,
                leadMinutes: settings.reminderLeadMinutes
            )
            reminders.append(reminder)
            save()
            showToast("Reminder set for \(program.title)", systemImage: "bell.badge.fill")
            Task {
                await NotificationManager.scheduleReminder(reminder)
            }
        }
    }

    // MARK: - Playlist Importing & Sync

    func loadDemoPack(persist: Bool = true) {
        let demo = SampleData.buildDemoPlaylist()
        playlists.removeAll { $0.id == demo.id }
        playlists.insert(demo, at: 0)

        channels.removeAll { $0.playlistID == demo.id }
        channels.insert(contentsOf: SampleData.buildDemoChannels(), at: 0)

        vodItems.removeAll { $0.playlistID == demo.id }
        vodItems.insert(contentsOf: SampleData.buildDemoVOD(), at: 0)

        let demoEPG = SampleData.buildDemoEPG()
        for (k, v) in demoEPG {
            epgByChannel[k] = v
        }
        rebuildEPGIndex()

        if persist {
            save()
            showToast("Loaded Lumen Demo Pack", systemImage: "sparkles.tv")
        }
    }

    func addM3UFromURL(name: String, urlString: String, epgURLString: String? = nil, customUserAgent: String? = nil) async -> Bool {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            lastErrorMessage = "Please enter a valid http:// or https:// playlist URL."
            return false
        }

        isSyncing = true
        syncStatusMessage = "Downloading playlist..."
        defer { isSyncing = false; syncStatusMessage = nil }

        do {
            var request = URLRequest(url: url, timeoutInterval: 30)
            let ua = customUserAgent?.nilIfEmpty ?? settings.customUserAgent
            request.setValue(ua, forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw NSError(domain: "LumenTV", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode) downloading playlist."])
            }
            guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                throw NSError(domain: "LumenTV", code: -2, userInfo: [NSLocalizedDescriptionKey: "Could not decode playlist text."])
            }

            let playlistID = UUID()
            let parsed = await Task.detached(priority: .userInitiated) {
                M3UParser.parse(content: text, playlistID: playlistID)
            }.value

            guard !parsed.channels.isEmpty else {
                throw NSError(domain: "LumenTV", code: -3, userInfo: [NSLocalizedDescriptionKey: "No playable channels found in that playlist."])
            }

            let resolvedEPG = epgURLString?.nilIfEmpty ?? parsed.epgURLs.first?.absoluteString
            let groupCount = Set(parsed.channels.map(\.groupTitle)).count
            let playlist = Playlist(
                id: playlistID,
                name: name.nilIfEmpty ?? (url.host ?? "M3U Playlist"),
                sourceType: .m3uURL,
                urlString: url.absoluteString,
                epgURLString: resolvedEPG,
                channelCount: parsed.channels.count,
                groupCount: groupCount,
                lastUpdated: Date(),
                customUserAgent: customUserAgent?.nilIfEmpty,
                autoRefreshHours: parsed.refreshHours ?? 24
            )

            playlists.append(playlist)
            channels.append(contentsOf: parsed.channels)
            save()
            showToast("Imported \(parsed.channels.count) channels", systemImage: "checkmark.circle.fill")

            if let epgStr = resolvedEPG, let epgURL = URL(string: epgStr) {
                await refreshEPG(from: epgURL)
            }
            return true
        } catch {
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    func addM3UFromText(name: String, content: String, sourceType: PlaylistSourceType = .m3uText, epgURLString: String? = nil) async -> Bool {
        let playlistID = UUID()
        let parsed = await Task.detached(priority: .userInitiated) {
            M3UParser.parse(content: content, playlistID: playlistID)
        }.value

        guard !parsed.channels.isEmpty else {
            lastErrorMessage = "No valid channels found in the M3U content."
            return false
        }

        let resolvedEPG = epgURLString?.nilIfEmpty ?? parsed.epgURLs.first?.absoluteString
        let groupCount = Set(parsed.channels.map(\.groupTitle)).count
        let playlist = Playlist(
            id: playlistID,
            name: name.nilIfEmpty ?? "Imported Playlist",
            sourceType: sourceType,
            epgURLString: resolvedEPG,
            channelCount: parsed.channels.count,
            groupCount: groupCount,
            lastUpdated: Date(),
            autoRefreshHours: nil
        )
        playlists.append(playlist)
        channels.append(contentsOf: parsed.channels)
        save()
        showToast("Imported \(parsed.channels.count) channels", systemImage: "checkmark.circle.fill")

        if let epgStr = resolvedEPG, let epgURL = URL(string: epgStr) {
            await refreshEPG(from: epgURL)
        }
        return true
    }

    func addXtreamPlaylist(
        name: String,
        serverURL: String,
        username: String,
        password: String,
        outputFormat: String = "m3u8",
        customUserAgent: String? = nil,
        existingPlaylistID: UUID? = nil
    ) async -> Bool {
        isSyncing = true
        syncStatusMessage = "Connecting to Xtream server..."
        defer { isSyncing = false; syncStatusMessage = nil }

        do {
            let ua = customUserAgent?.nilIfEmpty ?? settings.customUserAgent
            let client = try XtreamClient(
                serverURLString: serverURL,
                username: username,
                password: password,
                outputFormat: outputFormat,
                userAgent: ua
            )
            let playlistID = existingPlaylistID ?? UUID()
            let result = try await client.sync(playlistID: playlistID)

            KeychainStore.save(password: password, for: playlistID.uuidString)
            let groupCount = Set(result.channels.map(\.groupTitle)).count
            let playlist = Playlist(
                id: playlistID,
                name: name.nilIfEmpty ?? (client.serverBaseURL.host ?? "Xtream Server"),
                sourceType: .xtream,
                urlString: client.serverBaseURL.absoluteString,
                epgURLString: result.epgURL?.absoluteString,
                xtreamInfo: result.accountInfo,
                channelCount: result.channels.count,
                vodCount: result.vodItems.count,
                groupCount: groupCount,
                lastUpdated: Date(),
                customUserAgent: customUserAgent?.nilIfEmpty,
                autoRefreshHours: 24
            )
            if let existingIdx = playlists.firstIndex(where: { $0.id == playlistID }) {
                playlists[existingIdx] = playlist
                channels.removeAll { $0.playlistID == playlistID }
                vodItems.removeAll { $0.playlistID == playlistID }
            } else {
                playlists.append(playlist)
            }
            channels.append(contentsOf: result.channels)
            vodItems.append(contentsOf: result.vodItems)
            save()
            showToast("Synced \(result.channels.count) live & \(result.vodItems.count) VOD", systemImage: "server.rack")

            if let epgURL = result.epgURL {
                await refreshEPG(from: epgURL)
            }
            return true
        } catch {
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    func refreshPlaylist(_ playlist: Playlist) async {
        switch playlist.sourceType {
        case .demo:
            loadDemoPack(persist: true)
        case .m3uFile, .m3uText:
            if let epgStr = playlist.epgURLString, let url = URL(string: epgStr) {
                await refreshEPG(from: url)
            }
        case .m3uURL:
            guard let urlString = playlist.urlString, let url = URL(string: urlString) else { return }
            isSyncing = true
            syncStatusMessage = "Refreshing \(playlist.name)..."
            defer { isSyncing = false; syncStatusMessage = nil }
            do {
                var request = URLRequest(url: url, timeoutInterval: 30)
                request.setValue(playlist.customUserAgent ?? settings.customUserAgent, forHTTPHeaderField: "User-Agent")
                let (data, _) = try await URLSession.shared.data(for: request)
                guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else { return }
                let pid = playlist.id
                let parsed = await Task.detached(priority: .userInitiated) {
                    M3UParser.parse(content: text, playlistID: pid)
                }.value
                guard !parsed.channels.isEmpty else { return }

                channels.removeAll { $0.playlistID == pid }
                channels.append(contentsOf: parsed.channels)
                if let idx = playlists.firstIndex(where: { $0.id == pid }) {
                    playlists[idx].channelCount = parsed.channels.count
                    playlists[idx].groupCount = Set(parsed.channels.map(\.groupTitle)).count
                    playlists[idx].lastUpdated = Date()
                    playlists[idx].lastError = nil
                    if playlists[idx].epgURLString == nil {
                        playlists[idx].epgURLString = parsed.epgURLs.first?.absoluteString
                    }
                }
                save()
                showToast("Refreshed \(playlist.name)", systemImage: "arrow.clockwise")
                if let epgStr = playlist.epgURLString ?? parsed.epgURLs.first?.absoluteString, let epgURL = URL(string: epgStr) {
                    await refreshEPG(from: epgURL)
                }
            } catch {
                if let idx = playlists.firstIndex(where: { $0.id == playlist.id }) {
                    playlists[idx].lastError = error.localizedDescription
                }
                lastErrorMessage = error.localizedDescription
            }
        case .xtream:
            guard let info = playlist.xtreamInfo,
                  let password = KeychainStore.load(for: playlist.id.uuidString) else {
                lastErrorMessage = "Missing saved credentials for \(playlist.name)."
                return
            }
            isSyncing = true
            syncStatusMessage = "Syncing \(playlist.name)..."
            defer { isSyncing = false; syncStatusMessage = nil }
            do {
                let client = try XtreamClient(
                    serverURLString: info.serverURL,
                    username: info.username,
                    password: password,
                    userAgent: playlist.customUserAgent ?? settings.customUserAgent
                )
                let result = try await client.sync(playlistID: playlist.id)
                channels.removeAll { $0.playlistID == playlist.id }
                channels.append(contentsOf: result.channels)
                vodItems.removeAll { $0.playlistID == playlist.id }
                vodItems.append(contentsOf: result.vodItems)
                if let idx = playlists.firstIndex(where: { $0.id == playlist.id }) {
                    playlists[idx].xtreamInfo = result.accountInfo
                    playlists[idx].channelCount = result.channels.count
                    playlists[idx].vodCount = result.vodItems.count
                    playlists[idx].groupCount = Set(result.channels.map(\.groupTitle)).count
                    playlists[idx].lastUpdated = Date()
                    playlists[idx].lastError = nil
                }
                save()
                showToast("Synced \(playlist.name)", systemImage: "arrow.clockwise")
                if let epgURL = result.epgURL {
                    await refreshEPG(from: epgURL)
                }
            } catch {
                if let idx = playlists.firstIndex(where: { $0.id == playlist.id }) {
                    playlists[idx].lastError = error.localizedDescription
                }
                lastErrorMessage = error.localizedDescription
            }
        }
    }

    func refreshAllPlaylists() async {
        for playlist in playlists where playlist.isEnabled {
            await refreshPlaylist(playlist)
        }
    }

    func refreshEPG(from url: URL) async {
        syncStatusMessage = "Updating EPG guide..."
        do {
            var request = URLRequest(url: url, timeoutInterval: 45)
            request.setValue(settings.customUserAgent, forHTTPHeaderField: "User-Agent")
            let (data, _) = try await URLSession.shared.data(for: request)
            let parsed = try await Task.detached(priority: .userInitiated) {
                try XMLTVParser.parse(data: data)
            }.value
            for (k, v) in parsed.programsByChannel {
                epgByChannel[k] = v
            }
            rebuildEPGIndex()
            save()
            showToast("EPG updated (\(parsed.programsByChannel.count) channels)", systemImage: "calendar.badge.clock")
        } catch {
            // Non-fatal; playlist remains usable without EPG
            lastErrorMessage = "EPG update failed: \(error.localizedDescription)"
        }
    }

    func togglePlaylistEnabled(_ playlist: Playlist) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        playlists[idx].isEnabled.toggle()
        save()
    }

    func deletePlaylist(_ playlist: Playlist) {
        playlists.removeAll { $0.id == playlist.id }
        channels.removeAll { $0.playlistID == playlist.id }
        vodItems.removeAll { $0.playlistID == playlist.id }
        KeychainStore.delete(for: playlist.id.uuidString)
        save()
        showToast("Deleted \(playlist.name)", systemImage: "trash")
    }

    func resetAllData() {
        playlists.removeAll()
        channels.removeAll()
        vodItems.removeAll()
        epgByChannel.removeAll()
        favoriteIDs.removeAll()
        hiddenGroups.removeAll()
        history.removeAll()
        reminders.removeAll()
        recentSearches.removeAll()
        settings = AppSettings()
        ParentalControl.clearPIN()
        persistence.clearAll()
        Task { await ImageCache.shared.clear() }
        showToast("All app data reset", systemImage: "arrow.counterclockwise")
    }

    func showToast(_ message: String, systemImage: String = "checkmark.circle.fill") {
        let toast = ToastMessage(message: message, systemImage: systemImage)
        withAnimation(.bouncy(duration: 0.35)) {
            activeToast = toast
        }
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            if activeToast?.id == toast.id {
                withAnimation(.easeOut(duration: 0.25)) {
                    activeToast = nil
                }
            }
        }
    }
}

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let message: String
    let systemImage: String
}
