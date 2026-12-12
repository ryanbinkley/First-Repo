import XCTest
@testable import EditionsCore

/// The videos the story service finds in stories (feedback #94), on made-up answers.
final class VideoTests: XCTestCase {
    func testTheStoryServicesAnswer() {
        let json = """
        {"videos": {
          "https://www.adn.com/politics/2026/12/11/made-up-video/": [
            {"title": "A made-up clip", "hls": "https://example.com/v1/master.m3u8",
             "mp4": "https://example.com/v1/file.mp4", "poster": "https://example.com/v1.jpg", "seconds": 355,
             "caption": "Watch above: made up."},
            {"title": "Only http", "hls": "", "mp4": "http://example.com/v2.mp4", "seconds": 10}
          ],
          "https://www.adn.com/politics/2026/12/11/made-up-other/": [{"title": "Nothing to play"}]
        }}
        """
        let found = Video.parse(Data(json.utf8))
        XCTAssertEqual(Array(found.keys), ["https://www.adn.com/politics/2026/12/11/made-up-video/"],
                       "a story with nothing the phone can play is left out")
        let v: Video? = found.values.first?.first
        XCTAssertEqual(found.values.first?.count, 1)
        XCTAssertEqual(v?.url?.absoluteString, "https://example.com/v1/master.m3u8", "the adaptive stream first")
        XCTAssertEqual(v?.length, "5:55")
        XCTAssertEqual(v?.label(alone: true), "Watch the video · 5:55")
        XCTAssertEqual(v?.label(alone: false), "Watch: A made-up clip · 5:55")
        XCTAssertEqual(Video.parse(Data("not json".utf8)), [:])
        XCTAssertEqual(Video.parse(Data("{}".utf8)), [:])
    }

    func testPlayingAndLengths() {
        XCTAssertEqual(Video(mp4: "https://example.com/a.mp4").url?.absoluteString, "https://example.com/a.mp4")
        XCTAssertNil(Video(hls: "http://example.com/a.m3u8").url)
        XCTAssertEqual(Video(seconds: 0).length, "")
        XCTAssertEqual(Video(seconds: 62).length, "1:02")
        XCTAssertEqual(Video(seconds: 3723).length, "1:02:03")
        XCTAssertEqual(Video(seconds: 0).label(alone: true), "Watch the video")
    }

    func testAddressesAsTheServiceWritesThem() {
        XCTAssertEqual(Video.address("https://www.adn.com/politics/2026/12/11/made-up?x=1#top"),
                       "https://www.adn.com/politics/2026/12/11/made-up/")
        XCTAssertEqual(Video.address("https://www.adn.com/politics/2026/12/11/made-up/"),
                       "https://www.adn.com/politics/2026/12/11/made-up/")
    }

    func testTheRequest() throws {
        let c = CDP.Config(url: URL(string: "https://example.supabase.co")!, key: "sb_publishable_test")
        let s = CDP.Session(accessToken: "access", refreshToken: "refresh", expiresAt: Date(timeIntervalSince1970: 0),
                            readerID: "reader")
        let r = CDP.videos(c, s, addresses: ["https://www.adn.com/politics/2026/12/11/made-up-video/"])
        XCTAssertEqual(r.httpMethod, "POST")
        XCTAssertEqual(r.url?.absoluteString, "https://example.supabase.co/functions/v1/story")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Authorization"), "Bearer access")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(r.httpBody)) as? [String: [String]])
        XCTAssertEqual(body, ["videos": ["https://www.adn.com/politics/2026/12/11/made-up-video/"]])
    }
}
