import XCTest
@testable import EditionsCore

/// Feedback #41 and #42, on made-up pages and stories: a story the feed gives no photo takes its lead art from
/// its page on adn.com, or stays out of the editions; a card with no subhead shows the story's first sentence.
final class LeadArtTests: XCTestCase {
    static func page(_ promo: String) -> String {
        #"<html><body><script>window.Fusion=window.Fusion||{};Fusion.globalContent={"_id":"X","promo_items":"#
            + promo + #"};Fusion.globalContentConfig={"source":"example"};</script></body></html>"#
    }

    static let photoPage = page(#"{"basic":{"type":"image","url":"https://images.example.com/made-up-truck.jpg","width":2700,"height":"1800","caption":"A made-up patrol truck on a made-up road. (Pat Example / Example News)","credits":{"by":[{"byline":"Pat Example / Example News"}]}}}"#)

    func testTheLeadPhotoIsRead() throws {
        let art = try XCTUnwrap(LeadArt.found(html: Self.photoPage))
        XCTAssertEqual(art.src, "https://images.example.com/made-up-truck.jpg")
        XCTAssertEqual(art.width, 2700)
        XCTAssertEqual(art.height, 1800)
        XCTAssertEqual(art.caption, "A made-up patrol truck on a made-up road.")
        XCTAssertEqual(art.credit, "Pat Example / Example News")
        // No credit in the caption: the byline's.
        let plain = Self.page(#"{"basic":{"type":"image","url":"https://images.example.com/a.jpg","caption":"A made-up scene.","credits":{"by":[{"name":"Lee Sample"}]}}}"#)
        XCTAssertEqual(LeadArt.found(html: plain)?.credit, "Lee Sample")
    }

    func testNoLeadPhotoIsNone() {
        XCTAssertNil(LeadArt.found(html: Self.page(#"{"basic":{"type":"video","url":"https://video.example.com/a.mp4"}}"#)))
        XCTAssertNil(LeadArt.found(html: Self.page("{}")))
        XCTAssertNil(LeadArt.found(html: "<html><body>Nothing here.</body></html>"))
    }

    func testAStoryTakesItsLeadArtAsItsPhoto() throws {
        let paras: [[Run]] = (0..<8).map { [Run("Made-up paragraph \($0).")] }
        let story = Story(id: "https://www.adn.com/alaska-news/2026/12/04/made-up-crash/", title: "A made-up crash",
                          link: "https://www.adn.com/alaska-news/2026/12/04/made-up-crash/", paras: paras)
        XCTAssertEqual(LeadArt.wanted([story]).map(\.id), [story.id])
        let art = try XCTUnwrap(LeadArt.found(html: Self.photoPage))
        let s = LeadArt.adding(art, to: story)
        XCTAssertEqual(s.imgs.map(\.src), [art.src])
        XCTAssertEqual(s.imgs[0].caption, art.caption)
        XCTAssertEqual(s.breaks, ADNFeed.breaks([0], paras.count))
        XCTAssertEqual(LeadArt.wanted([s]), [])
        // With its lead art it can lead an edition; without, it's only where The Rabbit Hole can open it.
        XCTAssertEqual(ADNFeed.feed(from: [s]).morning.map(\.id), [story.id])
        let none = ADNFeed.feed(from: [story])
        XCTAssertEqual(none.morning, [])
        XCTAssertEqual(none.moreOfToday, [])
        XCTAssertEqual(none.rabbitHole.map(\.id), [story.id])
    }

    func testACardWithoutASubheadShowsTheFirstSentence() {
        let paras: [[Run]] = [
            [Run("A made-up subhead", subhead: true)],
            [Run("WASHINGTON (AP) — Made-up senators said Tuesday that the U.S. Senate would vote Dec. 9 on a "),
             Run("made-up bill", link: "https://example.com"), Run(". They didn't say more.")],
        ]
        var story = Story(id: "a", title: "A made-up wire story", paras: paras)
        XCTAssertEqual(story.cardDek, "Made-up senators said Tuesday that the U.S. Senate would vote Dec. 9 on a made-up bill.")
        story.dek = "A made-up subhead from the paper."
        XCTAssertEqual(story.cardDek, "A made-up subhead from the paper.")
    }

    /// Feedback #106: a scoreboard's first "sentence" is a day's name, which leaves the card nearly empty; the
    /// card shows its opening lines instead. A long first sentence is still all a card shows.
    func testACardWithAShortFirstSentenceShowsMoreOfTheOpening() {
        let paras: [[Run]] = [
            [Run("Friday")],
            [Run("Made-up boys hockey", subhead: true)],
            [Run("North 4, South 2")],
            [Run("East 3, West 3 (OT)")],
            [Run("Made-up girls basketball: Hilltop 51, Lakeside 47")],
        ]
        let story = Story(id: "b", title: "A made-up scoreboard", paras: paras)
        XCTAssertEqual(story.cardDek,
                       "Friday\nNorth 4, South 2\nEast 3, West 3 (OT)\nMade-up girls basketball: Hilltop 51, Lakeside 47")
        // Cut at a word, past the limit.
        let cut = Lede.opening(paras, limit: 50)
        XCTAssertEqual(cut, "Friday\nNorth 4, South 2\nEast 3, West 3 (OT)")
        XCTAssertEqual(Lede.opening(paras, limit: 80),
                       "Friday\nNorth 4, South 2\nEast 3, West 3 (OT)\nMade-up girls basketball: Hilltop…")
    }

    func testDatelinesAndSentenceEnds() {
        XCTAssertEqual(Lede.withoutDateline("JUNEAU, Alaska (AP) — A made-up bill passed."), "A made-up bill passed.")
        XCTAssertEqual(Lede.withoutDateline("ANCHORAGE — A made-up meeting ran late."), "A made-up meeting ran late.")
        XCTAssertEqual(Lede.withoutDateline("A Kenai man — a made-up one — spoke."), "A Kenai man — a made-up one — spoke.")
        XCTAssertEqual(Lede.firstSentence([[Run("Sen. Pat Example asked, “Why now?” Others agreed.")]]),
                       "Sen. Pat Example asked, “Why now?”")
        XCTAssertEqual(Lede.firstSentence([[Run("J. Example spoke at 3 p.m. Monday. Then she left.")]]),
                       "J. Example spoke at 3 p.m. Monday.")
        let long = Lede.firstSentence([[Run(String(repeating: "made-up words ", count: 40) + "end.")]], limit: 60)
        XCTAssertTrue(long.hasSuffix("…"))
        XCTAssertLessThanOrEqual(long.count, 61)
        XCTAssertEqual(Lede.firstSentence([]), "")
    }
}
