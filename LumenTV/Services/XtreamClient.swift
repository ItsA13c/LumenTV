import Foundation

enum XtreamError: LocalizedError {
    case invalidServerURL
    case authenticationFailed
    case serverError(String)
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidServerURL: return "The server URL is invalid. Include http:// or https://."
        case .authenticationFailed: return "Xtream authentication failed. Check username and password."
        case .serverError(let msg): return msg
        case .decodingFailed: return "The server returned unexpected data."
        }
    }
}

struct XtreamSyncResult: Sendable {
    var accountInfo: XtreamAccountInfo
    var channels: [Channel]
    var vodItems: [VODItem]
    var epgURL: URL?
}

struct XtreamCredentials: Equatable, Sendable {
    var serverURL: String
    var username: String
    var password: String
}

struct XtreamSeason: Identifiable, Sendable {
    var id: Int { seasonNumber }
    let seasonNumber: Int
    let name: String
    let episodes: [VODItem]
}

struct XtreamClient: Sendable {
    let serverBaseURL: URL
    let username: String
    let password: String
    var outputFormat: String = "m3u8"
    var userAgent: String = "LumenTV/1.0"

    init(
        serverURLString: String,
        username: String,
        password: String,
        outputFormat: String = "m3u8",
        userAgent: String = "LumenTV/1.0"
    ) throws {
        var cleaned = serverURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleaned.lowercased().hasPrefix("http://") && !cleaned.lowercased().hasPrefix("https://") {
            cleaned = "http://" + cleaned
        }
        while cleaned.hasSuffix("/") {
            cleaned.removeLast()
        }
        guard let url = URL(string: cleaned), url.host != nil else {
            throw XtreamError.invalidServerURL
        }
        self.serverBaseURL = url
        self.username = username.trimmingCharacters(in: .whitespacesAndNewlines)
        self.password = password
        self.outputFormat = outputFormat
        self.userAgent = userAgent.nilIfEmpty ?? "LumenTV/1.0"
    }

