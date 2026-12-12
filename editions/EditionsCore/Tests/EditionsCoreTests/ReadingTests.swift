import XCTest
@testable import EditionsCore

/// How far into a story a reader got, and how much they read (the owner, Dec. 6, 2026): a fast fling down to
/// The Rabbit Hole isn't reading. Made-up stories and scrolling.
final class ReadingTests: XCTestCase {
    /// Scrolls a story of `words` words, a quarter of it on screen at a time, from `from` to `to` (the top of
    /// the screen, as fractions of the text), `step` at a time, `seconds` apart; returns the time it ends.
    @discardableResult
    func scroll(_ r: inout Reading, from: Double, to: Double, step: Double, seconds: Double, start: Double) -> Double {
        var t = start, top = from
        while top <= to + 1e-9 {
            r.look(top: top, bottom: top + 0.25, at: t)
            t += seconds
            top += step
        }
        return t
    }

    func testReadingAtAUsualPaceCountsAsRead() {
        // 1,000 words; 60 more words come on screen every 15 seconds: 240 words a minute.
        var r = Reading(words: 1000)
        let end = scroll(&r, from: 0, to: 0.48, step: 0.06, seconds: 15, start: 0)
        r.leave(at: end)
        XCTAssertTrue(r.isRead)
        XCTAssertEqual(r.read, 0.7, accuracy: 0.001, "down to the bottom of the screen at its last stop, nearly")
        XCTAssertFalse(r.finished, "the end of the text never came on screen")
        XCTAssertEqual(r.furthest, 0.73, accuracy: 0.001)
    }

    func testAFastFlingToTheRabbitHoleIsntReading() {
        // The first screen read for 20 seconds, then a fling to the end in half a second.
        var r = Reading(words: 1000)
        r.look(top: 0, bottom: 0.25, at: 0)
        let end = scroll(&r, from: 0.03, to: 1.0, step: 0.03, seconds: 0.016, start: 20)
        r.leave(at: end)
        XCTAssertTrue(r.finished, "it went past the end of the text")
        XCTAssertEqual(r.furthest, 1)
        XCTAssertEqual(r.read, 0.25, accuracy: 0.02, "only the first screen was read")
        XCTAssertFalse(r.isRead)
    }

    func testSkimmingTwiceAsFastAsAnyoneReadsIsntReading() {
        // 30 words a second go by, steadily.
        var r = Reading(words: 1000)
        let end = scroll(&r, from: 0, to: 1, step: 0.03, seconds: 1, start: 0)
        r.leave(at: end)
        XCTAssertTrue(r.finished)
        XCTAssertLessThan(r.read, 0.1)
        XCTAssertFalse(r.isRead)
    }

    func testReadingHalfAndFlingingTheRestIsntRead() {
        // Bored halfway: 240 words a minute to the middle, then a fling to The Rabbit Hole.
        var r = Reading(words: 1000)
        let mid = scroll(&r, from: 0, to: 0.3, step: 0.06, seconds: 15, start: 0)
        let end = scroll(&r, from: 0.33, to: 1, step: 0.03, seconds: 0.016, start: mid)
        r.leave(at: end)
        XCTAssertEqual(r.read, 0.5, accuracy: 0.06)
        XCTAssertFalse(r.isRead, "still to be read, and still in the Saved Edition if it was saved")
        XCTAssertTrue(r.finished)
    }

    func testAShortStoryOnOneScreenCountsOnceItsBeenThereLongEnough() {
        var r = Reading(words: 120)
        r.look(top: -0.4, bottom: 1.6, at: 0)
        r.leave(at: 5)
        XCTAssertFalse(r.isRead, "120 words in 5 seconds is too fast to be reading")
        r.look(top: -0.4, bottom: 1.6, at: 100)
        r.leave(at: 103)
        XCTAssertTrue(r.isRead, "8 seconds in all")
        XCTAssertEqual(r.seconds, 8, accuracy: 1e-9)
    }

    func testTimeAwayFromTheStoryIsntCounted() throws {
        var r = Reading(words: 1000)
        r.look(top: 0, bottom: 0.25, at: 0)
        r.leave(at: 4)
        // Back a day later (or after the app was closed): the time between isn't reading.
        var back = try JSONDecoder().decode(Reading.self, from: JSONEncoder().encode(r))
        XCTAssertEqual(back, r)
        back.look(top: 0, bottom: 0.25, at: 86_400)
        back.look(top: 0, bottom: 0.25, at: 86_401)
        XCTAssertEqual(back.seconds, 5, accuracy: 1e-9)
        XCTAssertEqual(back.parts[0], 5 * Reading.fastestPace / 250, accuracy: 1e-9)
    }

    func testAStoryWithNoTextIsNeverRead() {
        var r = Reading(words: 0)
        r.look(top: 0, bottom: 1, at: 0)
        r.leave(at: 60)
        XCTAssertFalse(r.isRead)
        XCTAssertNil(r.pace)
    }

    func testTheSummaryForFeedbackNotes() {
        var r = Reading(words: 1000)
        let end = scroll(&r, from: 0, to: 0.48, step: 0.06, seconds: 15, start: 0)
        r.leave(at: end)
        XCTAssertTrue(r.summary.hasPrefix("73% of the text on screen, "), r.summary)
        XCTAssertTrue(r.summary.hasSuffix("; counts as read"), r.summary)
    }

    func testWordCount() {
        let s = Story(id: "w", title: "W", paras: [[Run("One two "), Run("three", bold: true)], [Run("four\nfive")]])
        XCTAssertEqual(s.wordCount, 5)
    }
}
