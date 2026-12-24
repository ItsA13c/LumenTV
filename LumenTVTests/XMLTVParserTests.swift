import XCTest
@testable import LumenTV

final class XMLTVParserTests: XCTestCase {
    func testParsesXMLTVScheduleAndProgress() throws {
        let now = Date()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMddHHmmss +0000"

        let start1 = formatter.string(from: now.addingTimeInterval(-1800))
        let stop1 = formatter.string(from: now.addingTimeInterval(1800))
        let start2 = formatter.string(from: now.addingTimeInterval(1800))
        let stop2 = formatter.string(from: now.addingTimeInterval(5400))

        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <tv>
          <channel id="lumen.1">
            <display-name>Lumen One</display-name>
          </channel>
          <programme start="\(start1)" stop="\(stop1)" channel="lumen.1">
            <title>Live Evening News</title>
            <desc>Top stories from around the globe.</desc>
            <category>News</category>
            <rating><value>TV-PG</value></rating>
          </programme>
          <programme start="\(start2)" stop="\(stop2)" channel="lumen.1">
            <title>Deep Space Doc</title>
            <episode-num>S1E4</episode-num>
          </programme>
        </tv>
        """

        let result = try XMLTVParser.parse(data: Data(xml.utf8))
        XCTAssertEqual(result.channelDisplayNames["lumen.1"], "Lumen One")
        let progs = result.programsByChannel["lumen.1"]
        XCTAssertEqual(progs?.count, 2)

        let first = try XCTUnwrap(progs?.first)
        XCTAssertEqual(first.title, "Live Evening News")
        XCTAssertEqual(first.rating, "TV-PG")
        XCTAssertTrue(first.isLive(at: now))
        XCTAssertGreaterThan(first.progress(at: now), 0.3)
        XCTAssertLessThan(first.progress(at: now), 0.7)
    }

    func testParsesXMLTVDateFormats() {
        XCTAssertNotNil(XMLTVParser.parseXMLTVDate("20261224180000 +0000"))
        XCTAssertNotNil(XMLTVParser.parseXMLTVDate("20261224180000 -0500"))
        XCTAssertNotNil(XMLTVParser.parseXMLTVDate("202612241800"))
        XCTAssertNil(XMLTVParser.parseXMLTVDate("bad"))
    }
}
