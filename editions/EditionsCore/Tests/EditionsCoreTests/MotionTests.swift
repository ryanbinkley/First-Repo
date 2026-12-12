import XCTest
@testable import EditionsCore

/// The motion against the mockup's own numbers (edition-logic.js, run in node on its 390 × 844 screen), with
/// the app's edition card since Dec. 5, 2026: 317 by 360, side cards at 70%.
final class MotionTests: XCTestCase {
    let screen = ScreenSize.mockup

    private func assertPose(_ rel: Double, _ x: Double, _ y: Double, _ scale: Double, _ opacity: Double, _ z: Double,
                            file: StaticString = #filePath, line: UInt = #line) {
        let p = Motion.cardPose(rel, on: screen)
        XCTAssertEqual(p.x, x, accuracy: 0.001, "x at \(rel)", file: file, line: line)
        XCTAssertEqual(p.y, y, accuracy: 0.001, "y at \(rel)", file: file, line: line)
        XCTAssertEqual(p.scale, scale, accuracy: 0.0001, "scale at \(rel)", file: file, line: line)
        XCTAssertEqual(p.opacity, opacity, accuracy: 0.0001, "opacity at \(rel)", file: file, line: line)
        XCTAssertEqual(p.z, z, "z at \(rel)", file: file, line: line)
    }

    func testCardPoses() {
        // In the middle, 40 above the bottom; side cards lower, smaller and fainter at the edges; then off.
        assertPose(0, 195, 624, 1, 1, 50)
        assertPose(1, 271.05, 682, 0.7, 0.8, 40)
        assertPose(-1, 118.95, 682, 0.7, 0.8, 40)
        assertPose(2, 531.05, 737.68, 0.7, 0.8, 30)
        assertPose(0.5, 233.025, 638.5, 0.85, 0.9, 45)
        assertPose(-1.5, -11.05, 737.68, 0.7, 0.8, 35)
        // A side card's outer edge is EDGE (8) from the screen's edge.
        let right = Motion.cardPose(1, on: screen)
        XCTAssertEqual(right.x + Motion.cardWidth * right.scale / 2, screen.width - 8, accuracy: 0.001)
    }

    func testDurations() {
        XCTAssertEqual(Motion.swipeDuration(from: 0, to: -390, width: 390), 1.0, accuracy: 1e-9)
        XCTAssertEqual(Motion.swipeDuration(from: -300, to: -390, width: 390), 0.25, accuracy: 1e-9)
        XCTAssertEqual(Motion.openDuration(from: 0.5, to: 1), 0.41, accuracy: 1e-9)
        XCTAssertEqual(Motion.openDuration(from: 0.95, to: 1), 0.14, accuracy: 1e-9)
        XCTAssertEqual(Motion.storySwipeDuration(from: -150, to: -390, width: 390), 0.42 * 240 / 390, accuracy: 1e-9)
        XCTAssertEqual(Motion.storySwipeDuration(from: -380, to: -390, width: 390), 0.16, accuracy: 1e-9)
    }

    func testOpeningAndTheLead() {
        XCTAssertEqual(Motion.cardTop(screen), 444)
        XCTAssertEqual(Motion.lead(screen), 388)
        let closed = Motion.window(0, bottom: 884, on: screen)
        XCTAssertEqual(closed, Motion.Window(x: 36.5, y: 444, width: 317, height: 360, storyAlpha: 0))
        let open = Motion.window(1, bottom: 884, on: screen)
        XCTAssertEqual(open, Motion.Window(x: 14, y: 56, width: 362, height: 828, storyAlpha: 1))
        let half = Motion.window(0.5, bottom: 884, on: screen)
        XCTAssertEqual(half.x, 25.25, accuracy: 1e-9)
        XCTAssertEqual(half.y, 250, accuracy: 1e-9)
        XCTAssertEqual(half.width, 339.5, accuracy: 1e-9)
        XCTAssertEqual(Motion.window(0.08, bottom: 884, on: screen).storyAlpha, 0.5, accuracy: 1e-9)

        XCTAssertEqual(Motion.mastheadFade(0.25), 0.5, accuracy: 1e-9)
        XCTAssertEqual(Motion.cardsAlpha(0.1), 0.5, accuracy: 1e-9)
        XCTAssertEqual(Motion.storyBackground(0.1), 0)
        XCTAssertEqual(Motion.storyBackground(0.4), 0.5, accuracy: 1e-9)

        // Let go part way into the lead: under 60% of it, the story closes; over, it settles open.
        XCTAssertEqual(Motion.settle(100, lead: 448), 0)
        XCTAssertEqual(Motion.settle(300, lead: 448), 448)
        XCTAssertEqual(Motion.settleDuration(from: 300, to: 448, lead: 448), 0.82 * 148 / 448, accuracy: 1e-9)
        XCTAssertEqual(Motion.settleDuration(from: 440, to: 448, lead: 448), 0.82 * 0.3, accuracy: 1e-9)
    }

