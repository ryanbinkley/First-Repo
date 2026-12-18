import XCTest
@testable import EditionsCore

/// The reader's devices sharing their history and their place (`Reader.merge`, `Reading.merge`, `ReadingPlace`).
final class DeviceSyncTests: XCTestCase {
    func testHistoryFromEitherDeviceCounts() {
        var phone = Reader()
        phone.markOpened("a")
        phone.markRead("a")
        phone.markFinished("b")
        var pad = Reader()
        pad.markOpened("c")
        pad.begin(saved: [], fresh: [])
        phone.merge(pad, sameEdition: true)
        XCTAssertEqual(phone.read, ["a"])
        XCTAssertEqual(phone.opened, ["a", "c"])
        XCTAssertEqual(phone.finished, ["b"])
    }

    func testTheLaterSaveOrUnsaveWins() {
        var phone = Reader()
        phone.toggleSave("a", at: 100)
        phone.toggleSave("b", at: 100)
        var pad = phone
        // Taken out on the iPad later; saved again on the phone later still.
        pad.toggleSave("a", at: 200)
        pad.toggleSave("b", at: 200)
        phone.toggleSave("b", at: 300)   // out
        phone.toggleSave("b", at: 310)   // in again
        phone.merge(pad, sameEdition: true)
        XCTAssertFalse(phone.isSaved("a"))
        XCTAssertTrue(phone.isSaved("b"))
        pad.merge(phone, sameEdition: true)
        XCTAssertFalse(pad.isSaved("a"))
        XCTAssertTrue(pad.isSaved("b"))
    }

    func testStoriesSavedOnTheOtherDeviceComeInItsOrder() {
        var phone = Reader()
        phone.toggleSave("a", at: 10)
        var pad = Reader()
        pad.toggleSave("y", at: 20)
        pad.toggleSave("x", at: 30)
        phone.merge(pad, sameEdition: false)
        let stories = ["a", "x", "y"].map { Story(id: $0, kicker: "", title: $0, dek: "", byline: "", mins: 1, tone: "", imgs: [], paras: []) }
        // Newest first: the iPad's last, then its first, then the phone's.
        XCTAssertEqual(phone.savedEdition(from: stories).map(\.id), ["x", "y", "a"])
    }

    func testReadingASavedStoryTakesItOutOnTheOtherDeviceToo() {
        var phone = Reader()
        phone.toggleSave("a", at: 10)
        var pad = phone
        pad.markRead("a", at: 50)
        phone.merge(pad, sameEdition: true)
        XCTAssertFalse(phone.isSaved("a"))
        XCTAssertTrue(phone.isRead("a"))
    }

