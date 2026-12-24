import Foundation

struct EPGProgram: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var channelKey: String
    var title: String
    var subtitle: String?
    var descriptionText: String?
    var category: String?
    var episodeNum: String?
    var iconURL: URL?
    var start: Date
    var stop: Date
    var rating: String?

    init(
        id: String? = nil,
        channelKey: String,
        title: String,
        subtitle: String? = nil,
        descriptionText: String? = nil,
        category: String? = nil,
        episodeNum: String? = nil,
        iconURL: URL? = nil,
        start: Date,
        stop: Date,
        rating: String? = nil
    ) {
        self.channelKey = channelKey
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.subtitle = subtitle?.nilIfEmpty
        self.descriptionText = descriptionText?.nilIfEmpty
        self.category = category?.nilIfEmpty
        self.episodeNum = episodeNum?.nilIfEmpty
        self.iconURL = iconURL
        self.start = start
        self.stop = stop
        self.rating = rating?.nilIfEmpty
        self.id = id ?? "\(channelKey)::\(Int(start.timeIntervalSince1970))::\(self.title)"
    }

    var duration: TimeInterval {
        max(0, stop.timeIntervalSince(start))
    }

    func isLive(at date: Date = Date()) -> Bool {
        start <= date && date < stop
    }

    func progress(at date: Date = Date()) -> Double {
        guard duration > 0 else { return 0 }
        let elapsed = date.timeIntervalSince(start)
        return min(1.0, max(0.0, elapsed / duration))
    }

    func minutesRemaining(at date: Date = Date()) -> Int {
        max(0, Int(ceil(stop.timeIntervalSince(date) / 60.0)))
    }

    var timeRangeText: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return "\(formatter.string(from: start)) – \(formatter.string(from: stop))"
    }
}

struct ProgramReminder: Identifiable, Codable, Hashable, Sendable {
    var id: String { programID }
    var programID: String
    var channelID: String
    var channelName: String
    var programTitle: String
    var startDate: Date
    var leadMinutes: Int
}
