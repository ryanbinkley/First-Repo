import XCTest
@testable import EditionsCore

/// The Rabbit Hole's headlines and the line saying what it is, and the story's text cards.
final class RabbitHoleTests: XCTestCase {
    func testALinkedStorysOwnHeadlineReplacesTheOneFromItsAddress() {
        let related = Related(items: [
            .init(title: "Made up mayor pat example resigns", meta: "Politics",
                  href: "https://www.adn.com/politics/2026/12/01/made-up-mayor-pat-example-resigns/", why: "link"),
            .init(title: "From the feed", href: "https://www.adn.com/politics/2026/12/02/from-the-feed/", why: "topic", id: "feed"),
            .init(title: "Not come yet", href: "https://www.adn.com/politics/2026/12/03/not-come-yet/", why: "link"),
        ])
        let come = Story(id: "come", title: "Made-up mayor Pat Example resigns",
                         link: "https://www.adn.com/politics/2026/12/01/made-up-mayor-pat-example-resigns/")
        let out = related.with { $0 == "https://www.adn.com/politics/2026/12/01/made-up-mayor-pat-example-resigns" ? come : nil }
        XCTAssertEqual(out.items.map(\.title), ["Made-up mayor Pat Example resigns", "From the feed", "Not come yet"])
        XCTAssertEqual(out.items.map(\.id), ["come", "feed", ""], "it opens in the app")
        XCTAssertEqual(out.items[0].meta, "Politics")
    }

    func testItSaysWhatItIs() {
        func reason(_ why: [String], head: String = "Keep reading") -> String {
            Related(head: head, items: why.map { .init(title: "A", why: $0) }).reason
        }
        XCTAssertEqual(reason(["link"]), "More on this story: earlier coverage it links to")
        XCTAssertEqual(reason(["topic", "topic"]), "More on this story: recent coverage of the topic")
        XCTAssertEqual(reason(["link", "topic"]), "More on this story: its links, and recent coverage")
        XCTAssertEqual(reason(["section"], head: "Nothing more on this lately. The latest in Alaska"),
                       "Nothing more on this lately. The latest in Alaska")
        XCTAssertEqual(reason([]), "Stories to read next")
    }

    func testTheTextGoesStraightOnPastAPhotoWithNoBreak() {
        let p: [[[Run]]] = (0..<4).map { [[Run("Passage \($0)")], [Run("and more")]] }
        XCTAssertEqual(TextCard.cards(p) { _ in false }.map(\.passages), [0...0, 1...1, 2...2, 3...3])
        let cards = TextCard.cards(p) { $0 == 0 || $0 == 2 }
        XCTAssertEqual(cards.map(\.passages), [0...1, 2...3])
        XCTAssertEqual(cards[0].paragraphs, p[0] + p[1])
        XCTAssertEqual(TextCard.cards(p) { _ in true }.map(\.passages), [0...3])
        XCTAssertEqual(TextCard.cards([]) { _ in true }, [])
    }
}
