import Foundation

/// A single live TV channel parsed from M3U/M3U8, Xtream Codes, or direct input.
struct Channel: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var playlistID: UUID
    var name: String
    var groupTitle: String
    var streamURL: URL
    var logoURL: URL?
    var tvgID: String?
    var tvgName: String?
    var channelNumber: Int?
    var catchupType: String?
    var catchupDays: Int?
    var catchupSource: String?
    var httpHeaders: [String: String]
    var userAgent: String?
    var referrer: String?
    var isAdult: Bool
    var isDemo: Bool

    init(
        id: String? = nil,
        playlistID: UUID,
        name: String,
        groupTitle: String = "Uncategorized",
        streamURL: URL,
        logoURL: URL? = nil,
        tvgID: String? = nil,
        tvgName: String? = nil,
        channelNumber: Int? = nil,
        catchupType: String? = nil,
        catchupDays: Int? = nil,
        catchupSource: String? = nil,
        httpHeaders: [String: String] = [:],
        userAgent: String? = nil,
        referrer: String? = nil,
        isAdult: Bool = false,
        isDemo: Bool = false
    ) {
        self.playlistID = playlistID
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanGroup = groupTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        self.groupTitle = cleanGroup.isEmpty ? "Uncategorized" : cleanGroup
        self.streamURL = streamURL
        self.logoURL = logoURL
        self.tvgID = tvgID?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.tvgName = tvgName?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.channelNumber = channelNumber
        self.catchupType = catchupType?.nilIfEmpty
        self.catchupDays = catchupDays
        self.catchupSource = catchupSource?.nilIfEmpty
        self.httpHeaders = httpHeaders
        self.userAgent = userAgent?.nilIfEmpty
        self.referrer = referrer?.nilIfEmpty
        self.isAdult = isAdult || Self.detectAdult(group: self.groupTitle, name: self.name)
        self.isDemo = isDemo
        self.id = id ?? "\(playlistID.uuidString)::\(self.tvgID ?? self.name)::\(streamURL.absoluteString)"
    }

    var effectiveHeaders: [String: String] {
        var headers = httpHeaders
        if let ua = userAgent, !ua.isEmpty, headers["User-Agent"] == nil {
            headers["User-Agent"] = ua
        }
        if let ref = referrer, !ref.isEmpty, headers["Referer"] == nil {
            headers["Referer"] = ref
        }
        return headers
    }

    var isLikelyHLS: Bool {
        let lower = streamURL.absoluteString.lowercased()
        return lower.contains(".m3u8") || lower.contains("format=m3u8") || lower.contains("output=m3u8")
    }

    var isRawTransportStream: Bool {
        let lower = streamURL.path.lowercased()
        return lower.hasSuffix(".ts") || lower.hasSuffix(".mkv") || lower.hasSuffix(".avi") || lower.hasSuffix(".flv")
    }

    var supportsCatchup: Bool {
        guard let days = catchupDays, days > 0 else { return false }
        return catchupSource != nil || catchupType != nil
    }

    var monogram: String {
        let words = name.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        if words.count >= 2 {
            return String(words[0].prefix(1) + words[1].prefix(1)).uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }

    static func detectAdult(group: String, name: String) -> Bool {
        let combined = "\(group) \(name)".lowercased()
        let keywords = ["adult", "xxx", "18+", "nsfw", "erotica", "porn", "for adults"]
        return keywords.contains { combined.contains($0) }
    }
}

struct WatchHistoryEntry: Identifiable, Codable, Hashable, Sendable {
    var id: String { channelID }
    var channelID: String
    var channelName: String
    var groupTitle: String
    var watchedAt: Date
    var resumeSeconds: Double?
    var durationSeconds: Double?
}

extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var normalizedForMatching: String {
        lowercased()
            .replacingOccurrences(of: " hd", with: "")
            .replacingOccurrences(of: " fhd", with: "")
            .replacingOccurrences(of: " uhd", with: "")
            .replacingOccurrences(of: " 4k", with: "")
            .replacingOccurrences(of: " sd", with: "")
            .filter { $0.isLetter || $0.isNumber }
    }
}
