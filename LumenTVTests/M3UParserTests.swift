import XCTest
@testable import LumenTV

final class M3UParserTests: XCTestCase {
    func testParsesFullExtInfAttributesAndEPGHeader() {
        let m3u = """
        #EXTM3U url-tvg="https://epg.example.com/guide.xml.gz" refresh="12"
        #EXTINF:-1 tvg-id="cnn.us" tvg-name="CNN HD" tvg-logo="https://img.example.com/cnn.png" group-title="News, World" tvg-chno="42" catchup="default" catchup-days="7",CNN International
        #EXTVLCOPT:http-user-agent=CustomUA/2.0
        #EXTVLCOPT:http-referrer=https://example.com
        https://stream.example.com/live/cnn.m3u8
        #EXTINF:-1,Plain Stream
        #EXTGRP:Sports
        https://stream.example.com/sports.m3u8|User-Agent=PipeUA%201.0&Referer=https%3A%2F%2Fsports.example.com
        """

        let pid = UUID()
        let result = M3UParser.parse(content: m3u, playlistID: pid)

        XCTAssertEqual(result.epgURLs.count, 1)
        XCTAssertEqual(result.epgURLs.first?.absoluteString, "https://epg.example.com/guide.xml.gz")
        XCTAssertEqual(result.refreshHours, 12)
        XCTAssertEqual(result.channels.count, 2)

        let first = result.channels[0]
        XCTAssertEqual(first.name, "CNN International")
        XCTAssertEqual(first.tvgID, "cnn.us")
        XCTAssertEqual(first.groupTitle, "News, World")
        XCTAssertEqual(first.channelNumber, 42)
        XCTAssertEqual(first.catchupDays, 7)
        XCTAssertEqual(first.userAgent, "CustomUA/2.0")
        XCTAssertEqual(first.referrer, "https://example.com")
        XCTAssertTrue(first.supportsCatchup)
        XCTAssertTrue(first.isLikelyHLS)

        let second = result.channels[1]
        XCTAssertEqual(second.name, "Plain Stream")
        XCTAssertEqual(second.groupTitle, "Sports")
        XCTAssertEqual(second.streamURL.absoluteString, "https://stream.example.com/sports.m3u8")
        XCTAssertEqual(second.effectiveHeaders["User-Agent"], "PipeUA 1.0")
        XCTAssertEqual(second.effectiveHeaders["Referer"], "https://sports.example.com")
    }

    func testDetectsAdultContent() {
        let m3u = """
        #EXTM3U
        #EXTINF:-1 group-title="Adult 18+",Late Night
        https://stream.example.com/late.m3u8
        """
        let result = M3UParser.parse(content: m3u, playlistID: UUID())
        XCTAssertEqual(result.channels.count, 1)
        XCTAssertTrue(result.channels[0].isAdult)
    }

    func testIgnoresInvalidURLsAndHandlesLargePlaylist() {
        var lines = ["#EXTM3U"]
        for i in 1...1000 {
            lines.append("#EXTINF:-1 tvg-id=\"ch\(i)\" group-title=\"Group \(i % 10)\",Channel \(i)")
            lines.append("https://stream.example.com/ch\(i).m3u8")
        }
        lines.append("#EXTINF:-1,Bad Entry")
        lines.append("not-a-valid-url")
        let result = M3UParser.parse(content: lines.joined(separator: "\n"), playlistID: UUID())
        XCTAssertEqual(result.channels.count, 1000)
    }
}
