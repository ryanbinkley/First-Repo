import XCTest

/// Walks the app on its demo stories and saves a screenshot of each step. CI sets SCREENSHOT_DIR (through
/// TEST_RUNNER_SCREENSHOT_DIR) and uploads the pictures with the build.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// The app on the demo stories. `still`: the photos don't drift or move on, so the app settles between
    /// gestures (XCUITest waits for it to before each step, and the drift never stops); the first test keeps
    /// them moving, so every run plays them.
    private func launch(still: Bool = true, posts: Bool = false, settings: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = settings
        app.launchArguments = (still ? ["-demo", "-still"] : ["-demo"]) + (posts ? ["-posts"] : [])
        app.launch()
        XCTAssertTrue(app.staticTexts["story-title-0"].waitForExistence(timeout: 15),
                      "The edition's first story didn't appear")
        return app
    }

    func testEditionAndStory() throws {
        let app = launch(still: false)
        let first = app.staticTexts["story-title-0"]
        XCTAssertFalse(app.staticTexts["missing-fonts"].exists,
                       "adn.com's fonts didn't load: \(app.staticTexts["missing-fonts"].label)")
        // The card sits in the lower part of the screen, under the photo (the mockup: its top 340 points above
        // the bottom), so the headline can't be up under the masthead.
        XCTAssertGreaterThan(first.frame.minY, app.frame.height * 0.4,
                             "The headline is too high: the card has stretched up the screen")
        let published = app.staticTexts["story-published-0"]
        XCTAssertTrue(published.exists && published.label.hasPrefix("Published "),
                      "The card doesn't say when the story was published. \(describe(app))")
        // The next story waits small at the right edge of the screen, lower down (the arc).
        let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Next story'")).firstMatch
        XCTAssertTrue(next.exists, "No side card for the next story. \(describe(app))")
        XCTAssertGreaterThan(next.frame.maxX, app.frame.width * 0.9, "The next story's card isn't at the edge")
        sleep(1)
        snap("01-edition")

        // Sideways to the next story.
        let second = app.staticTexts["story-title-1"]
        XCTAssertTrue(swipeLeft(app, until: second, leaving: first),
                      "Swiping didn't reach the second story. \(describe(app))")
        sleep(1)
        snap("02-edition-next")

        // Save it, then open it with a tap.
        let saves = app.buttons.matching(NSPredicate(format: "label == 'Save to your Saved Edition'"))
        if let save = saves.allElementsBoundByIndex.first(where: { onScreen($0, in: app) }) {
            tapCenter(save)
        }
        sleep(1)
        tapCenter(second)
        XCTAssertTrue(app.staticTexts["story-heading"].waitForExistence(timeout: 5), "The story didn't open")
        let when = app.staticTexts["story-heading-published"]
        XCTAssertTrue(when.exists && when.label.hasPrefix("Published "),
                      "The story's heading doesn't say when it was published. \(describe(app))")
        sleep(1)
        snap("03-story")

        // Read on: text, then the next photo in its gap.
        app.swipeUp()
        sleep(1)
        snap("04-story-text")
        for _ in 0..<3 { app.swipeUp() }
        sleep(1)
        snap("05-story-further")
    }

    /// Tapping the card at the side moves to that story; tapping the one on the other side comes back.
    /// The iPad in landscape: the deck on the right; the card in front opens into the details on the left and the
    /// story card on the right, and a tap outside them goes back (CI runs it on an iPad; elsewhere it's skipped).
    func testPadLandscape() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Only on an iPad")
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launch()
        XCTAssertGreaterThan(app.frame.width, app.frame.height, "Not in landscape. \(describe(app))")
        let first = app.staticTexts["story-title-0"]
        XCTAssertGreaterThan(first.frame.minX, app.frame.width * 0.5,
                             "The card in front isn't in the deck on the right. \(describe(app))")
        let firstTitle: String = first.label
        // Today's weather on the left, where the details card goes (the owner, Dec. 16, 2026): the demo stories'
        // made-up forecast.
        let weather = app.descendants(matching: .any)["pad-weather"]
        XCTAssertTrue(weather.waitForExistence(timeout: 5), "No weather card on the edition. \(describe(app))")
        XCTAssertLessThan(weather.frame.maxX, app.frame.width * 0.5,
                          "The weather card isn't on the left. \(describe(app))")
        sleep(2)
        snap("pad-01-edition")

        // Up the deck: the next story comes to the front.
        let second = app.staticTexts["story-title-1"]
        drag(app, from: CGVector(dx: 0.8, dy: 0.72), to: CGVector(dx: 0.8, dy: 0.32))
        XCTAssertTrue(second.waitForExistence(timeout: 5),
                      "Dragging the deck up didn't bring the next story to the front. \(describe(app))")
        let secondTitle: String = second.label
        sleep(1)
        snap("pad-02-deck")

        // Open it: the headline on the details card on the left, the story card (its subhead; the byline is on the
        // details card alone, feedback #135) on the right (feedback #112).
        tapCenter(second)
        let heading = app.staticTexts["pad-story-heading"]
        XCTAssertTrue(heading.waitForExistence(timeout: 5), "The story didn't open. \(describe(app))")
        // The details card covers the weather card.
        XCTAssertTrue(waitGone(weather, timeout: 3), "The weather card is still there in a story. \(describe(app))")
        XCTAssertLessThan(heading.frame.minX, app.frame.width * 0.35,
                          "The headline isn't on the details card on the left. \(describe(app))")
        let dek = app.staticTexts["pad-story-dek"]
        XCTAssertTrue(dek.waitForExistence(timeout: 5), "No story card. \(describe(app))")
        XCTAssertGreaterThan(dek.frame.minX, app.frame.width * 0.35,
                             "The story card isn't on the right. \(describe(app))")
        // It opens with the story card low, its subhead at the bottom of the screen under the lead photo
        // (feedback #123).
        XCTAssertGreaterThan(dek.frame.minY, app.frame.height * 0.5,
                             "The story card doesn't start low, under the lead photo. \(describe(app))")
        sleep(2)
        snap("pad-03-story")

        // Scroll the card up over the photo, on to the lead photo's break, then on until its caption holds under
        // the window.
        let photoBreak = app.buttons["Open the photo"].firstMatch
        XCTAssertTrue(photoBreak.waitForExistence(timeout: 5), "No photo break. \(describe(app))")
        var breakShown = false
        for _ in 0..<10 {
            drag(app, from: CGVector(dx: 0.7, dy: 0.85), to: CGVector(dx: 0.7, dy: 0.45))
            sleep(1)
            // Carried past it, back a little.
            if photoBreak.frame.maxY < app.frame.height * 0.35 {
                drag(app, from: CGVector(dx: 0.7, dy: 0.4), to: CGVector(dx: 0.7, dy: 0.6))
                sleep(1)
            }
            let seen = photoBreak.frame.intersection(app.frame)
            if !seen.isNull && seen.minY < app.frame.height * 0.5 && seen.height > app.frame.height * 0.3 {
                breakShown = true
                break
            }
        }
        XCTAssertTrue(breakShown, "Scrolling didn't bring the lead photo's break on screen. \(describe(app))")
        sleep(1)
        snap("pad-04-photo")
        drag(app, from: CGVector(dx: 0.7, dy: 0.7), to: CGVector(dx: 0.7, dy: 0.55))
        sleep(2)
        snap("pad-05-caption")

        // Gallery mode (feedback #113): a tap on the photo's break opens it whole over everything, two fingers
        // zoom it, and a tap on it goes back to the story.
        let open = photoBreak.frame.intersection(app.frame)
        XCTAssertFalse(open.isNull || open.height < 40, "The photo's break isn't on screen. \(describe(app))")
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: open.midX, dy: open.midY)).tap()
        let closeGallery = app.buttons["pad-gallery-close"]
        XCTAssertTrue(closeGallery.waitForExistence(timeout: 5),
                      "Tapping the photo's break didn't open gallery mode. \(describe(app))")
        sleep(1)
        snap("pad-11-gallery")
        app.pinch(withScale: 2.5, velocity: 2)
        sleep(1)
        snap("pad-12-gallery-zoomed")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).tap()
        XCTAssertTrue(waitGone(closeGallery, timeout: 5),
                      "A tap on the photo didn't go back to the story. \(describe(app))")
        sleep(1)

        // Reframing the photo from a feedback note: the iPad's story, the photo covering the screen with its subject
        // in the window (feedback #120), not the phone's.
        reframeOnPad(app, "pad-07-reframe-story")

        // The details card on the left, pulled down past its top and let go: the story before, the first
        // (the owner, Dec. 14, 2026: "swiping up or down on the sidebar card (on the left) takes you to the next
        // or previous story").
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.3))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        sleep(2)
        let turned = app.staticTexts["pad-story-heading"].firstMatch
        XCTAssertTrue(turned.waitForExistence(timeout: 5), "No story after the pull. \(describe(app))")
        XCTAssertEqual(turned.label, firstTitle,
                       "Pulling the details card down didn't open the story before. \(describe(app))")
        snap("pad-09-previous-story")

        // Scrolled on past its end: right into the next story, coming up from below (the owner, Dec. 14, 2026:
        // "it should smoothly go right into the next story"), not back to the edition.
        let next = app.staticTexts.matching(NSPredicate(format: "identifier == 'pad-story-heading' AND label == %@",
                                                        secondTitle)).firstMatch
        var readOn = false
        for _ in 0..<30 {
            drag(app, from: CGVector(dx: 0.7, dy: 0.85), to: CGVector(dx: 0.7, dy: 0.2))
            if next.waitForExistence(timeout: 2) {
                readOn = true
                break
            }
        }
        XCTAssertTrue(readOn, "Scrolling on past the story's end didn't open the next story. \(describe(app))")
        sleep(1)
        snap("pad-10-read-on")

        // Back to the edition: a tap outside the cards.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.015, dy: 0.5)).tap()
        XCTAssertTrue(waitGone(heading, timeout: 5), "A tap outside the cards didn't close the story. \(describe(app))")
        sleep(1)
        snap("pad-06-back")
        XCTAssertTrue(weather.waitForExistence(timeout: 5),
                      "The weather card didn't come back with the edition. \(describe(app))")

        // Open it again, and swipe sideways across the story: back to the edition too (feedback #121).
        let front = app.staticTexts["story-title-1"]
        XCTAssertTrue(front.waitForExistence(timeout: 5), "No card in front after closing. \(describe(app))")
        tapCenter(front)
        XCTAssertTrue(heading.waitForExistence(timeout: 5), "The story didn't open again. \(describe(app))")
        sleep(2)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.52)),
                   withVelocity: .fast, thenHoldForDuration: 0)
        XCTAssertTrue(waitGone(heading, timeout: 5),
                      "Swiping sideways across the story didn't go back to the edition. \(describe(app))")
        sleep(1)

        // Reframing the edition's photo: the deck down the right side, the open space on the left.
        reframeOnPad(app, "pad-08-reframe-edition")
    }

    /// From a feedback note, the reframing screen on the iPad, snapped; then it and the note are cancelled.
    private func reframeOnPad(_ app: XCUIApplication, _ name: String) {
        let button = app.buttons["Feedback"]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No feedback button. \(describe(app))")
        tapWhenReady(button)
        // The note opens after the screen's picture is taken, which can take a while on a slow simulator.
        _ = app.descendants(matching: .any)["feedback-note"].waitForExistence(timeout: 15)
        let reframe = app.buttons["feedback-reframe"]
        XCTAssertTrue(reframe.waitForExistence(timeout: 15), "No button to reframe the photo. \(describe(app))")
        reframe.tap()
        let cancel = app.buttons["reframe-cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "The reframing screen didn't open. \(describe(app))")
        sleep(1)
        snap(name)
        cancel.tap()
        XCTAssertTrue(waitGone(cancel, timeout: 5), "Cancel didn't close the reframing screen. \(describe(app))")
        let close = app.buttons["Cancel"].firstMatch
        if close.waitForExistence(timeout: 3) { close.tap() }
        XCTAssertTrue(waitGone(reframe, timeout: 5), "The feedback note didn't close. \(describe(app))")
        sleep(1)
    }

    func testTapSideCards() throws {
        let app = launch()
        let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Next story'")).firstMatch
        XCTAssertTrue(next.exists, "No side card for the next story. \(describe(app))")
        tapEdge(of: next, in: app, right: true)
        XCTAssertTrue(waitOnScreen(app.staticTexts["story-title-1"], in: app, timeout: 4),
                      "Tapping the side card didn't move to it. \(describe(app))")
        sleep(1)
        let previous = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Previous story'")).firstMatch
        XCTAssertTrue(previous.exists, "No side card for the previous story. \(describe(app))")
        tapEdge(of: previous, in: app, right: false)
        XCTAssertTrue(waitOnScreen(app.staticTexts["story-title-0"], in: app, timeout: 4),
                      "Tapping the side card didn't move back. \(describe(app))")
    }

    /// Swiping up on the edition opens the story in front; pulling the story down past its top folds it back
    /// into its card on the edition.
    func testSwipeUpOpensAndPullingDownCloses() throws {
        let app = launch()
        drag(app, from: CGVector(dx: 0.5, dy: 0.82), to: CGVector(dx: 0.5, dy: 0.3))
        XCTAssertTrue(app.staticTexts["story-heading"].waitForExistence(timeout: 5),
                      "Swiping up didn't open the story. \(describe(app))")
        sleep(1)
        snap("06-swiped-open")
        drag(app, from: CGVector(dx: 0.5, dy: 0.2), to: CGVector(dx: 0.5, dy: 0.97))
        XCTAssertTrue(waitOnScreen(app.staticTexts["story-title-0"], in: app, timeout: 5),
                      "Pulling down didn't close the story. \(describe(app))")
        sleep(1)
        snap("07-pulled-closed")
    }

    /// Swiping left in a story moves to the next one, ending on the edition at its card.
    func testSwipeSidewaysInAStory() throws {
        let app = launch()
        sleep(1)
        tapCenter(app.staticTexts["story-title-0"])
        XCTAssertTrue(app.staticTexts["story-heading"].waitForExistence(timeout: 10),
                      "The story didn't open. \(describe(app))")
        sleep(1)
        drag(app, from: CGVector(dx: 0.9, dy: 0.5), to: CGVector(dx: 0.1, dy: 0.52))
        XCTAssertTrue(waitOnScreen(app.staticTexts["story-title-1"], in: app, timeout: 5),
                      "Swiping in the story didn't move to the next one. \(describe(app))")
        sleep(1)
        snap("08-swiped-in-story")
    }

    /// Posts from X and Instagram in a story: their words, then the live ones as the reader nears them. Whether those
    /// come depends on X and Instagram, so the test only says so ("POST …" in the log, and the pictures).
    func testPosts() throws {
        let app = launch(posts: true)
        sleep(1)
        tapCenter(app.staticTexts["story-title-0"])
        XCTAssertTrue(app.staticTexts["story-heading"].waitForExistence(timeout: 10),
                      "The story didn't open. \(describe(app))")
        let any = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'post-'"))
        XCTAssertTrue(any.firstMatch.waitForExistence(timeout: 5), "No post in the story. \(describe(app))")
        snap("post-1-story")
        let live = app.descendants(matching: .any).matching(identifier: "post-live")
        for n in 2...7 {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
            // The live ones are on their way: the simulator's first web page can take a minute or more.
            let deadline = Date().addingTimeInterval(n == 2 ? 150 : 4)
            while live.count < 2 && Date() < deadline { sleep(2) }
            print("POST after \(n - 1) drags: \(live.count) live of \(any.count), "
                  + "\(any.allElementsBoundByIndex.map { "\($0.identifier) \($0.frame)" })")
            snap("post-\(n)-down")
        }
        // All of a post that shows is drawn, its foot too, a few seconds after the story moved.
        sleep(5)
        snap("post-8-settled")
        // Still in the story, and it still scrolls with a finger on a post.
        XCTAssertTrue(app.staticTexts["story-heading"].exists, "The story closed. \(describe(app))")
    }

    /// A post's video plays when it's tapped. What X's player asked of iOS, and its answers, are printed (`PostDiary`), by the
    /// workflow. No pictures while it plays: a Mac without video hardware can't take one then (Dec. 30, 2026).
    func testPostVideo() throws {
        let diary = "/tmp/post-diary-1.txt"
        try? FileManager.default.removeItem(atPath: diary)
        let app = launch(posts: true, settings: ["POST_VIDEO": Self.video, "POST_DIARY": diary])
        sleep(1)
        tapCenter(app.staticTexts["story-title-0"])
        XCTAssertTrue(app.staticTexts["story-heading"].waitForExistence(timeout: 10),
                      "The story didn't open. \(describe(app))")
        let live = app.descendants(matching: .any).matching(identifier: "post-live").firstMatch
        // The simulator's first web page can take a minute or more.
        let came = Date().addingTimeInterval(150)
        var drags = 0
        func move(_ from: CGFloat, _ to: CGFloat) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: to)),
                       withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        while Date() < came {
            if live.exists {
                let y: CGFloat = live.frame.midY / app.frame.height
                if y > 0.35 && y < 0.65 { break }
                if y > 0.5 { move(0.7, 0.5) } else { move(0.4, 0.6) }
            } else if drags < 2 {
                drags += 1
                move(0.75, 0.45)
            }
            sleep(1)
        }
        XCTAssertTrue(live.exists, "The post didn't come. \(describe(app))")
        sleep(3)
        snap("video-0")
        // X's Play button is in the middle of this post. By its place on the screen: X draws its buttons anew at times,
        // and a list of them taken just then fails the test.
        let at: CGRect = live.frame
        print("POST at \(at)")
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: at.midX, dy: at.midY)).tap()
        sleep(30)
        app.terminate()
        let lines = ((try? String(contentsOfFile: diary, encoding: .utf8)) ?? "").split(separator: "\n")
        XCTAssertTrue(lines.contains { $0.contains(" playing ") }, "The video didn't play.")
    }

    /// Photos on a bad connection (feedback #187, the app's PhotoTest): the first tries are dropped. A small picture (red
    /// here) shows first, then the photo (green), without the reader doing anything; the photos behind the one on screen
    /// wait for it; and the original, twenty times the size, is never asked for.
    func testPhotosComeLate() throws {
        let diary = "/tmp/photo-diary-1.txt"
        try? FileManager.default.removeItem(atPath: diary)
        _ = launch(settings: ["PHOTO_TEST": diary])
        let began = Date()
        var small: Double?, full: Double?
        while full == nil, Date().timeIntervalSince(began) < 120 {
            let c = color(at: CGPoint(x: 0.5, y: 0.35))
            if small == nil, c.red > c.green + 0.3 {
                small = Date().timeIntervalSince(began)
                snap("late-1-small")
            }
            if c.green > c.red + 0.3 { full = Date().timeIntervalSince(began) }
            usleep(300_000)
        }
        snap("late-2-photo")
        print("PHOTO small \(small ?? -1) s, full \(full ?? -1) s after the edition showed")
        XCTAssertNotNil(small, "The small picture didn't show")
        XCTAssertNotNil(full, "The photo didn't come")
        let lines: [Substring] = ((try? String(contentsOfFile: diary, encoding: .utf8)) ?? "").split(separator: "\n")
        XCTAssertFalse(lines.contains { $0.contains("original") }, "An original was asked for")
        XCTAssertEqual(lines.filter { $0.contains("page") }.count, 2,
                       "The page with the signatures is asked for until it answers, and then no more")
        let first: Int? = lines.firstIndex { $0.contains("photo 1 full, time 3") }
        let next: Int? = lines.firstIndex { $0.contains("photo 2") }
        XCTAssertNotNil(first, "The photo on screen wasn't asked for again")
        if let first, let next { XCTAssertGreaterThan(next, first, "The photo behind didn't wait") }
    }

    /// The screen's color at a point (fractions of its width and height), from 0 to 1.
    private func color(at p: CGPoint) -> (red: Double, green: Double) {
        guard let cg = XCUIScreen.main.screenshot().image.cgImage else { return (0, 0) }
        var px = [UInt8](repeating: 0, count: 4)
        let at = CGRect(x: p.x * CGFloat(cg.width), y: p.y * CGFloat(cg.height), width: 1, height: 1)
        guard let one = cg.cropping(to: at),
              let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return (0, 0) }
        c.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (Double(px[0]) / 255, Double(px[1]) / 255)
    }

    /// A public post with a video.
    private static let video = "https://x.com/SpaceX/status/1845442658397049011"

    /// Testers' button in Your editions: the stories with posts take the edition's place, and the way back is at the top.
    func testSeePosts() throws {
        let app = launch(posts: true)
        tapWhenReady(app.buttons["edition-settings"])
        let see = app.buttons["see-posts"]
        for _ in 0..<4 where !(see.exists && see.isHittable) { app.swipeUp() }
        XCTAssertTrue(see.waitForExistence(timeout: 5), "No button for stories with posts. \(describe(app))")
        snap("post-0-button")
        see.tap()
        XCTAssertTrue(waitGone(see, timeout: 8), "The sheet stayed. \(describe(app))")
        let title = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH[c] 'stories with posts'")).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5), "The stories with posts didn't come. \(describe(app))")
        XCTAssertTrue(app.staticTexts["story-title-0"].exists, "No story. \(describe(app))")
        XCTAssertFalse(app.staticTexts["story-title-1"].exists, "A story without a post is there. \(describe(app))")
        sleep(1)
        snap("post-0-edition")
        tapCenter(app.staticTexts["story-title-0"])
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'post-'"))
            .firstMatch.waitForExistence(timeout: 10), "No post in the story. \(describe(app))")
    }

    /// Reading on past The Rabbit Hole lands on the edition at the next story.
    func testReadingOnLandsOnTheNextStory() throws {
        let app = launch()
        sleep(1)
        tapCenter(app.staticTexts["story-title-0"])
        XCTAssertTrue(app.staticTexts["story-heading"].waitForExistence(timeout: 10),
                      "The story didn't open. \(describe(app))")
        XCTAssertTrue(app.buttons["story-heading-share"].exists, "No Share icon on the story's section line.")
        sleep(1)
        let second = app.staticTexts["story-title-1"]
        var landed = false
        var shotEnd = false
        var clipped = false
        for _ in 0..<40 {
            app.swipeUp(velocity: .fast)
            // The story's last card ends with Save and Clip, icons only.
            let clip = app.buttons["story-end-clip"]
            if !clipped, clip.exists, clip.frame.minY < app.frame.maxY * 1.5 {
                // Slow drags bring it to the middle of the screen, clear of the Feedback button in the corner.
                for _ in 0..<12 {
                    let y: CGFloat = clip.frame.midY / app.frame.height
                    if y > 0.3 && y < 0.7 { break }
                    let up: Bool = y >= 0.7
                    let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.7 : 0.4))
                    let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.45 : 0.65))
                    from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
                }
                clipped = true
                sleep(1)
                snap("09-story-end")
                clip.tap()
                XCTAssertTrue(waitLabel(clip, "Clipped. Take it out of your Clippings Edition"),
                              "The clip icon at the story's end didn't clip it: \(clip.label)")
                XCTAssertTrue(app.buttons["story-end-save"].exists)
                // Share sits beside them, with a link to the story on adn.com.
                XCTAssertTrue(app.buttons["story-end-share"].exists, "No Share icon at the story's end.")
            }
            if !shotEnd && inView(app.staticTexts["The Rabbit Hole"], in: app) {
                shotEnd = true
                sleep(1)
                snap("09-rabbit-hole")
            }
            if waitOnScreen(second, in: app, timeout: 1.5) {
                landed = true
                break
            }
        }
        XCTAssertTrue(clipped, "No Save and Clip icons came by at the story's end. \(describe(app))")
        XCTAssertTrue(landed, "Reading on past The Rabbit Hole didn't land on the next story. \(describe(app))")
        sleep(1)
        snap("10-landed")
    }

    func testEndOfTheEdition() throws {
        let app = launch()
        // The end card: "You're caught up.", the day's surprise, when the next edition comes, and More (the
        // owner, Dec. 8 and 10, 2026; docs/adn-app/end-card.md).
        let more = app.buttons["More"]
        XCTAssertTrue(swipeLeft(app, until: more, attempts: 14),
                      "No end of the edition after its eight stories. \(describe(app))")
        sleep(1)
        snap("11-edition-end")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "end-surprise").firstMatch.exists,
                      "No surprise on the end card. \(describe(app))")
        let footer = app.staticTexts["end-footer"]
        XCTAssertTrue(footer.exists && footer.label.contains(" comes "),
                      "The end card doesn't say when the next edition comes. \(describe(app))")
        XCTAssertFalse(app.staticTexts["End of this edition"].exists, "The end card still says End of this edition.")
        XCTAssertFalse(app.buttons["Back to the first story"].exists, "The end card still has a second button.")
        tapCenter(more)
        // More of today opens on its first story (not its end, where the morning's edition was).
        XCTAssertTrue(waitOnScreen(app.staticTexts["story-title-0"], in: app, timeout: 10),
                      "More of today didn't open on its first story. \(describe(app))")
        sleep(1)
        snap("12-more-of-today")
    }

    /// Reading on to where a photo's caption is held, a tap on the photo opens gallery mode, and its X, or a tap
    /// on the photo, brings the text back.
    func testGalleryMode() throws {
        let app = launch()
        landAtAPhotoStop(app)
        snap("13-photo-stop")
        // The photo shows between the card above and its caption, low on the screen.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap()
        let close = app.buttons["Close the photo"]
        XCTAssertTrue(close.waitForExistence(timeout: 5), "Tapping the photo didn't open gallery mode. \(describe(app))")
        sleep(1)
        snap("14-gallery")
        close.tap()
        XCTAssertTrue(waitGone(close, timeout: 5), "The X didn't close gallery mode. \(describe(app))")
        // A tap on the photo closes it too (the owner, Dec. 10, 2026).
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap()
        XCTAssertTrue(close.waitForExistence(timeout: 5), "Tapping the photo didn't open gallery mode again. \(describe(app))")
        sleep(1)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap()
        XCTAssertTrue(waitGone(close, timeout: 5), "A tap on the photo didn't close gallery mode. \(describe(app))")
    }

    /// Where a photo's caption is held at its stop, a pinch opens gallery mode at once and zooms the photo:
    /// no tap needed (the owner, Dec. 5, 2026).
    func testPinchAtAPhotoStop() throws {
        let app = launch()
        let state = landAtAPhotoStop(app)
        app.pinch(withScale: 0.6, velocity: -0.8)
        let close = app.buttons["Close the photo"]
        XCTAssertTrue(close.waitForExistence(timeout: 5),
                      "Pinching where the caption stopped didn't open gallery mode. \(describe(app))")
        sleep(1)
        XCTAssertTrue(state.label.contains("zoom 0."), "The pinch didn't zoom the photo out. \(describe(app))")
        snap("15-gallery-pinched")
        close.tap()
        XCTAssertTrue(waitGone(close, timeout: 5), "The X didn't close gallery mode. \(describe(app))")
    }

    /// Opens the first story and reads on, a little at a time, until a photo's caption is held at its stop near
    /// the bottom of the screen. The page no longer lands there (feedback #33, #34), so each drag holds still
    /// before letting go, which leaves no momentum, and is shorter than the stretch the caption holds for.
    @discardableResult
    private func landAtAPhotoStop(_ app: XCUIApplication) -> XCUIElement {
        sleep(1)
        tapCenter(app.staticTexts["story-title-0"])
        XCTAssertTrue(app.staticTexts["story-heading"].waitForExistence(timeout: 10),
                      "The story didn't open. \(describe(app))")
        sleep(1)
        let state = app.staticTexts["motion-state"]
        var stopped = false
        for _ in 0..<40 {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.54))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.4)
            usleep(400_000)
            if state.exists, !state.label.contains("photo stop -") {
                stopped = true
                break
            }
        }
        XCTAssertTrue(stopped, "Reading on didn't reach a photo's stop. \(describe(app))")
        return state
    }

    /// The feedback button takes a note with a screenshot and keeps it.
    func testFeedbackNote() throws {
        let app = launch()
        let button = app.buttons["Feedback"]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No feedback button. \(describe(app))")
        tapWhenReady(button)
        let name = app.descendants(matching: .any).matching(identifier: "feedback-name").firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5), "The feedback sheet didn't open. \(describe(app))")
        XCTAssertFalse(app.buttons["Save"].isEnabled, "An empty note could be saved.")
        let field = app.descendants(matching: .any).matching(identifier: "feedback-note").firstMatch
        field.tap()
        field.typeText("A test note: the photo is cut off.")
        // A note needs a name; Save says so instead of staying grey (the owner, Dec. 14 and 18, 2026). On a slow
        // simulator the typing can still be on its way (Dec. 30, 2026): what each field holds says where it went.
        let typed = Date()
        let atOnce = app.buttons["Save"].isEnabled
        while !app.buttons["Save"].isEnabled && Date().timeIntervalSince(typed) < 10 { usleep(250_000) }
        let on = app.buttons["Save"].isEnabled
        let took = String(format: "%.1f", Date().timeIntervalSince(typed))
        let held = "the note holds “\(field.value ?? "nothing")”, the name “\(name.value ?? "nothing")”"
        print("NOTE Save \(on ? "on" : "off") \(took) s after "
              + "typing (at once: \(atOnce)); \(held)")
        if !on { snap("15-feedback-save-off") }
        XCTAssertTrue(on, "Save didn't come on with a note: \(held). \(describe(app))")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["feedback-needs-name"].waitForExistence(timeout: 3),
                      "Save without a name didn't ask for one. \(describe(app))")
        XCTAssertTrue(field.exists, "A note was saved without a name. \(describe(app))")
        name.tap()
        name.typeText("Test Tester")
        snap("15-feedback")
        app.buttons["Save"].tap()
        XCTAssertTrue(waitGone(field, timeout: 5), "Saving didn't close the feedback sheet. \(describe(app))")
        tapWhenReady(button)
        XCTAssertTrue(app.staticTexts["1 saved note"].waitForExistence(timeout: 5),
                      "The note wasn't kept. \(describe(app))")
        app.buttons["Cancel"].tap()
    }

    /// A photo reframed by hand in a feedback note: one finger moves it, two zoom it, Done brings it back to the
    /// note, which can then be saved without a word written.
    func testReframeInFeedback() throws {
        let app = launch()
        let button = app.buttons["Feedback"]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No feedback button. \(describe(app))")
        tapWhenReady(button)
        let name = app.descendants(matching: .any).matching(identifier: "feedback-name").firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5), "The feedback sheet didn't open. \(describe(app))")
        name.tap()
        name.typeText("Test Tester")
        let reframe = app.buttons["feedback-reframe"]
        XCTAssertTrue(reframe.waitForExistence(timeout: 5), "No button to reframe the photo. \(describe(app))")
        reframe.tap()
        let done = app.buttons["reframe-done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "The reframing screen didn't open. \(describe(app))")
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 50, dy: 80)))
        app.pinch(withScale: 1.5, velocity: 1)
        snap("16-reframe")
        done.tap()
        let kept = app.staticTexts["Reframed. Save to send it and see it this way on this phone."]
        XCTAssertTrue(kept.waitForExistence(timeout: 5), "The photo reframed didn't come back to the note. \(describe(app))")
        XCTAssertTrue(app.buttons["Save"].isEnabled, "A reframed photo couldn't be saved without a note.")
        snap("17-feedback-reframed")
        app.buttons["Save"].tap()
        XCTAssertTrue(waitGone(kept, timeout: 5), "Saving didn't close the feedback sheet. \(describe(app))")
        tapWhenReady(button)
        XCTAssertTrue(app.staticTexts["1 saved note"].waitForExistence(timeout: 5),
                      "The reframed photo's note wasn't kept. \(describe(app))")
        app.buttons["Cancel"].tap()
    }

    /// The edition's name on the masthead opens the reader's editions; one a day makes it the Daily Edition.
    func testYourEditions() throws {
        let app = launch()
        let name = app.buttons["edition-settings"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "No edition name to tap. \(describe(app))")
        tapWhenReady(name)
        let daily = app.buttons["One a day"]
        XCTAssertTrue(daily.waitForExistence(timeout: 5), "The editions sheet didn't open. \(describe(app))")
        XCTAssertTrue(app.switches["edition-reminder-early"].exists, "No reminder for the Early Edition. \(describe(app))")
        snap("18-your-editions")
        daily.tap()
        XCTAssertTrue(app.switches["edition-reminder-daily"].waitForExistence(timeout: 5),
                      "No reminder for the Daily Edition. \(describe(app))")
        app.buttons["edition-settings-done"].tap()
        XCTAssertTrue(waitGone(daily, timeout: 5), "Done didn't close the sheet. \(describe(app))")
        let deadline = Date().addingTimeInterval(5)
        while !name.label.hasPrefix("Daily Edition") && Date() < deadline {
            usleep(250_000)
        }
        XCTAssertTrue(name.label.hasPrefix("Daily Edition"), "The masthead says \(name.label). \(describe(app))")
        snap("19-daily-edition")
    }

    /// A new reader's first launch (onboarding): 8 stories, "How interesting is this?", Back to change an
    /// answer, then their editions, then the edition.
    func testOnboarding() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-still", "-onboarding"]
        app.launch()
        let count = app.staticTexts["onboarding-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 15), "Onboarding didn't open. \(describe(app))")
        XCTAssertTrue(app.staticTexts["onboarding-question"].exists, "No question. \(describe(app))")
        XCTAssertTrue(waitLabel(count, "Story 1 of 8"), "Not 8 stories to rate: \(count.label). \(describe(app))")
        XCTAssertTrue(waitHittable(app.buttons["rate-up"]), "Very can't be tapped. \(describe(app))")
        snap("20-onboarding")
        tapWhenReady(app.buttons["rate-up"])
        XCTAssertTrue(waitLabel(count, "Story 2 of 8"), "Very didn't go on: \(count.label). \(describe(app))")
        tapWhenReady(app.buttons["rate-down"])
        XCTAssertTrue(waitLabel(count, "Story 3 of 8"), "Not really didn't go on: \(count.label). \(describe(app))")
        tapWhenReady(app.buttons["onboarding-back"])
        XCTAssertTrue(waitLabel(count, "Story 2 of 8"), "Back didn't go back: \(count.label). \(describe(app))")
        XCTAssertTrue(app.buttons["rate-down"].isSelected, "The answer given isn't shown. \(describe(app))")
        snap("21-onboarding-back")
        let editions = app.staticTexts["onboarding-editions"]
        for n in 2...8 {
            tapWhenReady(app.buttons["rate-meh"])
            if n < 8 {
                XCTAssertTrue(waitLabel(count, "Story \(n + 1) of 8"), "Somewhat didn't go on. \(describe(app))")
            }
        }
        XCTAssertTrue(editions.waitForExistence(timeout: 5), "No editions step after 8 stories. \(describe(app))")
        snap("22-onboarding-editions")
        app.buttons["edition-settings-done"].tap()
        XCTAssertTrue(app.staticTexts["story-title-0"].waitForExistence(timeout: 10),
                      "No edition after onboarding. \(describe(app))")
        XCTAssertTrue(waitGone(count, timeout: 5), "Onboarding stayed. \(describe(app))")
        snap("23-after-onboarding")
    }

    /// The first-run tutorial, a new reader's: the welcome and the rating step on onboarding's first card, then
    /// on the edition how stories are picked, swiping, opening a story (and the Save and Clip tip in it), and
    /// where to change the editions. A step goes on with Next, or with the reader doing what it shows, through
    /// the spotlight.
    func testTour() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-still", "-onboarding", "-tour"]
        app.launch()
        let title = app.staticTexts["tour-title"]
        let primary = app.buttons["tour-primary"]
        XCTAssertTrue(tourCard(app, "Today’s news, in two short editions", timeout: 15),
                      "The tour's welcome didn't show. \(describe(app))")
        XCTAssertTrue(app.buttons["tour-secondary"].exists, "No way to skip the tour. \(describe(app))")
        snap("24-tour-welcome")
        tapWhenReady(primary)
        XCTAssertTrue(tourCard(app, "What interests you?"), "No rating step. \(describe(app))")
        snap("25-tour-rate")
        // Rating the story, in the spotlight, is the step done.
        let count = app.staticTexts["onboarding-count"]
        tapWhenReady(app.buttons["rate-up"])
        XCTAssertTrue(waitLabel(count, "Story 2 of 8"), "Very didn't go through the spotlight: \(count.label). \(describe(app))")
        XCTAssertTrue(waitGone(title, timeout: 5), "The rating step stayed. \(describe(app))")
        for n in 2...8 {
            tapWhenReady(app.buttons["rate-meh"])
            if n < 8 {
                XCTAssertTrue(waitLabel(count, "Story \(n + 1) of 8"), "Somewhat didn't go on. \(describe(app))")
            }
        }
        let done = app.buttons["edition-settings-done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "No editions step after 8 stories. \(describe(app))")
        done.tap()
        // On the edition.
        XCTAssertTrue(tourCard(app, "How stories are picked", timeout: 10),
                      "The tour didn't go on on the edition. \(describe(app))")
        snap("26-tour-chosen")
        tapWhenReady(primary)
        XCTAssertTrue(tourCard(app, "Swipe for the next story"), "No swipe step. \(describe(app))")
        snap("27-tour-swipe")
        // A swipe on the card in the spotlight moves on, and the step with it.
        let card = app.staticTexts["story-title-0"]
        let start = card.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -app.frame.width * 0.7, dy: 0)))
        XCTAssertTrue(waitOnScreen(app.staticTexts["story-title-1"], in: app, timeout: 5),
                      "Swiping the card in the spotlight didn't move on. \(describe(app))")
        XCTAssertTrue(tourCard(app, "Swipe up to read"), "No swipe-up step. \(describe(app))")
        // Tapping the card opens the story.
        tapCenter(app.staticTexts["story-title-1"])
        XCTAssertTrue(app.staticTexts["story-heading"].waitForExistence(timeout: 10),
                      "Tapping the card in the spotlight didn't open the story. \(describe(app))")
        XCTAssertTrue(tourCard(app, "Save it, or clip it", timeout: 8), "No Save and Clip tip. \(describe(app))")
        snap("28-tour-tip")
        tapWhenReady(primary)
        XCTAssertTrue(waitGone(title, timeout: 5), "Got it didn't close the tip. \(describe(app))")
        drag(app, from: CGVector(dx: 0.5, dy: 0.2), to: CGVector(dx: 0.5, dy: 0.97))
        XCTAssertTrue(waitOnScreen(app.staticTexts["story-title-1"], in: app, timeout: 5),
                      "Pulling down didn't close the story. \(describe(app))")
        // The last step: the edition's name opens Your editions, which is the tour done.
        XCTAssertTrue(tourCard(app, "Change when editions come", timeout: 8), "No last step. \(describe(app))")
        XCTAssertEqual(primary.label, "Start reading")
        snap("29-tour-settings")
        tapWhenReady(app.buttons["edition-settings"])
        let daily = app.buttons["One a day"]
        XCTAssertTrue(daily.waitForExistence(timeout: 5), "The editions sheet didn't open. \(describe(app))")
        done.tap()
        XCTAssertTrue(waitGone(daily, timeout: 5), "Done didn't close the sheet. \(describe(app))")
        sleep(2)
        XCTAssertFalse(title.exists, "The tour came back after its last step. \(describe(app))")
        // "Show the tutorial again" in Your editions: the welcome over the edition, then its steps (no rating).
        tapWhenReady(app.buttons["edition-settings"])
        let again = app.buttons["tour-again"]
        XCTAssertTrue(again.waitForExistence(timeout: 5), "No Show the tutorial again. \(describe(app))")
        again.tap()
        XCTAssertTrue(tourCard(app, "Today’s news, in two short editions", timeout: 8),
                      "Show the tutorial again didn't bring back the welcome. \(describe(app))")
        snap("29b-tour-again")
        tapWhenReady(primary)
        XCTAssertTrue(tourCard(app, "How stories are picked"), "The tour didn't start over. \(describe(app))")
        tapWhenReady(app.buttons["tour-secondary"])
        XCTAssertTrue(waitGone(title, timeout: 5), "Skip didn't end the tour. \(describe(app))")
    }

    /// Waits for the tutorial's card with `heading` on screen.
    private func tourCard(_ app: XCUIApplication, _ heading: String, timeout: TimeInterval = 5) -> Bool {
        let card = app.staticTexts.matching(NSPredicate(format: "identifier == 'tour-title' AND label == %@", heading))
        return card.firstMatch.waitForExistence(timeout: timeout)
    }

    /// Waits up to 5 seconds for an element's label.
    private func waitLabel(_ element: XCUIElement, _ label: String) -> Bool {
        let deadline = Date().addingTimeInterval(5)
        while element.label != label && Date() < deadline {
            usleep(200_000)
        }
        return element.label == label
    }

    /// Whether accessibility says the element can be hit, within 5 seconds: a slow simulator (Intel, Dec. 13, 2026)
    /// still had the first onboarding card's buttons coming in as its count showed.
    private func waitHittable(_ element: XCUIElement) -> Bool {
        let deadline = Date().addingTimeInterval(5)
        while !element.isHittable && Date() < deadline {
            usleep(250_000)
        }
        return element.isHittable
    }

    /// Taps a button once accessibility says it can be hit (up to 5 seconds), at its middle: one run found the
    /// feedback button, drawn over everything, "not hittable" for a moment while the edition settled.
    private func tapWhenReady(_ element: XCUIElement) {
        let deadline = Date().addingTimeInterval(5)
        while !element.isHittable && Date() < deadline {
            usleep(250_000)
        }
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    /// Taps the part of a side card that shows past the card in the middle (it covers most of it).
    private func tapEdge(of card: XCUIElement, in app: XCUIApplication, right: Bool) {
        let x: CGFloat = right ? app.frame.width - 22 : 22
        let origin = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        origin.withOffset(CGVector(dx: x, dy: card.frame.midY)).tap()
    }

    private func waitGone(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if !element.exists { return true }
            usleep(250_000)
        } while Date() < deadline
        return !element.exists
    }

    /// A drag between two points of the screen (as fractions of it).
    private func drag(_ app: XCUIApplication, from: CGVector, to: CGVector) {
        let start = app.coordinate(withNormalizedOffset: from)
        let end = app.coordinate(withNormalizedOffset: to)
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    /// Drags across the photo (above the card) to the next page until `target` is on screen. If a slow
    /// simulator misses the swipe (`current` is still on screen), it tries again; it never swipes past `target`.
    private func swipeLeft(_ app: XCUIApplication, until target: XCUIElement, leaving current: XCUIElement? = nil,
                           attempts: Int = 3) -> Bool {
        for _ in 0..<attempts {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.32))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.32))
            start.press(forDuration: 0.05, thenDragTo: end)
            if waitOnScreen(target, in: app, timeout: 4) {
                return true
            }
            if let current, !onScreen(current, in: app) {
                return false
            }
        }
        return onScreen(target, in: app)
    }

    /// On screen: the element's frame lies within the app's. (`isHittable` isn't used: on some simulators it's
    /// false for visible titles.)
    private func onScreen(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        guard element.exists else { return false }
        let frame = element.frame, screen = app.frame
        return !frame.isEmpty && frame.minX >= screen.minX - 2 && frame.maxX <= screen.maxX + 2
    }

    /// Up or down the screen: some of the element is between its top and bottom.
    private func inView(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        guard element.exists else { return false }
        let frame = element.frame
        return !frame.isEmpty && frame.minY < app.frame.maxY && frame.maxY > app.frame.minY
    }

    private func waitOnScreen(_ element: XCUIElement, in app: XCUIApplication, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if onScreen(element, in: app) { return true }
            usleep(250_000)
        } while Date() < deadline
        return false
    }

    /// Taps the middle of an element by position, which works whether or not the simulator calls it hittable.
    private func tapCenter(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    /// What's on screen, for a failure message: the story titles with where they are, and any alerts.
    private func describe(_ app: XCUIApplication) -> String {
        // The motion's state (debug builds), read before and after the rest, which takes a moment.
        let state = app.staticTexts["motion-state"]
        let before = state.exists ? state.label : "unknown"
        let titles = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'story-title-'"))
            .allElementsBoundByIndex
            .map { "\($0.identifier) at x \(Int($0.frame.minX))" }
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.allElementsBoundByIndex
            .map(\.label)
        let texts = app.staticTexts.allElementsBoundByIndex.prefix(12).map { "“\($0.label)”" }
        let buttons = app.buttons.allElementsBoundByIndex
            .map { "\($0.label) at (\(Int($0.frame.minX)), \(Int($0.frame.minY)))" }
        return "Screen \(Int(app.frame.width))×\(Int(app.frame.height)). Titles: \(titles.joined(separator: ", ")). "
            + "Buttons: \(buttons.joined(separator: ", ")). Text: \(texts.joined(separator: " ")). "
            + "App alerts: \(app.alerts.count). System alerts: \(system.joined(separator: " | ")). "
            + "Motion: \(before); then \(state.exists ? state.label : "unknown")."
    }

    private func snap(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty {
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        }
    }
}