    /// Extracts Xtream server URL, username, and password from a provider's M3U URL
    /// (e.g. `http://host:8080/get.php?username=alice&password=secret&type=m3u_plus`).
    static func parseCredentials(fromM3UURL raw: String) -> XtreamCredentials? {
        guard let components = URLComponents(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = components.scheme,
              let host = components.host else {
            return nil
        }
        let items = components.queryItems ?? []
        guard let user = items.first(where: { $0.name.lowercased() == "username" })?.value?.nilIfEmpty,
              let pass = items.first(where: { $0.name.lowercased() == "password" })?.value?.nilIfEmpty else {
            return nil
        }
        var server = "\(scheme)://\(host)"
        if let port = components.port {
            server += ":\(port)"
        }
        return XtreamCredentials(serverURL: server, username: user, password: pass)
    }

    func apiURL(action: String? = nil, extra: [URLQueryItem] = []) -> URL? {
        guard var components = URLComponents(url: serverBaseURL.appendingPathComponent("player_api.php"), resolvingAgainstBaseURL: false) else {
            return nil
        }
        var items = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password)
        ]
        if let action {
            items.append(URLQueryItem(name: "action", value: action))
        }
        items.append(contentsOf: extra)
        components.queryItems = items
        return components.url
    }

    var xmltvURL: URL? {
        guard var components = URLComponents(url: serverBaseURL.appendingPathComponent("xmltv.php"), resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.queryItems = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password)
        ]
        return components.url
    }

    func liveStreamURL(streamID: Int, ext: String? = nil) -> URL? {
        let resolvedExt = ext ?? outputFormat
        return URL(string: "\(serverBaseURL.absoluteString)/live/\(username)/\(password)/\(streamID).\(resolvedExt)")
    }

    func vodStreamURL(streamID: Int, ext: String) -> URL? {
        URL(string: "\(serverBaseURL.absoluteString)/movie/\(username)/\(password)/\(streamID).\(ext)")
    }

    func seriesEpisodeURL(episodeID: String, ext: String) -> URL? {
        URL(string: "\(serverBaseURL.absoluteString)/series/\(username)/\(password)/\(episodeID).\(ext)")
    }

    /// Xtream catchup/timeshift playback URL (`YYYY-MM-DD:HH-MM`).
    func timeshiftURL(streamID: Int, start: Date, durationMinutes: Int, ext: String? = nil) -> URL? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd:HH-mm"
        let startStr = formatter.string(from: start)
        let resolvedExt = ext ?? outputFormat
        return URL(string: "\(serverBaseURL.absoluteString)/timeshift/\(username)/\(password)/\(durationMinutes)/\(startStr)/\(streamID).\(resolvedExt)")
    }

    /// Validates credentials and returns account info without downloading the full catalog.
    func testConnection() async throws -> XtreamAccountInfo {
        guard let authURL = apiURL() else { throw XtreamError.invalidServerURL }
        let authData = try await fetchData(from: authURL)
        let authResponse = try JSONDecoder().decode(AuthResponse.self, from: authData)
        guard authResponse.userInfo.auth == 1 else {
            throw XtreamError.authenticationFailed
        }
        return makeAccountInfo(from: authResponse)
    }

    private func makeAccountInfo(from authResponse: AuthResponse) -> XtreamAccountInfo {
        let expDate: Date? = authResponse.userInfo.expDate.flatMap { Double($0) }.map { Date(timeIntervalSince1970: $0) }
        return XtreamAccountInfo(
            serverURL: serverBaseURL.absoluteString,
            username: username,
            status: authResponse.userInfo.status,
            expDate: expDate,
            isTrial: authResponse.userInfo.isTrial == "1",
            activeConnections: Int(authResponse.userInfo.activeCons ?? "0") ?? 0,
            maxConnections: Int(authResponse.userInfo.maxConnections ?? "1") ?? 1,
            allowedOutputFormats: authResponse.userInfo.allowedOutputFormats ?? [outputFormat],
            timezone: authResponse.serverInfo?.timezone
        )
    }

    func sync(playlistID: UUID) async throws -> XtreamSyncResult {
        // 1. Validate credentials & get account info
        guard let authURL = apiURL() else { throw XtreamError.invalidServerURL }
        let authData = try await fetchData(from: authURL)
        let authResponse = try JSONDecoder().decode(AuthResponse.self, from: authData)
        guard authResponse.userInfo.auth == 1 else {
            throw XtreamError.authenticationFailed
        }

        let preferredExt: String = {
            if let formats = authResponse.userInfo.allowedOutputFormats {
                if formats.contains(outputFormat) { return outputFormat }
                if formats.contains("m3u8") { return "m3u8" }
                if let first = formats.first { return first }
            }
            return outputFormat
        }()

        let account = makeAccountInfo(from: authResponse)

        // 2. Fetch live, VOD movies, and series concurrently
        async let liveCatsData = fetchOptional(action: "get_live_categories")
        async let liveStreamsData = fetchOptional(action: "get_live_streams")
        async let vodCatsData = fetchOptional(action: "get_vod_categories")
        async let vodStreamsData = fetchOptional(action: "get_vod_streams")
        async let seriesCatsData = fetchOptional(action: "get_series_categories")
        async let seriesListData = fetchOptional(action: "get_series")

        let (lcData, lsData, vcData, vsData, scData, sData) = await (
            liveCatsData, liveStreamsData, vodCatsData, vodStreamsData, seriesCatsData, seriesListData
        )

        let liveCategories = Self.decodeCategories(lcData)
        let vodCategories = Self.decodeCategories(vcData)
        let seriesCategories = Self.decodeCategories(scData)

        var channels: [Channel] = []
        if let lsData, let rawStreams = try? JSONDecoder().decode([RawLiveStream].self, from: lsData) {
            channels = rawStreams.compactMap { stream -> Channel? in
                guard let url = liveStreamURL(streamID: stream.streamId, ext: preferredExt) else { return nil }
                let group = liveCategories[stream.categoryId ?? ""] ?? "Live TV"
                let isAdult = stream.isAdult == "1" || Channel.detectAdult(group: group, name: stream.name)
                return Channel(
                    id: "\(playlistID.uuidString)::xtream::\(stream.streamId)",
                    playlistID: playlistID,
                    name: stream.name,
                    groupTitle: group,
                    streamURL: url,
                    logoURL: stream.streamIcon.flatMap { URL(string: $0) },
                    tvgID: stream.epgChannelId,
                    channelNumber: stream.num,
                    catchupType: stream.tvArchive == 1 ? "default" : nil,
                    catchupDays: stream.tvArchiveDuration,
                    userAgent: userAgent,
                    isAdult: isAdult
                )
            }
        }

        var vodItems: [VODItem] = []
        if let vsData, let rawVOD = try? JSONDecoder().decode([RawVODStream].self, from: vsData) {
            vodItems.append(contentsOf: rawVOD.compactMap { item -> VODItem? in
                let ext = item.containerExtension?.nilIfEmpty ?? "mp4"
                guard let url = vodStreamURL(streamID: item.streamId, ext: ext) else { return nil }
                let group = vodCategories[item.categoryId ?? ""] ?? "Movies"
                return VODItem(
                    id: "\(playlistID.uuidString)::vod::\(item.streamId)",
                    playlistID: playlistID,
                    kind: .movie,
                    title: item.name,
                    groupTitle: group,
                    streamURL: url,
                    posterURL: item.streamIcon.flatMap { URL(string: $0) },
                    plot: nil,
                    year: nil,
                    rating: item.rating5based.map { $0 * 2.0 },
                    durationMinutes: nil,
                    containerExtension: ext
                )
            })
        }

        if let sData, let rawSeries = try? JSONDecoder().decode([RawSeries].self, from: sData) {
            vodItems.append(contentsOf: rawSeries.compactMap { s -> VODItem? in
                guard let placeholderURL = apiURL(action: "get_series_info", extra: [URLQueryItem(name: "series_id", value: "\(s.seriesId)")]) else {
                    return nil
                }
                let group = seriesCategories[s.categoryId ?? ""] ?? "Series"
                return VODItem(
                    id: "\(playlistID.uuidString)::series::\(s.seriesId)",
                    playlistID: playlistID,
                    kind: .series,
                    title: s.name,
                    groupTitle: group,
                    streamURL: placeholderURL,
                    posterURL: s.cover.flatMap { URL(string: $0) },
                    plot: s.plot,
                    year: s.releaseDate.map { String($0.prefix(4)) },
                    rating: s.rating5based.map { $0 * 2.0 },
                    durationMinutes: nil,
                    containerExtension: nil
                )
            })
        }

        return XtreamSyncResult(
            accountInfo: account,
            channels: channels,
            vodItems: vodItems,
            epgURL: xmltvURL
        )
    }

    /// Fetches seasons and episodes for a series item on demand.
    func fetchSeriesSeasons(seriesID: Int, playlistID: UUID, seriesTitle: String, groupTitle: String) async throws -> [XtreamSeason] {
        guard let url = apiURL(action: "get_series_info", extra: [URLQueryItem(name: "series_id", value: "\(seriesID)")]) else {
            throw XtreamError.invalidServerURL
        }
        let data = try await fetchData(from: url)
        let decoded = try JSONDecoder().decode(SeriesInfoResponse.self, from: data)
        guard let episodesDict = decoded.episodes else { return [] }

        var seasons: [XtreamSeason] = []
        for (seasonKey, rawEpisodes) in episodesDict {
            let seasonNum = Int(seasonKey) ?? 1
            let mapped = rawEpisodes.compactMap { ep -> VODItem? in
                let ext = ep.containerExtension?.nilIfEmpty ?? "mp4"
                guard let epURL = seriesEpisodeURL(episodeID: ep.id, ext: ext) else { return nil }
                return VODItem(
                    id: "\(playlistID.uuidString)::ep::\(ep.id)",
                    playlistID: playlistID,
                    kind: .series,
                    title: ep.title?.nilIfEmpty ?? "Episode \(ep.episodeNum ?? 1)",
                    groupTitle: groupTitle,
                    streamURL: epURL,
                    posterURL: ep.info?.movieImage.flatMap { URL(string: $0) },
                    plot: ep.info?.plot,
                    year: nil,
                    rating: nil,
                    durationMinutes: ep.info?.durationSecs.map { max(1, $0 / 60) },
                    containerExtension: ext,
                    seasonNumber: seasonNum,
                    episodeNumber: ep.episodeNum,
                    seriesTitle: seriesTitle
                )
            }.sorted { ($0.episodeNumber ?? 0) < ($1.episodeNumber ?? 0) }

            seasons.append(XtreamSeason(seasonNumber: seasonNum, name: "Season \(seasonNum)", episodes: mapped))
        }
        return seasons.sorted { $0.seasonNumber < $1.seasonNumber }
    }

    private func fetchOptional(action: String) async -> Data? {
        guard let url = apiURL(action: action) else { return nil }
        return try? await fetchData(from: url)
    }

    private func fetchData(from url: URL) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 25)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw XtreamError.serverError("Server responded with HTTP \(http.statusCode).")
        }
        return data
    }

    private static func decodeCategories(_ data: Data?) -> [String: String] {
        guard let data, let list = try? JSONDecoder().decode([RawCategory].self, from: data) else {
            return [:]
        }
        var map: [String: String] = [:]
        for item in list {
            map[item.categoryId] = item.categoryName
        }
        return map
    }

    // MARK: - Codable DTOs

    struct AuthResponse: Codable {
        let userInfo: UserInfo
        let serverInfo: ServerInfo?

        enum CodingKeys: String, CodingKey {
            case userInfo = "user_info"
            case serverInfo = "server_info"
        }
    }

    struct UserInfo: Codable {
        let auth: Int?
        let status: String?
        let expDate: String?
        let isTrial: String?
        let activeCons: String?
        let maxConnections: String?
        let allowedOutputFormats: [String]?

        enum CodingKeys: String, CodingKey {
            case auth, status
            case expDate = "exp_date"
            case isTrial = "is_trial"
            case activeCons = "active_cons"
            case maxConnections = "max_connections"
            case allowedOutputFormats = "allowed_output_formats"
        }
    }

    struct ServerInfo: Codable {
        let timezone: String?
    }

    struct RawCategory: Codable {
        let categoryId: String
        let categoryName: String

        enum CodingKeys: String, CodingKey {
            case categoryId = "category_id"
            case categoryName = "category_name"
        }
    }

    struct RawLiveStream: Codable {
        let num: Int?
        let name: String
        let streamId: Int
        let streamIcon: String?
        let epgChannelId: String?
        let categoryId: String?
        let isAdult: String?
        let tvArchive: Int?
        let tvArchiveDuration: Int?

        enum CodingKeys: String, CodingKey {
            case num, name
            case streamId = "stream_id"
            case streamIcon = "stream_icon"
            case epgChannelId = "epg_channel_id"
            case categoryId = "category_id"
            case isAdult = "is_adult"
            case tvArchive = "tv_archive"
            case tvArchiveDuration = "tv_archive_duration"
        }
    }

    struct RawVODStream: Codable {
        let name: String
        let streamId: Int
        let streamIcon: String?
        let rating5based: Double?
        let categoryId: String?
        let containerExtension: String?

        enum CodingKeys: String, CodingKey {
            case name
            case streamId = "stream_id"
            case streamIcon = "stream_icon"
            case rating5based = "rating_5based"
            case categoryId = "category_id"
            case containerExtension = "container_extension"
        }
    }

    struct RawSeries: Codable {
        let name: String
        let seriesId: Int
        let cover: String?
        let plot: String?
        let releaseDate: String?
        let rating5based: Double?
        let categoryId: String?

        enum CodingKeys: String, CodingKey {
            case name, cover, plot
            case seriesId = "series_id"
            case releaseDate = "releaseDate"
            case rating5based = "rating_5based"
            case categoryId = "category_id"
        }
    }

    struct SeriesInfoResponse: Codable {
        let episodes: [String: [RawEpisode]]?
    }

    struct RawEpisode: Codable {
        let id: String
        let episodeNum: Int?
        let title: String?
        let containerExtension: String?
        let info: RawEpisodeInfo?

        enum CodingKeys: String, CodingKey {
            case id, title, info
            case episodeNum = "episode_num"
            case containerExtension = "container_extension"
        }
    }

    struct RawEpisodeInfo: Codable {
        let plot: String?
        let movieImage: String?
        let durationSecs: Int?

        enum CodingKeys: String, CodingKey {
            case plot
            case movieImage = "movie_image"
            case durationSecs = "duration_secs"
        }
    }
}
