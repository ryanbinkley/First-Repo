import XCTest

/// Walks the app on its demo stories and saves a screenshot of each step. CI sets SCREENSHOT_DIR (through
/// TEST_RUNNER_SCREENSHOT_DIR) and uploads the pictures with the build.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testEditionAndStory() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()

        let first = app.staticTexts["story-title-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 15), "The edition's first story didn't appear")
        XCTAssertFalse(app.staticTexts["missing-fonts"].exists,
                       "adn.com's fonts didn't load: \(app.staticTexts["missing-fonts"].label)")
        // The card sits in the lower part of the screen, under the photo (the mockup: its top 340 points above
        // the bottom), so the headline can't be up under the masthead.
        XCTAssertGreaterThan(first.frame.minY, app.frame.height * 0.4,
                             "The headline is too high: the card has stretched up the screen")
        sleep(1)
        snap("01-edition")

        // Sideways to the next story.
        let second = app.staticTexts["story-title-1"]
        XCTAssertTrue(swipeLeft(app, until: second, leaving: first),
                      "Swiping didn't reach the second story. \(describe(app))")
        sleep(1)
        snap("02-edition-next")

        // Save it, then open it.
        let saves = app.buttons.matching(NSPredicate(format: "label == 'Save to your Saved Edition'"))
        if let save = saves.allElementsBoundByIndex.first(where: { onScreen($0, in: app) }) {
            tapCenter(save)
        }
        tapCenter(second)
        XCTAssertTrue(app.staticTexts["story-heading"].waitForExistence(timeout: 5), "The story didn't open")
        sleep(1)
        snap("03-story")

        // Read on: text, then the next photo in its gap.
        app.swipeUp()
        sleep(1)
        snap("04-story-text")
        for _ in 0..<3 { app.swipeUp() }
        sleep(1)
        snap("05-story-further")
        for _ in 0..<12 { app.swipeUp(velocity: .fast) }
        sleep(1)
        snap("06-story-end")
    }

    func testEndOfTheEdition() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()

        XCTAssertTrue(app.staticTexts["story-title-0"].waitForExistence(timeout: 15))
        let more = app.buttons["More of today"]
        XCTAssertTrue(swipeLeft(app, until: more, attempts: 14),
                      "No end of the edition after its eight stories. \(describe(app))")
        sleep(1)
        snap("07-edition-end")
        tapCenter(more)
        // More of today opens on its first story (not its end, where the morning's pager was).
        XCTAssertTrue(waitOnScreen(app.staticTexts["story-title-0"], in: app, timeout: 10),
                      "More of today didn't open on its first story. \(describe(app))")
        sleep(1)
        snap("08-more-of-today")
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

    /// On screen: the element's frame lies within the app's. (Paging keeps the pages either side in the
    /// hierarchy, just off screen. `isHittable` isn't used: on some simulators it's false for visible titles.)
    private func onScreen(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        guard element.exists else { return false }
        let frame = element.frame, screen = app.frame
        return !frame.isEmpty && frame.minX >= screen.minX - 2 && frame.maxX <= screen.maxX + 2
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
            + "App alerts: \(app.alerts.count). System alerts: \(system.joined(separator: " | "))."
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
