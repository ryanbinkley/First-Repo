import XCTest
@testable import EditionsCore

/// The first-run tutorial: the tour's steps, where each shows, and the tips shown once.
final class TourTests: XCTestCase {
    // MARK: - The tour

    func testANewReaderGetsTheWholeTourFromTheWelcome() {
        let t = Tour(newReader: true)
        XCTAssertEqual(t.steps, [.welcome, .rate, .chosen, .swipe, .swipeUp, .settings])
        XCTAssertEqual(t.step, .welcome)
        XCTAssertFalse(t.isDone)
    }

    func testAReaderFromBeforeTheTourGetsItWithoutRating() {
        let t = Tour(newReader: false)
        XCTAssertEqual(t.steps, [.welcome, .chosen, .swipe, .swipeUp, .settings])
        XCTAssertEqual(t.step, .welcome)
    }

    func testNextGoesStepByStepThenTheTourIsDone() {
        var t = Tour(newReader: true)
        var seen: [Tour.Step] = []
        while let s = t.step {
            seen.append(s)
            t.next()
        }
        XCTAssertEqual(seen, Tour.Step.allCases)
        XCTAssertTrue(t.isDone)
        XCTAssertFalse(t.skipped)
        t.next()
        XCTAssertTrue(t.isDone)
    }

    func testSkipEndsTheTourButNotTheTips() {
        var t = Tour(newReader: true)
        t.next()
        t.skip()
        XCTAssertTrue(t.isDone)
        XCTAssertTrue(t.skipped)
        XCTAssertTrue(t.wants(.photos))
    }

    func testWhereEachStepShows() {
        XCTAssertEqual(Tour.places(of: .welcome), [.onboarding, .edition])
        XCTAssertEqual(Tour.places(of: .rate), [.onboarding])
        for s in [Tour.Step.chosen, .swipe, .swipeUp, .settings] {
            XCTAssertEqual(Tour.places(of: s), [.edition], "\(s)")
        }
        var t = Tour(newReader: true)
        XCTAssertEqual(t.showing(at: .onboarding), .welcome)
        XCTAssertEqual(t.showing(at: .edition), .welcome)
        t.next()
        XCTAssertEqual(t.showing(at: .onboarding), .rate)
        XCTAssertNil(t.showing(at: .edition))
        t.next()
        // The edition's steps wait for the edition.
        XCTAssertNil(t.showing(at: .onboarding))
        XCTAssertEqual(t.showing(at: .edition), .chosen)
    }

    // MARK: - Doing what the step shows

    func testDoingWhatTheStepShowsGoesOn() {
        var t = Tour(newReader: true)
        t.next()
        t.did(.rated)
        XCTAssertEqual(t.step, .chosen)
        t.next()
        t.did(.swiped)
        XCTAssertEqual(t.step, .swipeUp)
        t.did(.opened)
        XCTAssertEqual(t.step, .settings)
        t.did(.openedSettings)
        XCTAssertTrue(t.isDone)
        XCTAssertFalse(t.skipped)
    }

    func testDoingSomethingElseChangesNothing() {
        var t = Tour(newReader: true)
        t.did(.rated)
        XCTAssertEqual(t.step, .welcome, "Rating with the welcome on screen")
        t.next()
        t.next()
        XCTAssertEqual(t.step, .chosen)
        t.did(.swiped)
        t.did(.opened)
        t.did(.openedSettings)
        XCTAssertEqual(t.step, .chosen)
    }

    // MARK: - Leaving onboarding

    func testLeavingOnboardingBeforeRatingLeavesTheRatingStepOut() {
        // Put off without a connection, with the welcome still to show: it shows on the edition, then the
        // edition's steps, counted without rating.
        var t = Tour(newReader: true)
        t.leftOnboarding()
        XCTAssertEqual(t.step, .welcome)
        XCTAssertEqual(t.steps, [.welcome, .chosen, .swipe, .swipeUp, .settings])
        t.next()
        XCTAssertEqual(t.step, .chosen)
        XCTAssertEqual(t.dots(for: .chosen)?.at, 1)
        XCTAssertEqual(t.dots(for: .chosen)?.of, 4)
    }

