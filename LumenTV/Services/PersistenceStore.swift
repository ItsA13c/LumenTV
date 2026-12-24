import Foundation

struct PersistedState: Codable, Sendable {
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
}

final class PersistenceStore: @unchecked Sendable {
    let baseURL: URL
    private let stateFileURL: URL
    private let queue = DispatchQueue(label: "cc.itsa13c.LumenTV.persistence", qos: .utility)

    init(directory: URL? = nil) {
        let dir = directory ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LumenTV", isDirectory: true)
        self.baseURL = dir
        self.stateFileURL = dir.appendingPathComponent("state.json")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    func load() -> PersistedState {
        guard let data = try? Data(contentsOf: stateFileURL) else {
            return PersistedState()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(PersistedState.self, from: data)) ?? PersistedState()
    }

    func save(_ state: PersistedState) {
        let url = stateFileURL
        queue.async {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            guard let data = try? encoder.encode(state) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }

    func saveSync(_ state: PersistedState) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(state)
        try data.write(to: stateFileURL, options: .atomic)
    }

    func clearAll() {
        try? FileManager.default.removeItem(at: stateFileURL)
    }

    var stateSizeBytes: Int64 {
        let attrs = try? FileManager.default.attributesOfItem(atPath: stateFileURL.path)
        return (attrs?[.size] as? Int64) ?? 0
    }
}
