import XCTest
@testable import LumenTV

final class StoreAndSecurityTests: XCTestCase {
    func testPersistenceRoundTrip() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let store = PersistenceStore(directory: tmp)
        let ch = SampleData.buildDemoChannels().first!
        var state = PersistedState()
        state.playlists = [SampleData.buildDemoPlaylist()]
        state.channels = [ch]
        state.favoriteIDs = [ch.id]
        state.hiddenGroups = ["Adult"]
        state.recentSearches = ["News"]

        try store.saveSync(state)
        let loaded = store.load()

        XCTAssertEqual(loaded.playlists.count, 1)
        XCTAssertEqual(loaded.channels.count, 1)
        XCTAssertEqual(loaded.favoriteIDs, [ch.id])
        XCTAssertEqual(loaded.hiddenGroups, ["Adult"])
        XCTAssertEqual(loaded.recentSearches, ["News"])
    }

    func testParentalPINHashing() {
        let suite = "cc.itsa13c.LumenTV.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertFalse(ParentalControl.hasPIN(defaults: defaults))
        ParentalControl.setPIN("4829", defaults: defaults)
        XCTAssertTrue(ParentalControl.hasPIN(defaults: defaults))
        XCTAssertTrue(ParentalControl.verify(pin: "4829", defaults: defaults))
        XCTAssertFalse(ParentalControl.verify(pin: "0000", defaults: defaults))
    }

    func testExternalPlayerDeepLinks() {
        let url = URL(string: "https://stream.example.com/live/channel.m3u8")!
        XCTAssertTrue(ExternalPlayer.vlc.buildURL(for: url, title: "Test")?.scheme == "vlc-x-callback")
        XCTAssertTrue(ExternalPlayer.infuse.buildURL(for: url, title: "Test")?.scheme == "infuse")
        XCTAssertTrue(ExternalPlayer.outplayer.buildURL(for: url, title: "Test")?.scheme == "outplayer")
        XCTAssertTrue(ExternalPlayer.vidHub.buildURL(for: url, title: "Test")?.scheme == "open-vidhub")
    }
}