    func testSavesFromBeforeTheyWereTimedStaySaved() throws {
        // A reader kept on a phone before the times: saved stories, no times.
        let old = try JSONDecoder().decode(Reader.self, from: Data(#"{"saved":{"a":1},"seq":1}"#.utf8))
        var pad = Reader()
        pad.merge(old, sameEdition: false)
        XCTAssertTrue(pad.isSaved("a"))
        var phone = old
        phone.merge(Reader(), sameEdition: false)
        XCTAssertTrue(phone.isSaved("a"))
        // A timed change on the other device is the later one.
        var later = Reader()
        later.toggleSave("a", at: 5)
        later.toggleSave("a", at: 6)
        phone.merge(later, sameEdition: false)
        XCTAssertFalse(phone.isSaved("a"))
    }

    func testClippingsMergeLikeSaves() {
        var phone = Reader()
        phone.toggleClip("a", at: 10)
        var pad = phone
        pad.toggleClip("a", at: 20)
        pad.toggleClip("b", at: 20)
        phone.merge(pad, sameEdition: true)
        XCTAssertFalse(phone.isClipped("a"))
        XCTAssertTrue(phone.isClipped("b"))
    }

    func testCardsSeenCountOnlyInTheSameEdition() {
        var pad = Reader()
        pad.markSeen("a")
        var phone = Reader()
        phone.merge(pad, sameEdition: false)
        phone.resetShown()
        XCTAssertNil(phone.passed["a"])
        phone.merge(pad, sameEdition: true)
        phone.resetShown()
        XCTAssertEqual(phone.passed["a"], 1)
        // Swiped past in more editions on one device: the more counts.
        var other = Reader()
        other.markSeen("a")
        other.resetShown()
        other.markSeen("a")
        other.resetShown()
        phone.merge(other, sameEdition: false)
        XCTAssertEqual(phone.passed["a"], 2)
    }

    func testMergingTwiceChangesNothing() {
        var phone = Reader()
        phone.toggleSave("a", at: 1)
        phone.markOpened("b")
        var pad = Reader()
        pad.toggleClip("c", at: 2)
        pad.markSeen("d")
        phone.merge(pad, sameEdition: true)
        let once = phone
        phone.merge(pad, sameEdition: true)
        XCTAssertEqual(phone, once)
    }

    func testReadingMergesTheMoreOfEach() {
        var phone = Reading(words: 1000)
        phone.look(top: 0, bottom: 0.3, at: 0)
        phone.look(top: 0, bottom: 0.3, at: 60)
        var pad = Reading(words: 1000)
        pad.look(top: 0.5, bottom: 0.8, at: 0)
        pad.look(top: 0.5, bottom: 0.8, at: 60)
        var both = phone
        both.merge(pad)
        XCTAssertEqual(both.furthest, 0.8, accuracy: 1e-9)
        XCTAssertEqual(both.read, phone.read + pad.read, accuracy: 1e-9)
        XCTAssertEqual(both.seconds, 60, accuracy: 1e-9)
        let once = both
        both.merge(pad)
        XCTAssertEqual(both, once)
    }

    func testAPlaceTakesOverOnlyFromAnotherDeviceAndLater() {
        let e = UUID()
        let mine = ReadingPlace(at: 100, device: "phone", edition: e, story: "a")
        XCTAssertTrue(ReadingPlace(at: 200, device: "pad", edition: e, story: "b").takesOver(mine))
        XCTAssertFalse(ReadingPlace(at: 200, device: "phone", edition: e, story: "b").takesOver(mine))
        XCTAssertFalse(ReadingPlace(at: 50, device: "pad", edition: e, story: "b").takesOver(mine))
        // Within the clocks' leeway: not later.
        XCTAssertFalse(ReadingPlace(at: 100.5, device: "pad", edition: e, story: "b").takesOver(mine))
        XCTAssertTrue(ReadingPlace(at: 1, device: "pad", edition: e, story: nil).takesOver(nil))
    }

    func testResumingLeavesReadStoriesOutExceptTheOneTheReaderIsIn() {
        let ids = ["a", "b", "c", "d"]
        let read: Set<String> = ["a", "b"]
        // In b, half way: b stays, on screen.
        let inB = ReadingPlace(at: 1, device: "pad", edition: UUID(), story: "b", open: true, top: 0.5)
        let r1 = inB.resume(ids, isRead: read.contains)
        XCTAssertEqual(r1.shown, [1, 2, 3])
        XCTAssertEqual(r1.page, 0)
        // On b's card after reading it: b is left out, the next story is in front.
        let onB = ReadingPlace(at: 1, device: "pad", edition: UUID(), story: "b")
        let r2 = onB.resume(ids, isRead: read.contains)
        XCTAssertEqual(r2.shown, [2, 3])
        XCTAssertEqual(r2.page, 0)
        // On d's card: d.
        let onD = ReadingPlace(at: 1, device: "pad", edition: UUID(), story: "d")
        XCTAssertEqual(onD.resume(ids, isRead: read.contains).page, 1)
        // At the end, or on a read last story: the end.
        let end = ReadingPlace(at: 1, device: "pad", edition: UUID(), story: nil)
        XCTAssertEqual(end.resume(ids, isRead: read.contains).page, 2)
        let lastRead = ReadingPlace(at: 1, device: "pad", edition: UUID(), story: "d")
        XCTAssertEqual(lastRead.resume(ids, isRead: { _ in true }).page, 0)
        XCTAssertEqual(lastRead.resume(ids, isRead: { _ in true }).shown, [])
        // A story the edition doesn't have: its first story.
        let elsewhere = ReadingPlace(at: 1, device: "pad", edition: UUID(), story: "z")
        XCTAssertEqual(elsewhere.resume(ids, isRead: read.contains).page, 0)
    }
}
