import XCTest
@testable import EditionsCore

/// The edition rules (the owner, rounds 16, 23 and 25, and Dec. 6, 2026), on made-up stories.
final class ReaderTests: XCTestCase {
    let stories = (1...20).map { Story(id: "s\($0)", title: "Story \($0)") }
    var fresh: [Story] { Array(stories[8...]) }

    func ids(_ list: [Story]) -> [String] { list.map(\.id) }

    func testSavedStoriesHaveTheirTurnInTheNextEditionOnce() {
        var r = Reader()
        r.toggleSave("s3")
        r.toggleSave("s1")
        var next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(ids(next.saved), ["s3", "s1"], "in the order they were saved")
        XCTAssertEqual(next.list.count, Reader.editionSize)
        XCTAssertEqual(ids(next.list), ["s9", "s10", "s11", "s3", "s1", "s12", "s13", "s14"],
                       "after the homepage's top three")
        XCTAssertEqual(ids(next.fresh), ["s9", "s10", "s11", "s12", "s13", "s14"])
        r.begin(saved: next.saved, fresh: next.fresh)
        // They've had their turn: the next edition is all new stories, starting after the ones shown.
        next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(ids(next.saved), [])
        XCTAssertEqual(ids(next.fresh), ["s15", "s16", "s17", "s18", "s19", "s20"])
        // Still in the Saved Edition, newest first.
        XCTAssertEqual(ids(r.savedEdition(from: stories)), ["s1", "s3"])
    }

    func testEachStoryCarriesWhyItsInTheEdition() {
        var r = Reader()
        r.toggleSave("s3")
        r.toggleSave("s1")
        let next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(next.why.count, next.list.count)
        XCTAssertEqual(next.why, [Why(.top, rank: 1), Why(.top, rank: 2), Why(.top, rank: 3), Why(.saved), Why(.saved),
                                  Why(.feed, rank: 4), Why(.feed, rank: 5), Why(.feed, rank: 6)])
        XCTAssertEqual(next.why[0].details, ["rule": .text("top"), "rank": .number(1)])
        XCTAssertEqual(next.why[3].details, ["rule": .text("saved")])
        XCTAssertEqual(next.why[1].line, "top story 2 on the homepage, not read yet")
        // More of today: no top stories, so the rest are in the feed's order.
        XCTAssertEqual(Reader().nextEdition(all: stories, fresh: fresh, top: 0).why.first, Why(.feed, rank: 1))
    }

    func testTheHomepagesTopThreeUnreadStoriesLeadEveryEdition() {
        var r = Reader()
        r.toggleSave("s2")
        r.markRead("s9")   // read already: the next one up takes its place
        let next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(ids(Array(next.list.prefix(4))), ["s10", "s11", "s12", "s2"])
        // A saved story that's one of the top three is there once, and has had its turn.
        var q = Reader()
        q.toggleSave("s10")
        let other = q.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(ids(other.list), ["s9", "s10", "s11", "s12", "s13", "s14", "s15", "s16"])
        XCTAssertEqual(ids(other.saved), ["s10"])
        q.begin(saved: other.saved, fresh: other.fresh)
        XCTAssertEqual(ids(q.carry(from: stories)), [])
        // More of today has no top three: saved stories still come first there.
        var m = Reader()
        m.toggleSave("s1")
        XCTAssertEqual(ids(Array(m.nextEdition(all: stories, fresh: fresh, top: 0).list.prefix(2))), ["s1", "s9"])
    }

    func testAReadStoryIsntPutInAnEditionAgain() {
        var r = Reader()
        for k in [9, 11, 12] { r.markRead("s\(k)") }
        let next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(ids(next.list), ["s10", "s13", "s14", "s15", "s16", "s17", "s18", "s19"])
    }

