import XCTest
@testable import EditionsCore

/// The iPad's landscape layout, checked against the owner's working mockup (1180 by 820, Dec. 13, 2026).
final class PadLayoutTests: XCTestCase {
    let pad = PadLayout(screen: PadLayout.design)

    /// Landscape iPads get it, full screen; portrait, Split View and phones keep the phone's layout.
    func testFits() {
        XCTAssertTrue(PadLayout.fits(ScreenSize(width: 1180, height: 820)))   // iPad Air 11"
        XCTAssertTrue(PadLayout.fits(ScreenSize(width: 1133, height: 744)))   // iPad mini
        XCTAssertTrue(PadLayout.fits(ScreenSize(width: 1376, height: 1032)))  // iPad Pro 13"
        XCTAssertFalse(PadLayout.fits(ScreenSize(width: 820, height: 1180)))  // portrait
        XCTAssertFalse(PadLayout.fits(ScreenSize(width: 694, height: 820)))   // Split View, half
        XCTAssertFalse(PadLayout.fits(ScreenSize(width: 1032, height: 1032))) // a square window
        XCTAssertFalse(PadLayout.fits(ScreenSize(width: 874, height: 402)))   // a phone on its side
        XCTAssertFalse(PadLayout.fits(.mockup))
    }

    /// The mockup's places: the card in front 400 wide, 56 from the right edge, halfway down; the details
    /// card at 40, 400 wide; the story's column from 464, its cards 680 wide; the window 680 by 440 at 136.
    func testMockupPlaces() {
        XCTAssertEqual(pad.k, 1)
        XCTAssertEqual(pad.cardWidth, 400, accuracy: 1e-9)
        XCTAssertEqual(pad.deckX + pad.cardWidth / 2, 1124, accuracy: 1e-9)
        XCTAssertEqual(pad.deckY, 410)
        XCTAssertEqual(pad.infoCard, PadRect(x: 40, y: 40, width: 400, height: 740))
        XCTAssertEqual(pad.columnX, 464)
        XCTAssertEqual(pad.storyCardWidth, 680)
        XCTAssertEqual(pad.window, PadRect(x: 464, y: 136, width: 680, height: 440))
        XCTAssertEqual(pad.captionStop, 588)
        XCTAssertEqual(pad.gapHeight, 580)
        XCTAssertEqual(pad.firstCardMinHeight, 800)
        // The deck's left edge keeps clear of the details card.
        XCTAssertGreaterThan(pad.deckLeft, pad.infoCard.maxX)
    }

    /// Bigger iPads scale it by the smaller of the two ratios; the window stays on screen.
    func testScales() {
        let big = PadLayout(screen: ScreenSize(width: 1376, height: 1032))
        XCTAssertEqual(big.k, 1376.0 / 1180.0, accuracy: 1e-9)
        XCTAssertLessThan(big.window.maxY + 80, 1032)
        XCTAssertGreaterThan(big.window.y, 0)
        let mini = PadLayout(screen: ScreenSize(width: 1133, height: 744))
        XCTAssertEqual(mini.k, 744.0 / 820.0, accuracy: 1e-9)
        XCTAssertLessThan(mini.captionStop + 60, 744)
        XCTAssertGreaterThan(mini.deckLeft, mini.infoCard.maxX)
    }

    /// Upright, in a straight column: smaller and fainter away from the front, gone two and a half away.
    func testCardPoses() {
        let front = pad.cardPose(0)
        XCTAssertEqual(front.y, 410)
        XCTAssertEqual(front.scale, 1)
        XCTAssertEqual(front.opacity, 1)
        let below = pad.cardPose(1)
        XCTAssertEqual(below.y, 410 + pad.deckStep)
        XCTAssertEqual(below.scale, 0.82, accuracy: 1e-9)
        XCTAssertEqual(below.opacity, 0.75, accuracy: 1e-9)
        XCTAssertLessThan(below.z, front.z)
        XCTAssertEqual(pad.cardPose(-1).y, 410 - pad.deckStep)
        XCTAssertEqual(pad.cardPose(2.5).opacity, 0)
        XCTAssertEqual(pad.cardPose(3).scale, 0.6)
    }

