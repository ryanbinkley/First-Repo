import XCTest
@testable import EditionsCore

/// Story-mode measurements, checked against the mockup's 844-point screen.
final class StoryGeometryTests: XCTestCase {
    let g = StoryGeometry(screen: .mockup)

    /// Feedback #52: The Rabbit Hole comes on screen as the author card's bottom reaches the middle of the
    /// screen (two-thirds of the way up after feedback #48, three-quarters from round 29). On the owner's
    /// 912-point screen, at 456.
    func testEndGap() {
        XCTAssertEqual(g.endGap, 422)
        XCTAssertEqual(g.screen.height - g.endGap, 422)
        XCTAssertEqual(StoryGeometry(screen: ScreenSize(width: 420, height: 912)).endGap, 456)
    }

    /// Round 30: it lands centered on the screen; a very tall one just below the top. Feedback #53: the page
    /// holds only a tenth of a second there, so the next swipe goes on at once (it was a second).
    func testRabbitHoleRestsCentered() {
        XCTAssertEqual(g.rabbitHoleRestTop(height: 380), 232)
        XCTAssertEqual(g.rabbitHoleRestTop(height: 180), 332)
        XCTAssertEqual(g.rabbitHoleRestTop(height: 700), 72)
        XCTAssertEqual(g.rabbitHoleRestTop(height: 900), StoryGeometry.top)
        XCTAssertEqual(StoryGeometry.restSeconds, 0.1)
        XCTAssertEqual(Motion.restSeconds, StoryGeometry.restSeconds)
    }

    func testGapBetweenCards() {
        XCTAssertEqual(g.gapTotal, 764)
    }
}