    /// #74: a story skimmed to its end didn't count as read, and came back the next day. One the reader has been
    /// to the end of isn't put in an edition again; saved, it stays in the Saved Edition until it's read.
    func testAStoryReadToItsEndIsntPutInAnEditionAgain() {
        var r = Reader()
        r.toggleSave("s12")
        XCTAssertTrue(r.markFinished("s9"))
        XCTAssertFalse(r.markFinished("s9"), "once")
        r.markFinished("s12")
        let next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertFalse(ids(next.list).contains("s9"))
        XCTAssertEqual(ids(next.list), ["s10", "s11", "s13", "s12", "s14", "s15", "s16", "s17"],
                       "the saved one still has its turn")
        XCTAssertEqual(ids(r.savedEdition(from: stories)), ["s12"])
        XCTAssertFalse(r.isRead("s9"))
    }

    /// A reader kept on the phone before `finished` was added still reads.
    func testAReaderSavedBeforeFinishedStillReads() throws {
        let old = #"{"saved":{"s1":1},"clipped":{},"led":[],"read":["s3"],"shown":["s9"],"seq":1}"#
        let r = try JSONDecoder().decode(Reader.self, from: Data(old.utf8))
        XCTAssertTrue(r.isSaved("s1"))
        XCTAssertTrue(r.isRead("s3"))
        XCTAssertTrue(r.finished.isEmpty)
    }

    func testADailyEditionCanHoldMore() {
        let r = Reader()
        XCTAssertEqual(r.nextEdition(all: stories, fresh: stories, size: 16).list.count, 16)
    }

    func testSavingAgainLetsAStoryLeadAgain() {
        var r = Reader()
        r.toggleSave("s2")
        r.begin(saved: r.nextEdition(all: stories, fresh: fresh).saved, fresh: [])
        XCTAssertEqual(ids(r.nextEdition(all: stories, fresh: fresh).saved), [])
        r.toggleSave("s2")   // out
        r.toggleSave("s2")   // and back in
        XCTAssertEqual(ids(r.nextEdition(all: stories, fresh: fresh).saved), ["s2"])
    }

    func testAReadStoryLeavesSaved() {
        var r = Reader()
        r.toggleSave("s4")
        r.toggleSave("s5")
        r.toggleClip("s5")
        XCTAssertTrue(r.markRead("s4"))
        XCTAssertFalse(r.markRead("s4"), "counts once")
        XCTAssertFalse(r.isSaved("s4"))
        XCTAssertTrue(r.markRead("s5"))
        XCTAssertFalse(r.isSaved("s5"), "clipped or not, it leaves the Saved Edition")
        XCTAssertTrue(r.isClipped("s5"), "and stays in the Clippings Edition")
        XCTAssertEqual(ids(r.clippingsEdition(from: stories)), ["s5"])
    }

    func testAReadStoryDoesNotLead() {
        var r = Reader()
        r.markRead("s6")
        r.toggleSave("s6")
        XCTAssertTrue(r.isSaved("s6"), "a read story can still be saved")
        XCTAssertEqual(ids(r.nextEdition(all: stories, fresh: fresh).saved), [])
    }

    func testStoriesSavedEarlierHaveHadTheirTurn() {
        var r = Reader()
        r.markSavedAndLed("s7")
        XCTAssertTrue(r.isSaved("s7"))
        XCTAssertEqual(ids(r.nextEdition(all: stories, fresh: fresh).saved), [])
    }

    func testAtMostAnEditionOfSavedStories() {
        var r = Reader()
        for k in 1...8 { r.toggleSave("s\(k)") }
        let next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(ids(next.saved), ["s1", "s2", "s3", "s4", "s5"], "as many as fit after the top three")
        XCTAssertEqual(ids(next.fresh), ["s9", "s10", "s11"], "the top three still lead")
    }

    func testBackToTheMorningShowsNewStoriesAgain() {
        var r = Reader()
        let first = r.nextEdition(all: stories, fresh: fresh)
        r.begin(saved: first.saved, fresh: first.fresh)
        r.resetShown()
        XCTAssertEqual(ids(r.nextEdition(all: stories, fresh: fresh).fresh), ids(first.fresh))
    }

