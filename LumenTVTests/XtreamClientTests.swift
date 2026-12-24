import XCTest
@testable import LumenTV

final class XtreamClientTests: XCTestCase {
    func testBuildsValidURLs() throws {
        let client = try XtreamClient(serverURLString: "example.com:8080/", username: "alice", password: "secret")
        XCTAssertEqual(client.serverBaseURL.absoluteString, "http://example.com:8080")
        XCTAssertEqual(client.liveStreamURL(streamID: 123)?.absoluteString, "http://example.com:8080/live/alice/secret/123.m3u8")
        XCTAssertEqual(client.vodStreamURL(streamID: 99, ext: "mp4")?.absoluteString, "http://example.com:8080/movie/alice/secret/99.mp4")
        XCTAssertTrue(client.xmltvURL?.absoluteString.contains("xmltv.php") == true)
        XCTAssertTrue(client.apiURL(action: "get_live_streams")?.absoluteString.contains("action=get_live_streams") == true)
    }

    func testDecodesAuthResponse() throws {
        let json = """
        {
          "user_info": {
            "auth": 1,
            "status": "Active",
            "exp_date": "1893456000",
            "is_trial": "0",
            "active_cons": "1",
            "max_connections": "3",
            "allowed_output_formats": ["m3u8", "ts"]
          },
          "server_info": { "timezone": "UTC" }
        }
        """
        let decoded = try JSONDecoder().decode(XtreamClient.AuthResponse.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.userInfo.auth, 1)
        XCTAssertEqual(decoded.userInfo.status, "Active")
        XCTAssertEqual(decoded.userInfo.allowedOutputFormats, ["m3u8", "ts"])
    }
}