    /// Feedback #56, #58: a thumb swiping across the edition that starts a little upward moves between stories;
    /// it used to open the story. Only a clearly upward swipe opens it, and one that turns across stops opening.
    func testASwipeAcrossThatStartsUpwardIsSideways() {
        XCTAssertEqual(Motion.swipeAxis(tx: -7, ty: -8), .sideways)
        XCTAssertEqual(Motion.swipeAxis(tx: 6, ty: -7), .sideways)
        XCTAssertEqual(Motion.swipeAxis(tx: -3, ty: -9), .up)
        XCTAssertEqual(Motion.swipeAxis(tx: 0, ty: -8), .up)
        XCTAssertEqual(Motion.swipeAxis(tx: 2, ty: 9), .down)
        XCTAssertEqual(Motion.swipeAxis(tx: -8, ty: 0), .sideways)
        // Turned across: far enough, and further across than up.
        XCTAssertTrue(Motion.turnsSideways(tx: -40, ty: -20))
        XCTAssertFalse(Motion.turnsSideways(tx: -20, ty: -5))
        XCTAssertFalse(Motion.turnsSideways(tx: -60, ty: -100))
    }

    func testSwipingInAStory() {
        XCTAssertEqual(Motion.incomingCardSteps(0), 1.5)
        XCTAssertEqual(Motion.incomingCardSteps(0.5), 0.75)
        XCTAssertEqual(Motion.incomingCardSteps(1), 0)
    }

    func testTheEndOfAStory() {
        // The Rabbit Hole at 5000 in the column, 380 tall: the photo fades from 4920 to 5220; at 5380 the
        // reader is on the edition.
        XCTAssertEqual(Motion.photoAlpha(scroll: 4900, endTop: 5000, endHeight: 380), 1)
        XCTAssertEqual(Motion.photoAlpha(scroll: 5070, endTop: 5000, endHeight: 380), 0.5, accuracy: 1e-9)
        XCTAssertEqual(Motion.photoAlpha(scroll: 5220, endTop: 5000, endHeight: 380), 0)
        XCTAssertFalse(Motion.pastTheEnd(scroll: 5379, endTop: 5000, endHeight: 380))
        XCTAssertTrue(Motion.pastTheEnd(scroll: 5380, endTop: 5000, endHeight: 380))
    }

    func testATapClosesGalleryModeAMoveDoesNot() {
        XCTAssertTrue(Motion.closesGallery(dx: 2, dy: -3, seconds: 0.12, pinched: false))
        XCTAssertFalse(Motion.closesGallery(dx: 14, dy: 0, seconds: 0.12, pinched: false), "a short move")
        XCTAssertFalse(Motion.closesGallery(dx: 0, dy: 0, seconds: 0.8, pinched: false), "a press, held")
        XCTAssertFalse(Motion.closesGallery(dx: 1, dy: 1, seconds: 0.2, pinched: true), "the end of a pinch")
    }

    func testPhotoStops() {
        // A gap at 2000 in the column, its caption 80 tall: the caption lands (its bottom 110 above the bottom
        // of the 844 screen, 480 behind the card above) with the page at 2000 - (844 - 110 - 80 - 480).
        XCTAssertEqual(Motion.photoStop(gapTop: 2000, captionHeight: 80, on: screen), 1826)
        XCTAssertEqual(Motion.photoStop(gapTop: 2000, captionHeight: 120, on: screen), 1866)
    }

