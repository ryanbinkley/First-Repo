import XCTest
@testable import EditionsCore

/// The phone's photo analysis (a port of the mockup's analyze3.py and editions.py's caption rule), on made-up
/// detections: no photos.
final class PhotoAnalysisTests: XCTestCase {
    typealias Face = Detections.Face

    private func photo(_ caption: String = "") -> Photo {
        Photo(src: "https://example.com/a.jpg", caption: caption)
    }

    func testNoFacesNoMapKeepsTheMiddle() {
        let p = PhotoAnalysis.analyze(photo(), Detections())
        XCTAssertEqual(p.kind, .scene)
        XCTAssertEqual(p.roi, [0.15, 0.15, 0.85, 0.85])
        XCTAssertEqual(p.why.first, "no faces")
        XCTAssertTrue(p.why.contains { $0.contains("middle 70%") })
    }

    func testOnePersonInFocus() {
        let face = Face(x: 0.45, y: 0.2, w: 0.1, h: 0.15)
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: [face]))
        XCTAssertEqual(p.kind, .subject)
        XCTAssertTrue(p.solo)
        XCTAssertEqual(p.anchorX!, 0.5, accuracy: 1e-9)
        XCTAssertEqual(p.anchorY!, 0.275, accuracy: 1e-9)
        // Head and shoulders, padded: x 0.45 - 0.07 - 0.04, y 0.2 - 0.075 - 0.04, to x 0.62 + 0.04, y 0.53 + 0.04.
        let expected: [Double] = [0.34, 0.085, 0.66, 0.57]
        for (a, b) in zip(p.roi, expected) { XCTAssertEqual(a, b, accuracy: 1e-9) }
        XCTAssertTrue(p.why.contains("one person in focus: centered on their face"))
    }

    func testBlurredAndBehindFacesStayOutOfTheGroup() {
        let main = Face(x: 0.4, y: 0.2, w: 0.1, h: 0.15, sharpness: 100)
        let blurred = Face(x: 0.7, y: 0.2, w: 0.1, h: 0.15, sharpness: 20)
        let behind = Face(x: 0.52, y: 0.15, w: 0.07, h: 0.1, sharpness: 90)
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: [blurred, main, behind]))
        XCTAssertTrue(p.solo)
        XCTAssertEqual(p.anchorX!, 0.45, accuracy: 1e-9)
        XCTAssertTrue(p.why[0].contains("left out: blurred, behind them"), p.why[0])
    }

    func testAGroupSideBySide() {
        let a = Face(x: 0.2, y: 0.2, w: 0.1, h: 0.15, sharpness: 100)
        let b = Face(x: 0.6, y: 0.24, w: 0.09, h: 0.14, sharpness: 80)
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: [b, a]))
        XCTAssertEqual(p.kind, .subject)
        XCTAssertFalse(p.solo)
        XCTAssertEqual(p.anchorX!, (0.2 + 0.69) / 2, accuracy: 1e-9)
        XCTAssertEqual(p.groupWidth, 0.49, accuracy: 1e-9)
        // The main person: the bigger, sharper face.
        XCTAssertEqual(p.mainX!, 0.25, accuracy: 1e-9)
    }

    func testTheCaptionPicksTheMainPersonOnlyInATie() {
        let left = Face(x: 0.2, y: 0.2, w: 0.09, h: 0.14, sharpness: 90)
        let right = Face(x: 0.6, y: 0.2, w: 0.1, h: 0.15, sharpness: 100)
        let named = PhotoAnalysis.analyze(photo("Jane Doe, left, talks with John Roe on Monday."),
                                          Detections(faces: [left, right]))
        XCTAssertEqual(named.mainX!, 0.245, accuracy: 1e-9)
        XCTAssertTrue(named.why.last!.contains("at left: they're the main person"))

        // A place given after "with" is someone else's.
        let other = PhotoAnalysis.analyze(photo("Jane Doe talks with John Roe, left, on Monday."),
                                          Detections(faces: [left, right]))
        XCTAssertEqual(other.mainX!, 0.65, accuracy: 1e-9)

        // The photo's main subject is clearly bigger: it wins.
        let big = Face(x: 0.6, y: 0.2, w: 0.14, h: 0.2, sharpness: 100)
        let small = Face(x: 0.2, y: 0.2, w: 0.09, h: 0.14, sharpness: 100)
        let wins = PhotoAnalysis.analyze(photo("Jane Doe, left, talks with John Roe."), Detections(faces: [small, big]))
        XCTAssertEqual(wins.mainX!, 0.67, accuracy: 1e-9)
        XCTAssertTrue(wins.why.last!.contains("clearly bigger"))
    }

    func testCaptionPlaces() {
        XCTAssertEqual(PhotoAnalysis.captionPlace("Brooke Rollins, left, is joined by Robert Kennedy."), "left")
        XCTAssertEqual(PhotoAnalysis.captionPlace("Mary Peltola (far right) speaks."), "far right")
        XCTAssertNil(PhotoAnalysis.captionPlace("Anthony Porter leads a group including Edgar Vera (left)."))
        XCTAssertNil(PhotoAnalysis.captionPlace("A moose crosses the road."))
    }

    func testSmallFacesLowFacesAndCrowdsAreScenes() {
        let tiny = PhotoAnalysis.analyze(photo(), Detections(faces: [Face(x: 0.5, y: 0.3, w: 0.02, h: 0.03)]))
        XCTAssertEqual(tiny.kind, .scene)
        XCTAssertTrue(tiny.why[0].contains("too small"))

        let low = PhotoAnalysis.analyze(photo(), Detections(faces: [Face(x: 0.5, y: 0.8, w: 0.1, h: 0.15)]))
        XCTAssertEqual(low.kind, .scene)
        XCTAssertTrue(low.why[0].contains("low in the frame"))

        let crowd = (0..<6).map { Face(x: 0.1 + Double($0) * 0.13, y: 0.3, w: 0.06, h: 0.09) }
        let many = PhotoAnalysis.analyze(photo(), Detections(faces: crowd))
        XCTAssertEqual(many.kind, .scene)
        XCTAssertTrue(many.why[0].contains("a crowd"))
    }

    func testASceneKeepsWhereTheEyeGoesAtItsBreadth() {
        // A 10 by 10 map, bright around column 8, row 3.
        var map = [Double](repeating: 0.1, count: 100)
        for y in 2...4 { for x in 7...9 { map[y * 10 + x] = 1 } }
        let p = PhotoAnalysis.analyze(photo(), Detections(saliency: map, columns: 10, rows: 10))
        XCTAssertEqual(p.kind, .scene)
        // At least 70% of the width (against the right edge) and half the height, padded.
        XCTAssertEqual(p.roi[2], 1, accuracy: 1e-9)
        XCTAssertEqual(p.roi[0], 0.26, accuracy: 1e-9)
        XCTAssertGreaterThanOrEqual(p.roi[3] - p.roi[1], 0.5)
        XCTAssertGreaterThan(p.anchorX!, 0.7)
        XCTAssertLessThan(p.anchorY!, 0.5)
    }

    func testATextureFillsTheScreen() {
        let even = PhotoAnalysis.analyze(photo(), Detections(edges: [Double](repeating: 0.2, count: 24)))
        XCTAssertTrue(even.fill)
        var patchy = [Double](repeating: 0.02, count: 24)
        patchy[5] = 0.9
        XCTAssertFalse(PhotoAnalysis.analyze(photo(), Detections(edges: patchy)).fill)
    }

    func testSharpnessAndEdges() {
        let n = 64
        let flat = [UInt8](repeating: 128, count: n * n)
        let checks: [UInt8] = (0..<(n * n)).map { ($0 / n + $0 % n) % 2 == 0 ? 0 : 255 }
        XCTAssertEqual(PhotoAnalysis.sharpness(gray: flat, size: n), 0, accuracy: 1e-9)
        XCTAssertGreaterThan(PhotoAnalysis.sharpness(gray: checks, size: n), 1000)

        XCTAssertEqual(PhotoAnalysis.edgeGrid(gray: flat, width: n, height: n), [Double](repeating: 0, count: 24))
        // One sharp vertical line down the left: edges only in the left column of cells.
        let line: [UInt8] = (0..<(n * n)).map { $0 % n < 5 ? 0 : 255 }
        let grid = PhotoAnalysis.edgeGrid(gray: line, width: n, height: n)
        XCTAssertGreaterThan(grid[0], 0)
        XCTAssertEqual(grid[1], 0)
        XCTAssertEqual(grid[6], grid[0], accuracy: 0.05)
    }

    func testFramingSaysWhy() {
        let face = Face(x: 0.45, y: 0.2, w: 0.1, h: 0.15)
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: [face]))
        let why = Framing.reasons(p, on: .mockup)
        XCTAssertTrue(why.contains("centered on the person's face"), why.joined(separator: " | "))
        XCTAssertTrue(why.contains { $0.contains("fill zoom") })
        // Explaining doesn't change the framing.
        var lines: [String] = []
        XCTAssertEqual(Framing.frame(p, on: .mockup, layout: .edition(.mockup), why: &lines),
                       Framing.frame(p, on: .mockup, layout: .edition(.mockup)))
    }
}