    /// Up past 70 points (or a flick) is the next story, down the previous; less springs back.
    func testDeckSteps() {
        XCTAssertEqual(pad.step(drag: -80, velocity: 0), 1)
        XCTAssertEqual(pad.step(drag: 80, velocity: 0), -1)
        XCTAssertEqual(pad.step(drag: -30, velocity: -600), 1)
        XCTAssertEqual(pad.step(drag: 30, velocity: 0), 0)
        XCTAssertEqual(PadLayout.rubberBand(90, atStart: true, atEnd: false), 30)
        XCTAssertEqual(PadLayout.rubberBand(90, atStart: false, atEnd: false), 90)
        XCTAssertEqual(PadLayout.rubberBand(-90, atStart: false, atEnd: true), -30)
    }

    /// The window shows the photo whose break is nearest its middle.
    func testPhotoIndex() {
        XCTAssertEqual(pad.photoIndex(gapMids: []), 0)
        XCTAssertEqual(pad.photoIndex(gapMids: [900, 1800]), 0)
        XCTAssertEqual(pad.photoIndex(gapMids: [-300, 600]), 1)
        XCTAssertEqual(pad.photoIndex(gapMids: [-900, 100, 800]), 1)
    }

    /// A landscape photo whose subject fits covers the screen, its subject moved into the open part left of
    /// the deck; one whose subject is too big for it is shown smaller over a blurred copy; a map is whole.
    func testFraming() {
        let open = PadRect(x: 0, y: 100, width: pad.deckLeft, height: 620)
        let small = Photo(src: "demo:1", width: 1600, height: 1067, roi: [0.55, 0.3, 0.75, 0.6])
        let f = PadFraming.frame(small, box: pad.screen, open: open)
        XCTAssertTrue(f.fillsScreen)
        XCTAssertLessThanOrEqual(f.x, 0)
        XCTAssertGreaterThanOrEqual(f.x + f.width, 1180 - 1e-9)
        XCTAssertLessThanOrEqual(f.y, 0)
        XCTAssertGreaterThanOrEqual(f.y + f.height, 820 - 1e-9)
        // Zoomed in just enough to bring the subject into the open part, left of the deck.
        XCTAssertLessThanOrEqual(f.x + 0.75 * f.width, pad.deckLeft + 0.5)
        XCTAssertGreaterThanOrEqual(f.x + 0.55 * f.width, -0.5)
        XCTAssertLessThanOrEqual(f.scale, 1180.0 / 1600.0 * 1.6 * 1.05)
        // A subject too wide for the open part: smaller, over the blurred copy, moved left as far as it goes.
        let wide = Photo(src: "demo:6", width: 1600, height: 1067, roi: [0.1, 0.2, 0.95, 0.8])
        let v = PadFraming.frame(wide, box: pad.screen, open: open)
        XCTAssertFalse(v.fillsScreen)
        XCTAssertEqual(v.x, 0, accuracy: 1e-9)

        let tall = Photo(src: "demo:2", width: 1067, height: 1600, roi: [0.1, 0.05, 0.9, 0.95])
        let g = PadFraming.frame(tall, box: pad.screen, open: open)
        XCTAssertFalse(g.fillsScreen)
        XCTAssertLessThanOrEqual(g.height, 820 + 1e-9)
        XCTAssertGreaterThanOrEqual(g.y, -1e-9)

        let map = Photo(src: "demo:3", width: 1000, height: 1000, whole: true)
        let m = PadFraming.frame(map, box: ScreenSize(width: 680, height: 440))
        XCTAssertEqual(m.height, 440, accuracy: 1e-9)
        XCTAssertEqual(m.x, 120, accuracy: 1e-9)
        XCTAssertTrue(m.whole)
    }

    /// In the story's window, a landscape photo fills it.
    func testWindowFraming() {
        let w = pad.window
        let p = Photo(src: "demo:4", width: 1600, height: 1067, roi: [0.3, 0.2, 0.7, 0.8])
        let f = PadFraming.frame(p, box: ScreenSize(width: w.width, height: w.height))
        XCTAssertTrue(f.fillsScreen)
        XCTAssertEqual(f.width, 680, accuracy: 1e-6)
    }

    /// Plain bars in the file are left out: the picture inside them is framed.
    func testBarsLeftOut() {
        let p = Photo(src: "demo:5", width: 1600, height: 1600, roi: [0.3, 0.3, 0.7, 0.7], content: [0, 0.2, 1, 0.8])
        let f = PadFraming.frame(p, box: ScreenSize(width: 680, height: 440))
        XCTAssertEqual(f.crop, [0, 0.2, 1, 0.8])
    }
}