    func testTheRabbitHole() {
        // It rests centered: (844 - 380) / 2 = 232 from the top; a tall one at the story's top.
        XCTAssertEqual(Motion.rabbitHoleStop(height: 380, on: screen), 232)
        XCTAssertEqual(Motion.rabbitHoleStop(height: 800, on: screen), 56)
        XCTAssertEqual(Motion.restAt(endTop: 5000, height: 380, on: screen), 4768)
        // One swipe on from where it lands carries on to the next story: 40 points past its landing, or past
        // where a tall one's bottom shows.
        XCTAssertEqual(Motion.carryOnAt(endTop: 5000, height: 380, on: screen), 4808)
        XCTAssertEqual(Motion.carryOnAt(endTop: 5000, height: 900, on: screen), 5136)
        XCTAssertLessThan(Motion.carryOnAt(endTop: 5000, height: 380, on: screen), 5380)

        // Coming up from the bottom: folded at the bottom edge, half open 194 points up, open from 456 up.
        let atBottom = Motion.rabbitHoleFold(top: 844, height: 380, on: screen)
        XCTAssertEqual(atBottom, Motion.Fold(amount: 1, flap: .bottom, sheetHeight: 380, offset: 0))
        XCTAssertEqual(Motion.rabbitHoleFold(top: 650, height: 380, on: screen)?.amount ?? -1, 0.5, accuracy: 1e-9)
        XCTAssertNil(Motion.rabbitHoleFold(top: 456, height: 380, on: screen))
        XCTAssertNil(Motion.rabbitHoleFold(top: 232, height: 380, on: screen))
        XCTAssertNil(Motion.rabbitHoleFold(top: 900, height: 380, on: screen))
        // Leaving: folding away once its bottom is above the middle of the screen.
        let leaving = Motion.rabbitHoleFold(top: -100, height: 380, on: screen)
        XCTAssertEqual(leaving?.flap, .top)
        XCTAssertEqual(leaving?.amount ?? -1, 142.0 / 270.0, accuracy: 1e-9)
        XCTAssertEqual(leaving?.sheetHeight, 380)
        XCTAssertEqual(leaving?.offset, 0)
    }

    func testFoldAngles() {
        XCTAssertEqual(Motion.foldAngles(0), Motion.FoldAngles(half: 0, flap: 0, lift: 0, crease: 0))
        let quarter = Motion.foldAngles(0.25)
        XCTAssertEqual(quarter.flap, 88.5, accuracy: 1e-9)
        XCTAssertEqual(quarter.half, 0)
        XCTAssertEqual(quarter.crease, 0.09, accuracy: 1e-9)
        XCTAssertEqual(Motion.foldAngles(0.5), Motion.FoldAngles(half: 0, flap: 177, lift: 0, crease: 0.09))
        XCTAssertEqual(Motion.foldAngles(1), Motion.FoldAngles(half: 174, flap: 177, lift: 1, crease: 0.09))
    }

    func testEasing() {
        XCTAssertEqual(Motion.ease(0.25), 0.125, accuracy: 1e-12)
        XCTAssertEqual(Motion.ease(0.75), 0.875, accuracy: 1e-12)
        XCTAssertEqual(Motion.easeOut(0.5), 0.875, accuracy: 1e-12)
        XCTAssertEqual(Motion.easeOut(1), 1)
    }

    /// A repeatable random sequence (SplitMix64).
    struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    func testDriftStaysInsideTheFrame() {
        let photo = Photo(src: "demo:1", width: 1600, height: 1067, kind: .scene, roi: [0.2, 0.2, 0.8, 0.8])
        let frame = Framing.frame(photo, on: screen)
        var rng = Seeded(state: 42)
        for quiet in [false, true] {
            var pose: Motion.Pose? = nil
            for _ in 0..<300 {
                let next = Motion.drift(quiet: quiet, from: pose, frame: frame, using: &rng)
                let k = quiet ? 0.3 : 1
                XCTAssertGreaterThanOrEqual(next.x, min(frame.driftXMin, 0) * k - 1e-9)
                XCTAssertLessThanOrEqual(next.x, max(frame.driftXMax, 0) * k + 1e-9)
                XCTAssertGreaterThanOrEqual(next.y, min(frame.driftYMin, 0) * k - 1e-9)
                XCTAssertLessThanOrEqual(next.y, max(frame.driftYMax, 0) * k + 1e-9)
                XCTAssertGreaterThanOrEqual(next.s, 1)
                XCTAssertLessThanOrEqual(next.s, quiet ? 1.025 : 1.04)
                if let pose {
                    // Constant, slow steps: quiet photos 3 points, scenes 14 to 22.
                    let d = hypot(next.x - pose.x, (next.y - pose.y) / 0.6)
                    XCTAssertLessThanOrEqual(d, quiet ? 3 + 1e-9 : 22 + 1e-9)
                }
                pose = next
            }
        }
        // Halfway along a leg, drawn linearly.
        let a = Motion.Pose(s: 1, x: 0, y: 0, h: 0), b = Motion.Pose(s: 1.02, x: 10, y: -4, h: 1)
        XCTAssertEqual(a.toward(b, 0.5), Motion.Pose(s: 1.01, x: 5, y: -2, h: 1))
    }
}