    /// The owner, Dec. 11, 2026: "there are old stories included in my edition. Why is that? Are you out of
    /// current stories to show me?" The homepage keeps features from weeks before low on its list. A story
    /// more than three days old goes in an edition only when nothing newer is left, at the end, and never in
    /// More of Today.
    func testStoriesMoreThanThreeDaysOldOnlyFillWhatsLeft() {
        let now = Date(timeIntervalSince1970: 1_797_000_000)
        func story(_ id: String, daysAgo: Double) -> Story {
            Story(id: id, title: id, published: now.addingTimeInterval(-daysAgo * 86400))
        }
        let feed: [Story] = [story("a", daysAgo: 0.2), story("b", daysAgo: 12), story("c", daysAgo: 1),
                             story("d", daysAgo: 2.9), story("e", daysAgo: 15), story("f", daysAgo: 3.5),
                             story("g", daysAgo: 0.5)]
        let r = Reader()
        let next = r.nextEdition(all: feed, fresh: feed, size: 6, now: now)
        XCTAssertEqual(ids(next.list), ["a", "c", "d", "g", "b", "e"], "the new ones, then older ones to fill")
        XCTAssertEqual(next.why, [Why(.top, rank: 1), Why(.top, rank: 3), Why(.top, rank: 4), Why(.feed, rank: 7),
                                  Why(.older, rank: 2), Why(.older, rank: 5)])
        XCTAssertEqual(next.why[4].line,
                       "more than three days old, filling the edition: nothing newer left to show (number 2 in the feed)")
        XCTAssertEqual(next.why[4].details, ["rule": .text("older"), "rank": .number(2)])
        // Enough new ones: no older story.
        XCTAssertEqual(ids(r.nextEdition(all: feed, fresh: feed, size: 4, now: now).list), ["a", "c", "d", "g"])
        // More of Today: never an older one.
        XCTAssertEqual(ids(r.nextEdition(all: feed, fresh: feed, top: 0, older: false, now: now).list),
                       ["a", "c", "d", "g"])
        // A saved story has its turn whatever its age.
        var s = Reader()
        s.toggleSave("e")
        XCTAssertEqual(ids(s.nextEdition(all: feed, fresh: feed, size: 5, now: now).list), ["a", "c", "d", "e", "g"])
    }

    /// With no date from the feed, the day in the story's address; with neither, it counts as new.
    func testAStorysAgeFromItsAddress() {
        let now = Date(timeIntervalSince1970: 1_797_000_000)   // Dec. 11, 2026, 14:40 UTC
        let old = Story(id: "o", title: "o", link: "https://www.adn.com/alaska-news/2026/11/30/a-story/")
        let new = Story(id: "n", title: "n", link: "https://www.adn.com/alaska-news/2026/12/09/a-story/")
        XCTAssertTrue(Reader.isOld(old, now: now))
        XCTAssertFalse(Reader.isOld(new, now: now))
        XCTAssertFalse(Reader.isOld(Story(id: "x", title: "x"), now: now))
        // The feed's date first.
        var dated = old
        dated.published = now.addingTimeInterval(-3600)
        XCTAssertFalse(Reader.isOld(dated, now: now))
    }

    /// adn.com's latest stories come after the homepage's, each once, so an edition has new ones to fill it.
    func testTheLatestStoriesFollowTheHomepages() {
        let photo = [Photo(src: "https://example.com/p.jpg")]
        func story(_ id: String, photo has: Bool = true, text: Bool = true) -> Story {
            Story(id: id, title: id, imgs: has ? photo : [], paras: text ? [[Run("Text.")]] : [])
        }
        let home = Feed(morning: [story("h1"), story("h2")], moreOfToday: [story("h3")], rabbitHole: [story("h4", photo: false)])
        let feed = home.adding([story("h2"), story("l1"), story("l2", photo: false), story("h4"),
                                story("l3", photo: false, text: false), story("l4")])
        XCTAssertEqual(ids(feed.morning), ["h1", "h2"])
        XCTAssertEqual(ids(feed.moreOfToday), ["h3", "l1", "l4"])
        XCTAssertEqual(ids(feed.rabbitHole), ["h4", "l2"])
    }

