import XCTest
@testable import EditionsCore

/// The story format the engine writes, read forgivingly. Made-up text only: no adn.com stories are kept
/// in this repository.
final class StoryTests: XCTestCase {
    let json = """
    [
      [
        {"id": "a", "kicker": "Anchorage", "title": "First", "dek": "Summary", "byline": "A. Writer",
         "link": "https://example.com/a", "mins": 3, "tone": "quiet", "breaks": [4],
         "imgs": [{"src": "https://example.com/a.jpg", "w": 1600, "h": 1067, "kind": "subject",
                   "roi": [0.4, 0.2, 0.6, 0.5], "fill": false, "ax": 0.5, "ay": 0.3, "mx": 0.5, "my": 0.3,
                   "gw": 0, "solo": true, "cap": "A caption.", "credit": "A. Photographer", "at": 0}],
         "paras": [[{"t": "Plain, ", "href": "", "b": false, "i": false},
                    {"t": "a link", "href": "https://example.com/b", "b": false, "i": true}],
                   [{"t": "A subhead", "href": "", "b": true, "i": false, "sub": true}]],
         "author": {"label": "About the author", "people": [{"name": "A. Writer", "bio": "Writes.", "img": "", "page": "", "org": ""}]},
         "related": {"head": "Keep reading", "items": [{"title": "Earlier", "meta": "Anchorage · Nov. 24",
                     "href": "https://example.com/c", "why": "link", "id": "c"}]}}
      ],
      [ {"id": "b", "title": "Second"} ],
      [ {"id": "c", "title": "Down the hole", "imgs": [{"src": "x", "kind": "something-new"}]} ]
    ]
    """

    func testReadsTheEnginesFormat() throws {
        let feed = try Feed(json: Data(json.utf8))
        XCTAssertEqual(feed.morning.map(\.id), ["a"])
        XCTAssertEqual(feed.moreOfToday.map(\.id), ["b"])
        XCTAssertEqual(feed.rabbitHole.map(\.id), ["c"])
        let a = feed.morning[0]
        XCTAssertTrue(a.isQuiet)
        XCTAssertEqual(a.imgs[0].kind, .subject)
        XCTAssertEqual(a.imgs[0].mainX, 0.5)
        XCTAssertEqual(a.imgs[0].caption, "A caption.")
        XCTAssertEqual(a.paras[0][1].link, "https://example.com/b")
        XCTAssertTrue(a.paras[0][1].italic)
        XCTAssertTrue(a.paras[1][0].subhead)
        XCTAssertEqual(a.author?.people.first?.name, "A. Writer")
        XCTAssertEqual(a.related.items.first?.id, "c")
        XCTAssertEqual(feed.story("c")?.title, "Down the hole")
    }

    func testMissingFieldsTakeDefaults() throws {
        let feed = try Feed(json: Data(json.utf8))
        let b = feed.moreOfToday[0]
        XCTAssertEqual(b.tone, "civic")
        XCTAssertEqual(b.imgs, [])
        XCTAssertNil(b.author)
        XCTAssertEqual(b.related.head, "The Rabbit Hole")
        let photo = feed.rabbitHole[0].imgs[0]
        XCTAssertEqual(photo.kind, .scene, "an unknown kind reads as a scene")
        XCTAssertEqual(photo.width, 1600)
        XCTAssertEqual(photo.roi, [0.15, 0.15, 0.85, 0.85])
    }

    func testRoundTripsThroughJSON() throws {
        let feed = try Feed(json: Data(json.utf8))
        let a = feed.morning[0]
        let back = try JSONDecoder().decode(Story.self, from: JSONEncoder().encode(a))
        XCTAssertEqual(back, a)
    }

    func testEachStoryOnce() throws {
        let one = Story(id: "x", title: "X")
        let feed = Feed(morning: [one], moreOfToday: [one], rabbitHole: [])
        XCTAssertEqual(feed.all.count, 1)
    }
}
