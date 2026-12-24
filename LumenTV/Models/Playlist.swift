import Foundation

enum PlaylistSourceType: String, Codable, CaseIterable, Identifiable, Sendable {
    case m3uURL = "M3U URL"
    case m3uFile = "Local File"
    case m3uText = "Raw M3U"
    case xtream = "Xtream Codes"
    case demo = "Demo Pack"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .m3uURL: return "link.badge.plus"
        case .m3uFile: return "doc.text"
        case .m3uText: return "text.alignleft"
        case .xtream: return "server.rack"
        case .demo: return "sparkles.tv"
        }
    }
}

struct XtreamAccountInfo: Codable, Hashable, Sendable {
    var serverURL: String
    var username: String
    var status: String?
    var expDate: Date?
    var isTrial: Bool
    var activeConnections: Int
    var maxConnections: Int
    var allowedOutputFormats: [String]
    var timezone: String?

    var isActive: Bool {
        (status ?? "").lowercased() == "active"
    }

    var formattedExpiry: String {
        guard let expDate else { return "Unlimited" }
        return expDate.formatted(date: .abbreviated, time: .omitted)
    }
}

struct Playlist: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var sourceType: PlaylistSourceType
    var urlString: String?
    var epgURLString: String?
    var xtreamInfo: XtreamAccountInfo?
    var isEnabled: Bool
    var channelCount: Int
    var vodCount: Int
    var groupCount: Int
    var lastUpdated: Date?
    var lastError: String?
    var customUserAgent: String?
    var autoRefreshHours: Int?

    init(
        id: UUID = UUID(),
        name: String,
        sourceType: PlaylistSourceType,
        urlString: String? = nil,
        epgURLString: String? = nil,
        xtreamInfo: XtreamAccountInfo? = nil,
        isEnabled: Bool = true,
        channelCount: Int = 0,
        vodCount: Int = 0,
        groupCount: Int = 0,
        lastUpdated: Date? = nil,
        lastError: String? = nil,
        customUserAgent: String? = nil,
        autoRefreshHours: Int? = 24
    ) {
        self.id = id
        self.name = name
        self.sourceType = sourceType
        self.urlString = urlString
        self.epgURLString = epgURLString
        self.xtreamInfo = xtreamInfo
        self.isEnabled = isEnabled
        self.channelCount = channelCount
        self.vodCount = vodCount
        self.groupCount = groupCount
        self.lastUpdated = lastUpdated
        self.lastError = lastError
        self.customUserAgent = customUserAgent
        self.autoRefreshHours = autoRefreshHours
    }
}