    /// The owner, Dec. 6, 2026, built after feedback #91, #97 and #98 (two weeks-old features in three editions
    /// running): a story whose card the reader saw and swiped past isn't put in a later edition.
    func testAStorySwipedPastDoesntComeBack() {
        var r = Reader()
        let first = r.nextEdition(all: stories, fresh: fresh)
        r.begin(saved: first.saved, fresh: first.fresh)
        // They saw the first five cards (the top three and two more) and stopped there.
        for id in ["s9", "s10", "s11", "s12", "s13"] { r.markSeen(id) }
        r.resetShown()
        let next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(ids(next.list), ["s9", "s10", "s11", "s14", "s15", "s16", "s17", "s18"],
                       "the top three lead once more; s12 and s13 are gone; the cards never reached come back")
        XCTAssertEqual(r.passed, ["s9": 1, "s10": 1, "s11": 1, "s12": 1, "s13": 1])
        XCTAssertEqual(r.seen, [])
    }

    /// "if it's a top 3 story, and they swiped past it (never entered story mode) then we can show it one more
    /// time."
    func testATopStorySwipedPastLeadsOneMoreEditionOnly() {
        var r = Reader()
        for _ in 0..<2 {
            let e = r.nextEdition(all: stories, fresh: fresh)
            r.begin(saved: e.saved, fresh: e.fresh)
            r.markSeen("s9")
            r.resetShown()
        }
        let next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(ids(Array(next.list.prefix(3))), ["s10", "s11", "s12"],
                       "swiped past twice: the next one up leads")
        XCTAssertFalse(ids(next.list).contains("s9"))
    }

    func testATopStoryGivenOneMoreTurnSaysSo() {
        var r = Reader()
        r.markSeen("s10")
        r.resetShown()
        let next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(next.why[1], Why(.top, rank: 2, because: "swiped past before: one more turn"))
        XCTAssertEqual(next.why[1].line,
                       "top story 2 on the homepage, not read yet; swiped past before: one more turn")
        XCTAssertEqual(next.why[0].line, "top story 1 on the homepage, not read yet")
    }

    /// Opened, read or not: not put in an edition again, as a top story or otherwise.
    func testAStoryOpenedIsntPutInAnEditionAgain() {
        var r = Reader()
        XCTAssertTrue(r.markOpened("s9"))
        XCTAssertFalse(r.markOpened("s9"))
        r.markOpened("s14")
        r.markSeen("s9")
        r.markSeen("s14")
        r.resetShown()
        let next = r.nextEdition(all: stories, fresh: fresh)
        XCTAssertEqual(ids(next.list), ["s10", "s11", "s12", "s13", "s15", "s16", "s17", "s18"])
        XCTAssertEqual(r.passed, [:], "opened isn't swiped past")
    }

    /// An edition made again in its own time (from stories fetched before its time, or a new plan): the cards
    /// seen in the one it replaces haven't been swiped past yet.
    func testCardsSeenInAnEditionReplacedArentSwipedPast() {
        var r = Reader()
        let first = r.nextEdition(all: stories, fresh: fresh)
        r.begin(saved: first.saved, fresh: first.fresh)
        r.markSeen("s9")
        r.markSeen("s12")
        r.resetShown(passing: false)
        XCTAssertEqual(ids(r.nextEdition(all: stories, fresh: fresh).list), ids(first.list))
        XCTAssertEqual(r.seen, ["s9", "s12"], "counted when the next edition comes")
        r.resetShown()
        XCTAssertEqual(r.passed, ["s9": 1, "s12": 1])
    }

    /// Swiped past is swiped past, however new it is; and More of Today leaves out what was swiped past too.
    func testMoreOfTodayLeavesOutStoriesSwipedPast() {
        var r = Reader()
        r.markSeen("s9")
        r.markSeen("s10")
        r.resetShown()
        XCTAssertEqual(ids(Array(r.nextEdition(all: stories, fresh: fresh, top: 0, older: false).list.prefix(2))),
                       ["s11", "s12"])
    }

    func testRoundTripsThroughJSON() throws {
        var r = Reader()
        r.toggleSave("s1")
        r.toggleClip("s2")
        r.markRead("s3")
        r.markFinished("s4")
        r.markOpened("s5")
        r.markSeen("s6")
        r.markSeen("s7")
        r.resetShown()
        r.markSeen("s8")
        let back = try JSONDecoder().decode(Reader.self, from: JSONEncoder().encode(r))
        XCTAssertEqual(back, r)
    }
}
