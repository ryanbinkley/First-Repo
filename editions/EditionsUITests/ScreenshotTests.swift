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
        sleep(1)
        snap("01-edition")

        // Sideways to the next story.
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["story-title-1"].waitForExistence(timeout: 5))
        sleep(1)
        snap("02-edition-next")

        // Save it, then open it.
        let save = app.buttons["Save to your Saved Edition"].firstMatch
        if save.waitForExistence(timeout: 3) && save.isHittable {
            save.tap()
        }
        app.staticTexts["story-title-1"].tap()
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
        for _ in 0..<8 { app.swipeLeft() }
        let more = app.buttons["More of today"]
        XCTAssertTrue(more.waitForExistence(timeout: 5), "No end of the edition after its eight stories")
        sleep(1)
        snap("07-edition-end")
        more.tap()
        XCTAssertTrue(app.staticTexts["story-title-0"].waitForExistence(timeout: 5))
        sleep(1)
        snap("08-more-of-today")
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