    func testLeavingOnboardingOnTheRatingStepGoesOnToTheEdition() {
        var t = Tour(newReader: true)
        t.next()
        t.leftOnboarding()
        XCTAssertEqual(t.step, .chosen)
        XCTAssertFalse(t.steps.contains(.rate))
    }

    func testLeavingOnboardingAfterRatingKeepsItsDot() {
        var t = Tour(newReader: true)
        t.next()
        t.did(.rated)
        t.leftOnboarding()
        XCTAssertEqual(t.step, .chosen)
        XCTAssertEqual(t.dots(for: .chosen)?.at, 2)
        XCTAssertEqual(t.dots(for: .chosen)?.of, 5)
    }

    // MARK: - Dots

    func testTheWelcomeHasNoDotsAndTheRestCountFromRating() {
        let t = Tour(newReader: true)
        XCTAssertNil(t.dots(for: .welcome))
        XCTAssertEqual(t.dots(for: .rate)?.at, 1)
        XCTAssertEqual(t.dots(for: .settings)?.at, 5)
        XCTAssertEqual(t.dots(for: .settings)?.of, 5)
        XCTAssertTrue(t.isLast(.settings))
        XCTAssertFalse(t.isLast(.swipeUp))
        let old = Tour(newReader: false)
        XCTAssertEqual(old.dots(for: .chosen)?.at, 1)
        XCTAssertEqual(old.dots(for: .settings)?.of, 4)
        XCTAssertNil(old.dots(for: .rate))
    }

    // MARK: - Tips

    func testEachTipIsShownOnce() {
        var t = Tour(newReader: true)
        for tip in Tour.Tip.allCases { XCTAssertTrue(t.wants(tip), "\(tip)") }
        t.saw(.photos)
        XCTAssertFalse(t.wants(.photos))
        XCTAssertTrue(t.wants(.saveClip))
    }

    func testNoMoreTipsTurnsThemAllOff() {
        var t = Tour(newReader: true)
        t.noMoreTips()
        for tip in Tour.Tip.allCases { XCTAssertFalse(t.wants(tip), "\(tip)") }
        XCTAssertEqual(t.step, .welcome, "The tour itself goes on")
    }

    func testOffHasNoTourAndNoTips() {
        let t = Tour.off
        XCTAssertTrue(t.isDone)
        XCTAssertTrue(t.isOver)
        for tip in Tour.Tip.allCases { XCTAssertFalse(t.wants(tip)) }
    }

    func testOverOnlyOnceTheStepsAndEveryTipAreDone() {
        var t = Tour(newReader: false)
        t.skip()
        XCTAssertTrue(t.isDone)
        XCTAssertFalse(t.isOver, "tips still to come")
        for tip in Tour.Tip.allCases {
            XCTAssertFalse(t.isOver)
            t.saw(tip)
        }
        XCTAssertTrue(t.isOver)

        var u = Tour(newReader: false)
        u.noMoreTips()
        XCTAssertFalse(u.isOver, "steps still to come")
        u.skip()
        XCTAssertTrue(u.isOver)
    }

    func testAgainStartsOverFromTheWelcomeWithEveryTip() {
        var t = Tour(newReader: true)
        t.next()
        t.did(.rated)
        t.skip()
        for tip in Tour.Tip.allCases { t.saw(tip) }
        t.noMoreTips()
        XCTAssertTrue(t.isOver)

        let a = Tour.again
        XCTAssertEqual(a.step, .welcome)
        XCTAssertEqual(a.steps, [.welcome, .chosen, .swipe, .swipeUp, .settings], "no rating step")
        XCTAssertEqual(a.showing(at: .edition), .welcome)
        XCTAssertFalse(a.skipped)
        XCTAssertFalse(a.isOver)
        for tip in Tour.Tip.allCases { XCTAssertTrue(a.wants(tip), "\(tip) comes again") }
    }

    // MARK: - Kept on the phone

    func testItIsKeptAsItWas() throws {
        var t = Tour(newReader: true)
        t.next()
        t.did(.rated)
        t.saw(.saveClip)
        let back = try JSONDecoder().decode(Tour.self, from: JSONEncoder().encode(t))
        XCTAssertEqual(back, t)
        XCTAssertEqual(back.step, .chosen)
        XCTAssertFalse(back.wants(.saveClip))
    }
}
