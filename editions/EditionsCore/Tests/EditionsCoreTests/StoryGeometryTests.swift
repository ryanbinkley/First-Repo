import XCTest
@testable import EditionsCore

/// Story-mode measurements, checked against the mockup's 844-point screen.
final class StoryGeometryTests: XCTestCase {
    let g = StoryGeometry(screen: .mockup)

    /// Feedback #48: The Rabbit Hole comes on screen as the author card's bottom is two-thirds of the way up
    /// (three-quarters since round 29).
    func testEndGap() {
        XCTAssertEqual(g.endGap, 563)
        XCTAssertEqual(g.screen.height - g.endGap, 281)
    }

    /// Round 30: it rests centered on the screen; a very tall one rests just below the top.
    func testRabbitHoleRestsCentered() {
        XCTAssertEqual(g.rabbitHoleRestTop(height: 380), 232)
        XCTAssertEqual(g.rabbitHoleRestTop(height: 180), 332)
        XCTAssertEqual(g.rabbitHoleRestTop(height: 700), 72)
        XCTAssertEqual(g.rabbitHoleRestTop(height: 900), StoryGeometry.top)
        XCTAssertEqual(StoryGeometry.restSeconds, 1.0)
    }

    func testGapBetweenCards() {
        XCTAssertEqual(g.gapTotal, 764)
    }
}
