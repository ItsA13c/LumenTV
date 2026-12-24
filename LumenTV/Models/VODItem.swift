import Foundation

enum VODKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case movie = "Movie"
    case series = "Series"

    var id: String { rawValue }
}

struct VODItem: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var playlistID: UUID
    var kind: VODKind
    var title: String
    var groupTitle: String
    var streamURL: URL
    var posterURL: URL?
    var plot: String?
    var year: String?
    var rating: Double?
    var durationMinutes: Int?
    var containerExtension: String?
    var seasonNumber: Int?
    var episodeNumber: Int?
    var seriesTitle: String?
}
