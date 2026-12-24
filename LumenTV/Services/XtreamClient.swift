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

struct XtreamClient: Sendable {
    let serverBaseURL: URL
    let username: String
    let password: String
    var outputFormat: String = "m3u8"
    var userAgent: String = "LumenTV/1.0"

    init(serverURLString: String, username: String, password: String, outputFormat: String = "m3u8") throws {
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

    func sync(playlistID: UUID) async throws -> XtreamSyncResult {
        // 1. Validate credentials & get account info
        guard let authURL = apiURL() else { throw XtreamError.invalidServerURL }
        let authData = try await fetchData(from: authURL)
        let authResponse = try JSONDecoder().decode(AuthResponse.self, from: authData)
        guard authResponse.userInfo.auth == 1 else {
            throw XtreamError.authenticationFailed
        }

        let preferredExt: String = {
            if let formats = authResponse.userInfo.allowedOutputFormats, formats.contains("m3u8") {
                return "m3u8"
            }
            return authResponse.userInfo.allowedOutputFormats?.first ?? outputFormat
        }()

        let expDate: Date? = authResponse.userInfo.expDate.flatMap { Double($0) }.map { Date(timeIntervalSince1970: $0) }
        let account = XtreamAccountInfo(
            serverURL: serverBaseURL.absoluteString,
            username: username,
            status: authResponse.userInfo.status,
            expDate: expDate,
            isTrial: authResponse.userInfo.isTrial == "1",
            activeConnections: Int(authResponse.userInfo.activeCons ?? "0") ?? 0,
            maxConnections: Int(authResponse.userInfo.maxConnections ?? "1") ?? 1,
            allowedOutputFormats: authResponse.userInfo.allowedOutputFormats ?? [preferredExt],
            timezone: authResponse.serverInfo?.timezone
        )

        // 2. Fetch live categories & streams concurrently
        async let liveCatsData = fetchOptional(action: "get_live_categories")
        async let liveStreamsData = fetchOptional(action: "get_live_streams")
        async let vodCatsData = fetchOptional(action: "get_vod_categories")
        async let vodStreamsData = fetchOptional(action: "get_vod_streams")

        let (lcData, lsData, vcData, vsData) = await (liveCatsData, liveStreamsData, vodCatsData, vodStreamsData)

        let liveCategories = Self.decodeCategories(lcData)
        let vodCategories = Self.decodeCategories(vcData)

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
            vodItems = rawVOD.compactMap { item -> VODItem? in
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
            }
        }

        return XtreamSyncResult(
            accountInfo: account,
            channels: channels,
            vodItems: vodItems,
            epgURL: xmltvURL
        )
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
}
