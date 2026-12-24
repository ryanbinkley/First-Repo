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

    /// The mockup's places: the card in front 56 from the right edge, halfway down, 240 wide (the mockup's 400,
    /// 40% smaller: the owner, Dec. 14, 2026); the details card at 40, 400 wide; the story's column from 464,
    /// its cards 680 wide; the window 680 by 440 at 136.
    func testMockupPlaces() {
        XCTAssertEqual(pad.k, 1)
        XCTAssertEqual(pad.cardWidth, 240, accuracy: 1e-9)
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

    /// Upright, in a straight column: smaller and fainter away from the front. Two cards show above the one in
    /// front and two below ("It's ok if a third and fourth card are visible in the stack"), each showing past
    /// the one before it, all on the screen; the third out only just; gone four away.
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
        XCTAssertEqual(pad.cardPose(2).opacity, 0.5, accuracy: 1e-9)
        XCTAssertEqual(pad.cardPose(4).opacity, 0)
        XCTAssertEqual(pad.cardPose(3).scale, 0.6)
        func ends(_ rel: Double) -> (top: Double, bottom: Double) {
            let p = pad.cardPose(rel)
            let half: Double = pad.cardHeight * p.scale / 2
            return (p.y - half, p.y + half)
        }
        // Each card out shows at least 60 points past the one before it, and two away is still on the screen.
        XCTAssertGreaterThan(ends(1).bottom - ends(0).bottom, 60)
        XCTAssertGreaterThan(ends(2).bottom - ends(1).bottom, 60)
        XCTAssertGreaterThan(ends(-1).top, 0)
        XCTAssertLessThan(ends(-2).top, ends(-1).top - 60)
        XCTAssertGreaterThanOrEqual(ends(-2).top, 0)
        XCTAssertLessThanOrEqual(ends(2).bottom, pad.screen.height)
        // Further out is further out, a drag moving a card smoothly.
        XCTAssertLessThan(pad.cardPose(1.5).y, pad.cardPose(2).y)
        XCTAssertLessThan(pad.cardPose(2).y, pad.cardPose(2.5).y)
        XCTAssertEqual(pad.cardPose(1.999).y, pad.cardPose(2).y, accuracy: 0.5)
        XCTAssertEqual(pad.cardPose(1.001).y, pad.cardPose(1).y, accuracy: 0.5)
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

    /// While a story is open, the cards before and after it stand behind its details card, smaller: the one
    /// before shows 22 points above it, the one after 22 below; two away, they're out of sight behind it.
    func testStackPoses() {
        let card = pad.infoCard
        let before = pad.stackPose(-1)
        let after = pad.stackPose(1)
        let half: Double = pad.cardHeight * before.scale / 2
        XCTAssertEqual(before.y - half, card.y - 22, accuracy: 1e-9)
        XCTAssertEqual(after.y + half, card.maxY + 22, accuracy: 1e-9)
        // 0.88 of the details card's width, whatever the deck's size.
        XCTAssertEqual(pad.cardWidth * before.scale, card.width * 0.88, accuracy: 1e-9)
        XCTAssertEqual(after.opacity, 1)
        XCTAssertLessThan(after.z, 100)
        // The rest of them is behind the details card.
        XCTAssertGreaterThan(before.y + half, card.y + 100)
        XCTAssertLessThan(after.y - half, card.maxY - 100)
        // On the screen.
        XCTAssertGreaterThanOrEqual(before.y - half, 0)
        XCTAssertLessThanOrEqual(after.y + half, pad.screen.height)
        let gone = pad.stackPose(2)
        XCTAssertEqual(gone.opacity, 0)
        XCTAssertLessThanOrEqual(gone.y + pad.cardHeight * gone.scale / 2, card.maxY)
        XCTAssertLessThan(gone.z, after.z)
        let up = pad.stackPose(-2)
        XCTAssertGreaterThanOrEqual(up.y - pad.cardHeight * up.scale / 2, card.y)
    }

    /// Pulled down past the details' top far enough (or flicked) and let go: the story before. Pushed up past
    /// their end: the one after. Scrolling within them, or a short slow pull, stays.
    func testPullingTheDetailsCard() {
        func pulled(_ offsets: [Double], content: Double = 1200, every dt: Double = 1.0 / 60) -> PadPull {
            var p = PadPull()
            for (n, y) in offsets.enumerated() {
                p.scrolled(offset: y, content: content, visible: 740, at: 10 + Double(n) * dt)
            }
            return p
        }
        func letGo(_ p: PadPull, after offsets: Int, dt: Double = 1.0 / 60) -> Int {
            p.turn(pad, at: 10 + Double(offsets - 1) * dt + 0.01)
        }
        // Past the top, far: the story before.
        let down = pulled(stride(from: 0.0, through: -70, by: -5).map { $0 })
        XCTAssertEqual(down.amount, 70)
        XCTAssertEqual(letGo(down, after: 15), -1)
        // Past the end (460 is the end of 1200 on a card 740 high), far: the story after.
        let up = pulled(stride(from: 400.0, through: 530, by: 10).map { $0 })
        XCTAssertEqual(up.amount, -70, accuracy: 1e-9)
        XCTAssertEqual(letGo(up, after: 14), 1)
        // Details that fit on the card: pushed up is past the end.
        let fits = pulled([0, 20, 40, 60, 70], content: 500)
        XCTAssertEqual(letGo(fits, after: 5), 1)
        // Within the details: nothing.
        let within = pulled([100, 200, 300, 400])
        XCTAssertEqual(within.amount, 0)
        XCTAssertEqual(letGo(within, after: 4), 0)
        // A short pull, held still before letting go: stays.
        var held = pulled([0, -10, -20, -30])
        held.scrolled(offset: -30, content: 1200, visible: 740, at: 10.5)
        XCTAssertEqual(held.turn(pad, at: 10.6), 0)
        // A short flick, still going: turns.
        let flick = pulled([0, -8, -16, -24])
        XCTAssertEqual(letGo(flick, after: 4), -1)
        // Pulled far and brought back before letting go: stays.
        let back = pulled([0, -40, -80, -60, -40, -20, -10])
        XCTAssertEqual(letGo(back, after: 7), 0)
    }

    /// The card flying to the details card's place folds over the first half of the way and unfolds over the
    /// second: flat in the deck and as it lands, all folded halfway.
    func testFlightFold() {
        XCTAssertNil(PadLayout.flightFold(0, height: 900))
        XCTAssertNil(PadLayout.flightFold(1, height: 900))
        XCTAssertNil(PadLayout.flightFold(1.02, height: 900))
        XCTAssertNil(PadLayout.flightFold(-0.01, height: 900))
        let half = PadLayout.flightFold(0.5, height: 900)
        XCTAssertEqual(half?.amount ?? 0, 1, accuracy: 1e-9)
        XCTAssertEqual(half?.flap, .bottom)
        XCTAssertEqual(half?.sheetHeight ?? 0, 900, accuracy: 1e-9)
        XCTAssertEqual(half?.offset ?? 1, 0, accuracy: 1e-9)
        XCTAssertEqual(PadLayout.flightFold(0.25, height: 900)?.amount ?? 0, 0.5, accuracy: 1e-9)
        XCTAssertEqual(PadLayout.flightFold(0.75, height: 900)?.amount ?? 0, 0.5, accuracy: 1e-9)
        // Folding all the way: the flap turns over first, then the right half.
        let angles = Motion.foldAngles(1)
        XCTAssertGreaterThan(angles.half, 170)
        XCTAssertGreaterThan(angles.flap, 170)
    }

    /// A story starts with its first card low, its top (section and subhead) showing above the screen's bottom
    /// (feedback #123), and never lower than about three fifths of the way down, however short the subhead
    /// (feedback #156); a guess until it's measured, and no higher than the column's top.
    func testStoryStart() {
        XCTAssertEqual(pad.storyStart(cardTop: 160), 820 * 0.615, accuracy: 1e-9)
        XCTAssertEqual(pad.storyStart(cardTop: nil), 820 * 0.615, accuracy: 1e-9)
        XCTAssertEqual(pad.storyStart(cardTop: 400), 820 - 416, accuracy: 1e-9)
        XCTAssertEqual(pad.storyStart(cardTop: 900), pad.columnTop, accuracy: 1e-9)
    }

    /// As a story opens, the open space is above its card (feedback #166); the lead photo moves on to its break's
    /// window once the card has covered it, and back as the card comes down again.
    func testStoryOpening() throws {
        let start = pad.storyStart(cardTop: nil)
        let o = try XCTUnwrap(pad.opening(start: start))
        XCTAssertEqual(o.y, pad.columnTop, accuracy: 1e-9)
        XCTAssertEqual(o.maxY, start - 12 * pad.k, accuracy: 1e-9)
        XCTAssertEqual(o.midX, pad.window.midX, accuracy: 1e-9)
        XCTAssertLessThan(o.midY, pad.window.midY - 60 * pad.k)
        // So long a subhead that little is open above the card: none.
        XCTAssertNil(pad.opening(start: pad.columnTop))
        let far = start + 800 + pad.gapHeight / 2
        XCTAssertTrue(pad.showsOpening(cardTop: start, breakMid: far))
        XCTAssertTrue(pad.showsOpening(cardTop: start, breakMid: nil))
        XCTAssertFalse(pad.showsOpening(cardTop: -1, breakMid: far - start - 1))
        // A short first card, its break already in sight: the larger of the two.
        XCTAssertTrue(pad.showsOpening(cardTop: 500, breakMid: 700 + pad.gapHeight / 2))
        XCTAssertFalse(pad.showsOpening(cardTop: 300, breakMid: 500 + pad.gapHeight / 2))
    }

    /// Two people side by side are in the middle of the opening, clear of the card; in the break, of the window. A
    /// framing set by hand goes with them, unless it was set before there was an opening.
    func testTheLeadPhotoInTheOpening() throws {
        let o = try XCTUnwrap(pad.opening(start: pad.storyStart(cardTop: nil))), w = pad.window
        var p = Photo(src: "demo:pair", width: 2800, height: 2000, kind: .subject, roi: [0.05, 0.05, 0.95, 0.95])
        func frame(_ open: PadRect) -> PhotoFrame { PadFraming.frame(p, box: pad.screen, open: open, inStory: true) }
        for open in [o, w] {
            let f = frame(open)
            XCTAssertEqual(f.y + f.height / 2, open.midY, accuracy: 1)
            XCTAssertGreaterThanOrEqual(f.y + 0.05 * f.height, open.y - 1)
            XCTAssertLessThanOrEqual(f.y + 0.95 * f.height, open.maxY + 1)
        }
        p.storyHand = HandFraming(zoom: 0.7, focusX: 0.5, focusY: 0.45)
        XCTAssertEqual(frame(o), frame(w))
        p.storyHand?.follows = true
        XCTAssertEqual(frame(o).y - frame(w).y, o.midY - w.midY, accuracy: 1e-6)
        // Where reframing starts, in either place: a framing that goes with the photo.
        XCTAssertEqual(PadFraming.handFraming(of: frame(o), box: pad.screen, open: o, inStory: true).follows, true)
        XCTAssertNil(PadFraming.handFraming(of: frame(o), box: pad.screen, open: pad.editionOpen).follows)
    }

    /// One person alone in a story is large, not zoomed out until all of them fits the window (feedback #167; a
    /// made-up photo): their face at least 42% of its height, the top of their head in it. A face already that large
    /// is as before.
    func testOnePersonInAStoryIsLarge() {
        let w = pad.window
        var p = Photo(src: "demo:one", width: 3000, height: 2000, kind: .subject, roi: [0.2, 0.15, 0.65, 0.85], solo: true)
        func frame() -> PhotoFrame { PadFraming.frame(p, box: pad.screen, open: w, inStory: true) }
        let whole = frame()
        p.heads = [0.35, 0.35 + 0.16 * 1.3]
        p.headTop = 0.24
        let f = frame()
        XCTAssertGreaterThan(f.width, whole.width * 1.2)
        XCTAssertGreaterThanOrEqual(0.16 * f.width, w.height * 0.42 - 1)
        XCTAssertGreaterThanOrEqual(f.y + 0.24 * f.height, w.y - 0.5)
        p.heads = [0.3, 0.3 + 0.3 * 1.3]
        XCTAssertEqual(frame().width, whole.width, accuracy: 1e-6)
        // Not a group: they all fit.
        p.solo = false
        p.heads = [0.35, 0.35 + 0.16 * 1.3]
        XCTAssertEqual(frame().width, whole.width, accuracy: 1e-6)
    }

    /// A photo's subject goes above the weather card, which stands at the lower left of the edition (feedback
    /// #154, #161).
    func testTheSubjectsPlaceIsClearOfTheWeatherCard() {
        for screen in [ScreenSize(width: 1180, height: 820), ScreenSize(width: 1376, height: 1032)] {
            let pad = PadLayout(screen: screen)
            let card = pad.weatherCard, subject = pad.editionSubject
            XCTAssertEqual(card.x, pad.infoCard.x)
            XCTAssertEqual(card.maxY, pad.infoCard.maxY, accuracy: 1e-9)
            XCTAssertLessThan(subject.midY, card.y - 60)
            XCTAssertGreaterThan(subject.midY, pad.editionOpen.y + 100)
            XCTAssertEqual(subject.maxX, pad.deckLeft, accuracy: 1e-9)
            XCTAssertGreaterThan(subject.midX, pad.editionOpen.midX, "a little right of the middle")
        }
    }

    /// The window shows the photo whose break is up.
    /// A swipe sideways in a story goes back to the edition, either way (feedback #121); up and down don't.
    func testSwipesBack() {
        let pad = PadLayout(screen: ScreenSize(width: 1180, height: 820))
        XCTAssertTrue(pad.swipesBack(dx: 150, dy: 20, vx: 0))
        XCTAssertTrue(pad.swipesBack(dx: -150, dy: -20, vx: 0))
        XCTAssertFalse(pad.swipesBack(dx: 90, dy: 10, vx: 100), "not far enough, slowly")
        XCTAssertTrue(pad.swipesBack(dx: 60, dy: 10, vx: 900), "a flick")
        XCTAssertFalse(pad.swipesBack(dx: 150, dy: 120, vx: 0), "as much down as sideways")
        XCTAssertFalse(pad.swipesBack(dx: 10, dy: 400, vx: 0), "scrolling the story")
    }

    /// The first card takes paragraphs until it covers the screen, then the lead photo's break (feedback
    /// #116, #118, #122). Made-up heights: a 300-point heading, paragraphs 100 points, 20 apart.
    func testCardBreaks() {
        let tens: [Double] = Array(repeating: 100, count: 12)
        // Six paragraphs make 300 + 6 × 100 + 5 × 20 = 1000, which covers 1000; a point more takes a seventh.
        XCTAssertEqual(PadLayout.cardBreaks([4], paragraphs: 12, head: 300, heights: tens, gap: 20, cover: 1000), [6])
        XCTAssertEqual(PadLayout.cardBreaks([4], paragraphs: 12, head: 300, heights: tens, gap: 20, cover: 1001), [7])
        // Never sooner than the feed's.
        XCTAssertEqual(PadLayout.cardBreaks([8], paragraphs: 12, head: 300, heights: tens, gap: 20, cover: 1000), [8])
        // Later breaks move along to stay two paragraphs after it, and one that no longer fits is left out.
        XCTAssertEqual(PadLayout.cardBreaks([4, 6, 11], paragraphs: 12, head: 300, heights: tens, gap: 20,
                                            cover: 1000), [6, 8, 11])
        XCTAssertEqual(PadLayout.cardBreaks([4, 6, 9], paragraphs: 11, head: 300, heights: tens, gap: 20,
                                            cover: 1000), [6, 8, 10])
        XCTAssertEqual(PadLayout.cardBreaks([4, 9, 10], paragraphs: 11, head: 300, heights: tens, gap: 20,
                                            cover: 1000), [6, 9])
        // A short story: all but its last paragraph before the photo.
        XCTAssertEqual(PadLayout.cardBreaks([4], paragraphs: 5, head: 300, heights: tens, gap: 20, cover: 1000), [4])
        XCTAssertEqual(PadLayout.cardBreaks([2], paragraphs: 5, head: 300, heights: tens, gap: 20, cover: 1000), [4])
        // Not measured far enough yet: the feed's breaks. No photo, no break.
        XCTAssertEqual(PadLayout.cardBreaks([4, 6], paragraphs: 12, head: 300, heights: [100, 100], gap: 20,
                                            cover: 1000), [4, 6])
        XCTAssertEqual(PadLayout.cardBreaks([], paragraphs: 12, head: 300, heights: tens, gap: 20, cover: 1000), [])
    }

    /// As the story changes, the details card flows off the screen flat (up for the next story, down for the one
    /// before), no card shows for a moment, then the next one unfolds in its place and stays flat (the owner,
    /// Dec. 16, 2026).
    func testTurnPose() {
        let pad = PadLayout(screen: PadLayout.design)
        let r = pad.infoCard
        let total = PadLayout.turnSeconds
        let leave = PadLayout.turnLeaveSeconds
        let gapEnd = leave + PadLayout.turnGapSeconds
        // At the start: where it was, flat, and nothing else.
        let start = pad.turnPose(0, way: 1)
        XCTAssertEqual(start.leaving ?? 1, 0, accuracy: 1e-9)
        XCTAssertFalse(start.arriving)
        XCTAssertNil(start.fold)
        // Leaving, it never folds: it moves, up for the next story and down for the one before.
        let up = pad.turnPose(leave / 2 / total, way: 1)
        let down = pad.turnPose(leave / 2 / total, way: -1)
        XCTAssertLessThan(up.leaving ?? 0, -10)
        XCTAssertGreaterThan(down.leaving ?? 0, 10)
        XCTAssertNil(up.fold)
        XCTAssertFalse(up.arriving)
        // Just before it's gone, its bottom (or top) is past the screen's edge.
        let nearlyUp = pad.turnPose((leave - 0.001) / total, way: 1).leaving ?? 0
        XCTAssertLessThan(r.maxY + nearlyUp, 30)
        let nearlyDown = pad.turnPose((leave - 0.001) / total, way: -1).leaving ?? 0
        XCTAssertGreaterThan(r.y + nearlyDown, pad.screen.height - 30)
        XCTAssertLessThan(r.maxY + pad.turnTravel(way: 1), 0)
        XCTAssertGreaterThan(r.y + pad.turnTravel(way: -1), pad.screen.height)
        // The gap: no card at all.
        let gap = pad.turnPose((leave + gapEnd) / 2 / total, way: 1)
        XCTAssertNil(gap.leaving)
        XCTAssertFalse(gap.arriving)
        XCTAssertGreaterThanOrEqual(PadLayout.turnGapSeconds, 0.1)
        // Then the next one, a folded square opening: downward to the next story, upward to the one before.
        let opening = pad.turnPose((gapEnd + 0.01) / total, way: 1)
        XCTAssertTrue(opening.arriving)
        XCTAssertNil(opening.leaving)
        XCTAssertGreaterThan(opening.fold?.amount ?? 0, 0.9)
        XCTAssertEqual(opening.fold?.flap, .bottom)
        XCTAssertEqual(opening.fold?.sheetHeight ?? 0, r.height, accuracy: 1e-9)
        XCTAssertLessThan(opening.opacity, 1)
        XCTAssertEqual(pad.turnPose((gapEnd + 0.01) / total, way: -1).fold?.flap, .top)
        let half = pad.turnPose((gapEnd + PadLayout.turnUnfoldSeconds / 2) / total, way: 1)
        XCTAssertEqual(half.fold?.amount ?? 0, 0.5, accuracy: 1e-6)
        XCTAssertEqual(half.opacity, 1)
        // At the end, and past it: flat, and it stays flat.
        for t in [1.0, 1.2] {
            let end = pad.turnPose(t, way: 1)
            XCTAssertTrue(end.arriving)
            XCTAssertNil(end.fold)
            XCTAssertNil(end.leaving)
            XCTAssertEqual(end.opacity, 1)
        }
        // Unfolding only ever opens it further.
        var last = 2.0
        for i in 0...50 {
            let s = gapEnd + PadLayout.turnUnfoldSeconds * Double(i) / 50
            let amount = pad.turnPose(s / total, way: 1).fold?.amount ?? 0
            XCTAssertLessThanOrEqual(amount, last)
            last = amount
        }
    }

    /// #174: the photo changes just before the next one's caption appears at the bottom, whatever the length of the card
    /// between their breaks.
    func testThePhotoChangesJustBeforeTheNextCaptionAppears() {
        let screen = pad.screen.height, half = pad.gapHeight / 2
        for card in [120.0, 270, 600, 1400] {
            // The second break's top, from well below the screen up.
            for top in stride(from: screen + 400, through: 0, by: -5) {
                let first: Double = top - card - half, second: Double = top + half
                let i = pad.photoIndex(gapMids: [first, second, second + 3000])
                if top + pad.captionFollow <= screen { XCTAssertEqual(i, 1, "its caption is on the screen (\(card), \(top))") }
                if top > screen + pad.photoLead { XCTAssertEqual(i, 0, "it isn't near yet (\(card), \(top))") }
            }
        }
        XCTAssertGreaterThan(pad.photoLead, 0)
        XCTAssertLessThan(pad.photoLead, screen / 5)
    }

    /// #175: a name across a building (made-up numbers), its last word cut by the screen's side in a story: the photo moves
    /// over just enough for all of it, between the details card and the screen's edge. #173: with no lettering, the object
    /// in focus, low and to the left, comes out from behind the details card and up over the caption.
    func testAStorysLetteringAndMainObjectAreInTheOpen() {
        let big = PadLayout(screen: ScreenSize(width: 1376, height: 1032))
        let w = big.window, left = big.infoCard.maxX
        func story(_ p: Photo, _ open: PadRect) -> PhotoFrame { PadFraming.frame(p, box: big.screen, open: open, inStory: true) }
        var p = Photo(src: "demo:name", width: 1600, height: 1067, roi: [0.12, 0.14, 0.9, 0.72])
        p.keep = [0.33, 0.56, 0.54, 0.79]
        p.keepLabel = Photo.mainObject
        let before = story(p, w)
        p.letters = [0.29, 0.47, 0.52, 0.7, 0.69, 0.86]
        let f = story(p, w)
        XCTAssertGreaterThanOrEqual(f.x + 0.29 * f.width, left)
        XCTAssertLessThanOrEqual(f.x + 0.86 * f.width, big.screen.width)
        XCTAssertGreaterThanOrEqual(f.scale, before.scale * PadFraming.leastCover - 1e-9)
        XCTAssertLessThanOrEqual(f.x, w.x + 1e-6)
        XCTAssertGreaterThanOrEqual(f.x + f.width, w.maxX - 1e-6)
        // Lettering at one side isn't chased: the photo stays where it was.
        p.keepLabel = "what stands out"
        p.letters = []
        let plain = story(p, w)
        p.letters = [0.02, 0.2]
        XCTAssertEqual(story(p, w), plain)
        // Lines too far apart to fit are no reason to make it small.
        p.letters = [0.02, 0.4, 0.6, 0.98]
        XCTAssertEqual(story(p, w).scale, before.scale, accuracy: 1e-9)
        // One line most of the photo's width: it's a photo of a sign, all of it shown (#176).
        p.letters = [0.05, 0.95]
        let sign = story(p, w)
        XCTAssertLessThan(sign.scale, before.scale * 0.8)
        XCTAssertGreaterThanOrEqual(sign.x + 0.05 * sign.width, left)
        XCTAssertLessThanOrEqual(sign.x + 0.95 * sign.width, big.screen.width)
        XCTAssertLessThanOrEqual(sign.x, w.x + 1e-6)
        XCTAssertGreaterThanOrEqual(sign.y + sign.height, w.maxY - 1e-6)

        var m = Photo(src: "demo:plaque", width: 6000, height: 4000, roi: [0.14, 0.12, 0.92, 0.72])
        let scene = story(m, w)
        XCTAssertLessThan(scene.x + 0.05 * scene.width, left, "behind the details card")
        m.keep = [0.05, 0.55, 0.3, 0.8]
        m.keepLabel = Photo.mainObject
        for open in [w, big.opening(start: big.storyStart(cardTop: nil)) ?? w] {
            let g = story(m, open)
            XCTAssertEqual(g.scale, scene.scale, accuracy: 1e-9)
            XCTAssertGreaterThanOrEqual(g.x + 0.05 * g.width, left)
            XCTAssertLessThanOrEqual(g.y + 0.8 * g.height, open.maxY + 1e-6)
            XCTAssertGreaterThanOrEqual(g.y + 0.55 * g.height, open.y - 1e-6)
            XCTAssertLessThanOrEqual(g.x, open.x + 1e-6)
            XCTAssertGreaterThanOrEqual(g.y + g.height, open.maxY - 1e-6)
        }
        // A bigger, surer object beside it: nothing moves for the small one.
        m.outdone = true
        XCTAssertEqual(story(m, w), scene)
        m.outdone = false
        // Already in the open: nothing moves.
        m.keep = [0.45, 0.35, 0.6, 0.5]
        XCTAssertEqual(story(m, w), scene)
        let small = Detections.Thing(x: 0.03, y: 0.5, w: 0.25, h: 0.35, confidence: 0.49)
        let large = Detections.Thing(x: 0.27, y: 0.08, w: 0.62, h: 0.9, confidence: 0.7)
        func found(_ things: [Detections.Thing]) -> Photo { PhotoAnalysis.analyze(m, Detections(objects: things)) }
        XCTAssertEqual(found([small]).keepLabel, Photo.mainObject)
        XCTAssertFalse(found([small]).outdone)
        XCTAssertEqual(found([small, large]).keepLabel, Photo.mainObject)
        XCTAssertTrue(found([small, large]).outdone)
    }

    func testPhotoIndex() {
        XCTAssertEqual(pad.photoIndex(gapMids: []), 0)
        XCTAssertEqual(pad.photoIndex(gapMids: [900, 1800]), 0)
        XCTAssertEqual(pad.photoIndex(gapMids: [-300, 600]), 1)
        XCTAssertEqual(pad.photoIndex(gapMids: [-900, 100, 1300]), 1)
        XCTAssertEqual(pad.photoIndex(gapMids: [-900, 100, 800]), 2)
        // The story's start: every break is below the screen, so it's the lead photo, even while the breaks are
        // being laid out again and the second one's old place is nearer (feedback #158).
        XCTAssertEqual(pad.photoIndex(gapMids: [1600, 1500]), 0)
        XCTAssertEqual(pad.photoIndex(gapMids: [1600, 500]), 0)
    }

    /// A landscape photo whose subject fits covers the screen from its left edge to the deck, its subject's middle
    /// in the open space left of the deck (the owner, Dec. 14, 2026: "framings on the iPad need to gravitate to the
    /// open space on the left") and above the weather card (feedback #154), the rest under the deck left to the
    /// blurred copy; one whose subject is too big for that is a little smaller; a map is whole.
    func testFraming() {
        let open = pad.editionOpen, room = pad.editionSubject
        let small = Photo(src: "demo:1", width: 1600, height: 1067, roi: [0.55, 0.3, 0.75, 0.6])
        let f = PadFraming.frame(small, box: pad.screen, open: open)
        XCTAssertLessThanOrEqual(f.x, 1e-9)
        XCTAssertGreaterThanOrEqual(f.x + f.width, pad.deckLeft - 1e-9)
        XCTAssertLessThanOrEqual(f.y, 1e-9)
        XCTAssertGreaterThanOrEqual(f.y + f.height, 820 - 1e-9)
        // The subject in the open space: not under the cards or the weather card.
        XCTAssertEqual(f.x + 0.65 * f.width, room.midX, accuracy: 1)
        XCTAssertLessThanOrEqual(f.y + 0.6 * f.height, room.maxY + 1)
        XCTAssertGreaterThanOrEqual(f.y + 0.3 * f.height, room.y - 1)
        // The photo ends under the deck: a blurred copy fills the rest.
        XCTAssertFalse(f.fillsScreen)
        XCTAssertLessThanOrEqual(f.scale, 820.0 / 1067.0 * 1.6)

        // A subject too wide for the open space: a little smaller than covers it, no less than nine tenths, its
        // middle in the middle of it, the blurred copy below.
        let wide = Photo(src: "demo:6", width: 1600, height: 1067, roi: [0.1, 0.2, 0.9, 0.8])
        let v = PadFraming.frame(wide, box: pad.screen, open: open)
        XCTAssertFalse(v.fillsScreen)
        XCTAssertGreaterThanOrEqual(v.scale, 820.0 / 1067.0 * 0.9)
        XCTAssertLessThan(v.scale, 820.0 / 1067.0)
        XCTAssertEqual(v.x + 0.5 * v.width, room.midX, accuracy: 1)
        XCTAssertGreaterThanOrEqual(v.x + v.width, pad.deckLeft - 0.5)
        // One low in the photo comes up, clear of the weather card (feedback #154, #161), a little of the photo's
        // top past the screen's, and still most of the way down.
        let low = Photo(src: "demo:10", width: 1600, height: 1067, roi: [0.1, 0.3, 0.9, 0.9])
        let lo = PadFraming.frame(low, box: pad.screen, open: open)
        XCTAssertLessThan(lo.y, 0)
        XCTAssertGreaterThanOrEqual(lo.y + lo.height, 0.8 * pad.screen.height - 0.5)
        XCTAssertLessThan(lo.y + 0.6 * lo.height, pad.weatherCard.y)
        // Never below the middle of the screen (feedback #110: "it's too low, needs to be centered vertically"),
        // even with its subject high in the photo.
        let high = Photo(src: "demo:9", width: 1600, height: 1067, roi: [0.0, 0.06, 0.86, 0.3])
        let hi = PadFraming.frame(high, box: pad.screen, open: open)
        XCTAssertLessThan(hi.height, pad.screen.height)
        XCTAssertEqual(hi.y + hi.height / 2, pad.screen.height / 2, accuracy: 0.5)

        // A tall one covers the part left of the deck, side to side: no blurred bars beside it.
        let tall = Photo(src: "demo:2", width: 1067, height: 1600, roi: [0.1, 0.05, 0.9, 0.95])
        let g = PadFraming.frame(tall, box: pad.screen, open: open)
        XCTAssertEqual(g.x, 0, accuracy: 0.5)
        XCTAssertEqual(g.width, pad.deckLeft, accuracy: 0.5)

        let map = Photo(src: "demo:3", width: 1000, height: 1000, whole: true)
        let m = PadFraming.frame(map, box: ScreenSize(width: 680, height: 440))
        XCTAssertEqual(m.height, 440, accuracy: 1e-9)
        XCTAssertEqual(m.x, 120, accuracy: 1e-9)
        XCTAssertTrue(m.whole)
        // On the edition, a map is whole in the open part, none of it under the weather card, whatever its shape.
        for (width, height) in [(1000.0, 1000.0), (2000.0, 1000.0), (1000.0, 2000.0)] {
            let e = PadFraming.frame(Photo(src: "demo:3", width: width, height: height, whole: true),
                                     box: pad.screen, open: open)
            XCTAssertLessThanOrEqual(e.x + e.width, pad.deckLeft + 1e-6)
            XCTAssertGreaterThanOrEqual(e.y, open.y - 1e-6)
            XCTAssertLessThanOrEqual(e.y + e.height, open.maxY + 1e-6)
            XCTAssertTrue(e.y + e.height <= pad.weatherCard.y || e.x >= pad.weatherCard.maxX, "clear of the weather card")
        }
    }

    /// Photos are large behind the edition (feedback #157; made-up photos): a person small in a tall photo is brought closer, their head on the screen; a
    /// group is made smaller only as far as shows them all.
    func testLargePhotos() {
        let open = pad.editionOpen
        func cover(_ p: Photo) -> Double { max(pad.deckLeft / p.width, pad.screen.height / p.height) }
        let person = Photo(src: "demo:40", width: 2000, height: 3000, kind: .subject, roi: [0.45, 0.25, 0.85, 0.55],
                           solo: true, keep: [0.45, 0.3, 0.85, 1], keepLabel: "the person")
        let f = PadFraming.frame(person, box: pad.screen, open: open)
        XCTAssertGreaterThan(f.scale, cover(person) * 1.2)
        XCTAssertLessThanOrEqual(f.scale, cover(person) * 1.4 + 1e-9)
        XCTAssertGreaterThanOrEqual(f.y + 0.25 * f.height, -0.5)
        XCTAssertLessThanOrEqual(f.x + 0.85 * f.width, pad.deckLeft + 0.5)
        // A close-up is already large: nearly covering, its head not cut by the screen's top.
        let close = Photo(src: "demo:41", width: 3000, height: 2000, kind: .subject, roi: [0.2, 0, 0.95, 1], solo: true)
        let c = PadFraming.frame(close, box: pad.screen, open: open)
        XCTAssertGreaterThanOrEqual(c.scale, cover(close) * 0.9)
        XCTAssertGreaterThanOrEqual(c.y, -0.5)
        // A row of people across the whole photo: all of them left of the deck.
        let row = Photo(src: "demo:42", width: 3000, height: 2000, kind: .subject, roi: [0.06, 0.3, 0.94, 0.7],
                        groupWidth: 0.88, keep: [0.06, 0.3, 0.94, 0.9], keepLabel: "the people")
        let g = PadFraming.frame(row, box: pad.screen, open: open)
        XCTAssertGreaterThanOrEqual(g.x + 0.06 * g.width, -0.5)
        XCTAssertLessThanOrEqual(g.x + 0.94 * g.width, pad.deckLeft + 0.5)
        XCTAssertGreaterThanOrEqual(g.width, pad.deckLeft - 0.5)
    }

    /// Big lettering isn't cut in the middle of a word by the deck (feedback #163; made-up numbers): the photo moves over, and is made smaller if the word is wider than the
    /// space.
    func testLetteringClearOfTheDeck() {
        let open = pad.editionOpen
        var p = Photo(src: "demo:43", width: 3000, height: 2000, roi: [0.05, 0.15, 0.83, 0.73])
        let before = PadFraming.frame(p, box: pad.screen, open: open)
        XCTAssertGreaterThan(before.x + 0.95 * before.width, pad.deckLeft)
        p.letters = [0.4, 0.95]
        let f = PadFraming.frame(p, box: pad.screen, open: open)
        XCTAssertGreaterThanOrEqual(f.x + 0.4 * f.width, 0)
        XCTAssertLessThanOrEqual(f.x + 0.95 * f.width, pad.deckLeft)
        XCTAssertEqual(f.scale, before.scale, accuracy: 1e-9, "it fits at that size")
        p.letters = [0.02, 0.96]
        let g = PadFraming.frame(p, box: pad.screen, open: open)
        XCTAssertLessThan(g.scale, before.scale)
        XCTAssertGreaterThanOrEqual(g.x + 0.02 * g.width, 0)
        XCTAssertLessThanOrEqual(g.x + 0.96 * g.width, pad.deckLeft)
    }

    /// A framing set by hand on the edition is the edition's, and one set in a story the story's (feedback #158).
    func testAHandFramingStaysWhereItWasSet() {
        let plain = Photo(src: "demo:44", width: 2000, height: 3000, kind: .subject, roi: [0.45, 0.25, 0.85, 0.55], solo: true)
        func edition(_ p: Photo) -> PhotoFrame { PadFraming.frame(p, box: pad.screen, open: pad.editionOpen) }
        func story(_ p: Photo) -> PhotoFrame { PadFraming.frame(p, box: pad.screen, open: pad.window, inStory: true) }
        var p = plain
        p.hand = HandFraming(zoom: 1.4, focusX: 0.57, focusY: 0.53)
        XCTAssertNotEqual(edition(p), edition(plain))
        XCTAssertEqual(story(p), story(plain))
        var q = plain
        q.storyHand = HandFraming(zoom: 0.8, focusX: 0.6, focusY: 0.4)
        XCTAssertEqual(edition(q), edition(plain))
        XCTAssertNotEqual(story(q), story(plain))
    }

    /// A scene in a story is as large as the screen, whatever its shape, its middle in the window, and only the
    /// window need be covered (feedback #159, #160, #162: three that had been zoomed out to fit the window were
    /// zoomed back in by hand; made-up photos).
    func testScenesInAStoryAreLarge() {
        let w = pad.window
        for (width, height) in [(3000.0, 2000.0), (2000.0, 3000.0), (2000.0, 2000.0)] {
            let p = Photo(src: "demo:45", width: width, height: height, roi: [0.05, 0.2, 0.83, 0.78])
            let f = PadFraming.frame(p, box: pad.screen, open: w, inStory: true)
            XCTAssertEqual((f.width * f.height).squareRoot(), (pad.screen.width * pad.screen.height).squareRoot(),
                           accuracy: 1)
            XCTAssertEqual(f.x + 0.44 * f.width, w.midX, accuracy: 0.5)
            XCTAssertEqual(f.y + 0.49 * f.height, w.midY, accuracy: 0.5)
            XCTAssertLessThanOrEqual(f.x, w.x + 0.5)
            XCTAssertGreaterThanOrEqual(f.x + f.width, w.maxX - 0.5)
            XCTAssertLessThanOrEqual(f.y, w.y + 0.5)
            XCTAssertGreaterThanOrEqual(f.y + f.height, w.maxY - 0.5)
        }
    }

    /// A framing set by hand on the iPad: its zoom is of the size covering the part left of the deck, and its
    /// point sits in the middle of the open part; the iPad's reframing reads a frame back the same way, moves
    /// with the finger, and goes past the screen's edges.
    func testHandFraming() {
        let open = PadRect(x: 0, y: 100, width: pad.deckLeft, height: 620)
        var p = Photo(src: "demo:8", width: 1600, height: 1067, roi: [0.4, 0.3, 0.6, 0.6])
        p.hand = HandFraming(zoom: 1.2, focusX: 0.5, focusY: 0.45)
        let f = PadFraming.frame(p, box: pad.screen, open: open)
        let cover: Double = max(pad.deckLeft / 1600, 820 / 1067)
        XCTAssertEqual(f.scale, cover * 1.2, accuracy: 1e-9)
        XCTAssertEqual(f.x + 0.5 * f.width, open.midX, accuracy: 1e-6)
        XCTAssertEqual(f.y + 0.45 * f.height, open.midY, accuracy: 1e-6)
        // Read back as it was set.
        let back = PadFraming.handFraming(of: f, box: pad.screen, open: open)
        XCTAssertEqual(back.zoom, 1.2, accuracy: 1e-9)
        XCTAssertEqual(back.focusX, 0.5, accuracy: 1e-9)
        XCTAssertEqual(back.focusY, 0.45, accuracy: 1e-9)
        // A drag of 30 points to the right moves the photo 30 points.
        var q = p
        q.hand = PadFraming.moved(p.hand!, dx: 30, dy: 0, p, box: pad.screen, open: open)
        XCTAssertEqual(PadFraming.frame(q, box: pad.screen, open: open).x, f.x + 30, accuracy: 1e-6)
        // Dragged far right, it goes past the screen's edge until a quarter of the screen's width of it is left
        // (feedback #138), and stays there.
        let far = PadFraming.moved(p.hand!, dx: 5000, dy: 0, p, box: pad.screen, open: open)
        let settled = PadFraming.settled(far, p, box: pad.screen, open: open)
        XCTAssertEqual(settled.free, true)
        q.hand = settled
        XCTAssertEqual(PadFraming.frame(q, box: pad.screen, open: open).x, 0.75 * pad.screen.width, accuracy: 1e-6)
        // Not put there by hand, a framing still stops with the photo's edge at the screen's.
        q.hand = HandFraming(zoom: 1.2, focusX: 0, focusY: 0.45)
        XCTAssertEqual(PadFraming.frame(q, box: pad.screen, open: open).x, 0, accuracy: 1e-6)
        // Zoomed out, as far as half the size that shows the whole photo in the open part.
        let out = PadFraming.zoomed(p.hand!, by: 0.01, p, box: pad.screen, open: open)
        XCTAssertEqual(out.zoom * cover, 0.5 * min(open.width / 1600, open.height / 1067), accuracy: 1e-9)
    }

    /// The owner, Dec. 17, 2026: "it wont always let me zoom all the way out and move them around. It's
    /// constrained by the screen dimensions. Need to be able to move the zoomed out photo anywhere". Zoomed
    /// out, a photo on the iPad moves anywhere on the screen, under the deck too, and past its edges; in a
    /// story it zooms out past the screen until it fits the window, and smaller.
    func testAZoomedOutPhotoMovesAnywhere() {
        let open = PadRect(x: 0, y: 100, width: pad.deckLeft, height: 620)
        var p = Photo(src: "demo:8", width: 1600, height: 1067, roi: [0.4, 0.3, 0.6, 0.6])
        let start = HandFraming(zoom: 0.4, focusX: 0.5, focusY: 0.5)
        p.hand = start
        let before = PadFraming.frame(p, box: pad.screen, open: open)
        XCTAssertLessThan(before.width, pad.deckLeft)
        var q = p
        q.hand = PadFraming.moved(start, dx: 200, dy: 150, p, box: pad.screen, open: open)
        let after = PadFraming.frame(q, box: pad.screen, open: open)
        XCTAssertEqual(after.x - before.x, 200, accuracy: 1e-6)
        XCTAssertEqual(after.y - before.y, 150, accuracy: 1e-6)
        // To the right, past the deck's edge and the screen's, until a quarter of it is left (feedback #138).
        let far = PadFraming.settled(PadFraming.moved(start, dx: 5000, dy: 5000, p, box: pad.screen, open: open),
                                     p, box: pad.screen, open: open)
        q.hand = far
        let f = PadFraming.frame(q, box: pad.screen, open: open)
        XCTAssertEqual(f.x, pad.screen.width - 0.25 * f.width, accuracy: 1e-6)
        XCTAssertEqual(f.y, pad.screen.height - 0.25 * f.height, accuracy: 1e-6)
        q.hand = PadFraming.moved(start, dx: -5000, dy: -5000, p, box: pad.screen, open: open)
        let g = PadFraming.frame(q, box: pad.screen, open: open)
        XCTAssertEqual(g.x + g.width, 0.25 * g.width, accuracy: 1e-6)
        XCTAssertEqual(g.y + g.height, 0.25 * g.height, accuracy: 1e-6)
        // Taller than the screen, dragged down, it goes off the bottom until a quarter of the screen is left.
        p.hand = HandFraming(zoom: 1.5, focusX: 0.5, focusY: 0.5)
        q.hand = PadFraming.settled(PadFraming.moved(p.hand!, dx: 0, dy: 5000, p, box: pad.screen, open: open),
                                    p, box: pad.screen, open: open)
        XCTAssertEqual(PadFraming.frame(q, box: pad.screen, open: open).y, 0.75 * pad.screen.height, accuracy: 1e-6)
        // Not put there by hand, it still covers the screen top to bottom, as before.
        q.hand = HandFraming(zoom: 1.5, focusX: 0.5, focusY: 0)
        XCTAssertEqual(PadFraming.frame(q, box: pad.screen, open: open).y, 0, accuracy: 1e-6)

        // In a story: whole in the window, and down to half that.
        let w: PadRect = pad.window
        let story = PadFraming.zoomed(HandFraming(zoom: 1, focusX: 0.5, focusY: 0.5), by: 0.01, p,
                                      box: pad.screen, open: w, inStory: true)
        q.storyHand = story
        let s = PadFraming.frame(q, box: pad.screen, open: w, inStory: true)
        XCTAssertEqual(s.scale, 0.5 * min(w.width / 1600, w.height / 1067), accuracy: 1e-9)
        XCTAssertLessThan(s.width, w.width)
        XCTAssertLessThan(s.height, w.height)
    }

    /// A person low and to one side of a photo in a story (made-up numbers): covering the screen, their face
    /// was cut by the card below the window; the owner zoomed out and centered them in it (feedback #137). The
    /// photo now covers only the window, zoomed out as far as keeps the region's middle at the window's middle.
    func testAPersonLowInTheStoryWindow() {
        let w: PadRect = pad.window
        let p = Photo(src: "demo:30", width: 3000, height: 2000, kind: .subject, roi: [0.4, 0.3, 0.96, 1.0])
        let f = PadFraming.frame(p, box: pad.screen, open: w, inStory: true)
        let cover: Double = max(pad.screen.width / 3000, pad.screen.height / 2000)
        XCTAssertLessThan(f.scale, cover * 0.9, "zoomed out")
        XCTAssertGreaterThan(f.scale, cover * 0.6)
        XCTAssertEqual(f.x + 0.68 * f.width, w.midX, accuracy: 1e-6)
        XCTAssertEqual(f.y + 0.65 * f.height, w.midY, accuracy: 1e-6)
        XCTAssertLessThanOrEqual(f.x, w.x + 1e-6)
        XCTAssertGreaterThanOrEqual(f.x + f.width, w.maxX - 1e-6, "the window covered")
        XCTAssertLessThanOrEqual(f.y, w.y + 1e-6)
        XCTAssertGreaterThanOrEqual(f.y + f.height, w.maxY - 1e-6)
        // Reframing starts where it shows.
        let hand = PadFraming.handFraming(of: f, box: pad.screen, open: w, inStory: true)
        var q = p
        q.storyHand = hand
        let g = PadFraming.frame(q, box: pad.screen, open: w, inStory: true)
        XCTAssertEqual(g.x, f.x, accuracy: 1e-6)
        XCTAssertEqual(g.y, f.y, accuracy: 1e-6)
        XCTAssertEqual(g.scale, f.scale, accuracy: 1e-9)
    }

    /// In a story the photo covers the whole screen, behind the cards, its region in the middle of the window
    /// as far as the photo's edges allow (feedback #120; made-up photos): zoomed in only as far as it takes to
    /// bring the region into the window. If it can't show the region in the window that way, it need only
    /// cover the window (feedback #136, #137).
    func testStoryFraming() {
        let w = pad.window
        let screen = pad.screen
        func cover(_ p: Photo) -> Double { max(screen.width / p.width, screen.height / p.height) }
        func story(_ p: Photo) -> PhotoFrame { PadFraming.frame(p, box: screen, open: w, inStory: true) }
        func inWindow(_ p: Photo, _ f: PhotoFrame) -> Bool {
            let r = p.region
            return f.x + r.x0 * f.width >= w.x - 0.5 && f.x + r.x1 * f.width <= w.maxX + 0.5
                && f.y + r.y0 * f.height >= w.y - 0.5 && f.y + r.y1 * f.height <= w.maxY + 0.5
        }

        // A region that's in the window once the photo covers the screen: no zoom past that.
        let right = Photo(src: "demo:20", width: 1600, height: 1067, roi: [0.5, 0.35, 0.7, 0.65])
        let r = story(right)
        XCTAssertTrue(r.fillsScreen)
        XCTAssertEqual(r.scale, cover(right), accuracy: 1e-9)
        XCTAssertTrue(inWindow(right, r))

        // A small one left of the window: zoomed in a little, just enough to bring it in.
        let near = Photo(src: "demo:21", width: 1600, height: 1067, roi: [0.35, 0.4, 0.45, 0.6])
        let n = story(near)
        XCTAssertTrue(n.fillsScreen)
        XCTAssertGreaterThan(n.scale, cover(near) * 1.02)
        XCTAssertLessThan(n.scale, cover(near) * 1.12)
        XCTAssertTrue(inWindow(near, n))

        func coversWindow(_ f: PhotoFrame) -> Bool {
            f.x <= w.x + 1e-6 && f.x + f.width >= w.maxX - 1e-6 && f.y <= w.y + 1e-6 && f.y + f.height >= w.maxY - 1e-6
        }

        // One at the photo's left that no zoom brings into the window while the photo covers the screen: it
        // need only cover the window (feedback #136, #137), so it comes into it, the photo's left edge at the
        // window's, its middle at the window's middle top to bottom; the blurred copy fills the screen's left,
        // under the details card.
        let left = Photo(src: "demo:22", width: 1600, height: 1067, roi: [0.1, 0.3, 0.4, 0.7])
        let l = story(left)
        XCTAssertFalse(l.fillsScreen)
        XCTAssertTrue(coversWindow(l))
        XCTAssertTrue(inWindow(left, l))
        XCTAssertEqual(l.x, w.x, accuracy: 1e-6)
        XCTAssertEqual(l.y + 0.5 * l.height, w.midY, accuracy: 1e-6)

        // People wider than the window are zoomed out toward fitting it, the window still covered (a scene stays
        // large: `testScenesInAStoryAreLarge`).
        let wide = Photo(src: "demo:23", width: 1600, height: 1067, kind: .subject, roi: [0.05, 0.2, 0.95, 0.8])
        let wf = story(wide)
        XCTAssertLessThan(wf.scale, cover(wide) * 0.9)
        XCTAssertTrue(coversWindow(wf))
        XCTAssertEqual(wf.x + 0.5 * wf.width, w.midX, accuracy: 1e-6)

        // A tall photo, its region's middle at the window's middle, top to bottom, and the region in the window.
        let tall = Photo(src: "demo:24", width: 1067, height: 1600, roi: [0.2, 0.1, 0.8, 0.4])
        let t = story(tall)
        XCTAssertTrue(coversWindow(t))
        XCTAssertTrue(inWindow(tall, t))
        XCTAssertEqual(t.y + 0.25 * t.height, w.midY, accuracy: 1)

        // A map is shown whole, in the window.
        let map = Photo(src: "demo:25", width: 1000, height: 1000, whole: true)
        let m = story(map)
        XCTAssertTrue(m.whole)
        XCTAssertGreaterThanOrEqual(m.x, w.x - 1e-6)
        XCTAssertLessThanOrEqual(m.x + m.width, w.maxX + 1e-6)
        XCTAssertGreaterThanOrEqual(m.y, w.y - 1e-6)
        XCTAssertLessThanOrEqual(m.y + m.height, w.maxY + 1e-6)

        // By hand: the zoom is of the size that covers the screen, the point at the window's middle.
        var hand = right
        hand.storyHand = HandFraming(zoom: 1.2, focusX: 0.6, focusY: 0.5)
        let h = story(hand)
        XCTAssertEqual(h.scale, cover(right) * 1.2, accuracy: 1e-9)
        XCTAssertEqual(h.x + 0.6 * h.width, w.midX, accuracy: 1e-6)
        XCTAssertEqual(h.y + 0.5 * h.height, w.midY, accuracy: 1e-6)
        let back = PadFraming.handFraming(of: h, box: screen, open: w, inStory: true)
        XCTAssertEqual(back.zoom, 1.2, accuracy: 1e-9)
        XCTAssertEqual(back.focusX, 0.6, accuracy: 1e-9)
        XCTAssertEqual(back.focusY, 0.5, accuracy: 1e-9)
        // Zoomed out, as far as half the size that shows the whole photo in the window (Dec. 17, 2026).
        let out = PadFraming.zoomed(hand.storyHand!, by: 0.01, right, box: screen, open: w, inStory: true)
        XCTAssertEqual(out.zoom * cover(right), 0.5 * min(w.width / 1600, w.height / 1067), accuracy: 1e-9)
        // And a drag moves the photo with the finger.
        let moved = PadFraming.moved(hand.storyHand!, dx: -30, dy: 0, right, box: screen, open: w, inStory: true)
        XCTAssertEqual(story({ var q = hand; q.storyHand = moved; return q }()).x, h.x - 30, accuracy: 1e-6)
    }

    /// The end card's scenery on the iPad: an art-bank framing zoomed out for the phone more than covers the part
    /// left of the deck there (feedback #111, #165), its point above the weather card as far as the photo allows;
    /// one zoomed in further stays so.
    func testScenery() {
        let open = pad.editionOpen
        var out = Photo(src: "demo:15", width: 1600, height: 1067)
        out.hand = HandFraming(zoom: 0.5, focusX: 0.5, focusY: 0.4)
        let p = PadFraming.scenery(out, on: pad.screen)
        XCTAssertEqual(p.hand?.zoom ?? 0, 1.18, accuracy: 1e-9)
        XCTAssertEqual(p.hand?.focusX ?? 0, 0.5, accuracy: 1e-9)
        let f = PadFraming.frame(p, box: pad.screen, open: open)
        XCTAssertLessThanOrEqual(f.x, 1e-9)
        XCTAssertLessThanOrEqual(f.y, 1e-9)
        XCTAssertGreaterThanOrEqual(f.x + f.width, pad.deckLeft - 1e-6)
        XCTAssertGreaterThanOrEqual(f.y + f.height, pad.screen.height - 1e-6)
        XCTAssertEqual(f.y + 0.4 * f.height, max(pad.editionSubject.midY, 820 - 0.6 * f.height), accuracy: 0.5)
        var near = out
        near.hand = HandFraming(zoom: 1.3, focusX: 0.6, focusY: 0.5)
        XCTAssertEqual(PadFraming.scenery(near, on: pad.screen).hand?.zoom, 1.3)
        XCTAssertNil(PadFraming.scenery(Photo(src: "demo:16"), on: pad.screen).hand)
    }

    /// Plain bars in the file are left out: the picture inside them is framed.
    func testBarsLeftOut() {
        let p = Photo(src: "demo:5", width: 1600, height: 1600, roi: [0.3, 0.3, 0.7, 0.7], content: [0, 0.2, 1, 0.8])
        let f = PadFraming.frame(p, box: ScreenSize(width: 680, height: 440))
        XCTAssertEqual(f.crop, [0, 0.2, 1, 0.8])
    }

    /// Gallery mode on the iPad (feedback #113): the photo whole in the middle of the screen; a pinch zooms
    /// about the point between the fingers; let go, it covers the screen on a side where it's longer, and stays
    /// on it where it's shorter.
    func testGallery() {
        let screen = ScreenSize(width: 1376, height: 1032)
        // A 3:2 photo is as wide as the screen allows, and centered up and down.
        let wide = Photo(src: "demo:1", width: 4000, height: 2666, roi: [0.2, 0.2, 0.8, 0.8])
        let f = PadGallery.fit(wide, screen: screen, margin: 24)
        XCTAssertEqual(f.width, 1328, accuracy: 0.01)
        XCTAssertEqual(f.height, 1328 * 2666 / 4000, accuracy: 0.01)
        XCTAssertEqual(f.midX, 688, accuracy: 0.01)
        XCTAssertEqual(f.midY, 516, accuracy: 0.01)
        // A portrait is as tall as the screen allows.
        let tall = Photo(src: "demo:2", width: 2000, height: 3000, roi: [0.2, 0.2, 0.8, 0.8])
        let t = PadGallery.fit(tall, screen: screen, margin: 24)
        XCTAssertEqual(t.height, 984, accuracy: 0.01)
        XCTAssertEqual(t.width, 656, accuracy: 0.01)
        // Plain bars in the file are left out: the picture inside them is what's fitted.
        let barred = Photo(src: "demo:3", width: 1600, height: 1600, roi: [0.3, 0.3, 0.7, 0.7],
                           content: [0, 0.2, 1, 0.8])
        let b = PadGallery.fit(barred, screen: screen, margin: 24)
        XCTAssertEqual(b.width / b.height, 1 / 0.6, accuracy: 0.001)

        // Zooming about the screen's middle doesn't move it; about another point, that point stays put.
        let still = PadGallery.zoomed(pan: (0, 0), from: 1, to: 2, at: (688, 516), screen: screen)
        XCTAssertEqual(still.x, 0, accuracy: 1e-9)
        XCTAssertEqual(still.y, 0, accuracy: 1e-9)
        let pan = PadGallery.zoomed(pan: (10, -20), from: 1.5, to: 3, at: (1000, 300), screen: screen)
        // The photo point under (1000, 300) before: (point - middle - pan) / zoom; after, it's there again.
        let qx = (1000 - 688 - 10) / 1.5, qy = (300 - 516 + 20) / 1.5
        XCTAssertEqual(688 + qx * 3 + pan.x, 1000, accuracy: 1e-9)
        XCTAssertEqual(516 + qy * 3 + pan.y, 300, accuracy: 1e-9)

        // A pinch can go a little under whole and a little past the most; let go, whole to five times.
        XCTAssertEqual(PadGallery.clampedZoom(0.5, pinching: true), PadGallery.pinchUnder)
        XCTAssertEqual(PadGallery.clampedZoom(0.5, pinching: false), 1)
        XCTAssertEqual(PadGallery.clampedZoom(9, pinching: false), 5)
        XCTAssertEqual(PadGallery.clampedZoom(2.5, pinching: false), 2.5)

        // Whole, it's shorter than the screen both ways, so it stays on it: moved no further than the margin
        // across, and the black above and below it up and down.
        let whole = PadGallery.settled(pan: (500, -500), zoom: 1, fit: f, screen: screen)
        XCTAssertEqual(whole.x, 24, accuracy: 0.01)
        XCTAssertEqual(whole.y, -(1032 - f.height) / 2, accuracy: 0.01)
        // Zoomed in twice, it covers the screen: moved no further than its edges.
        let zoomed = PadGallery.settled(pan: (5000, 5000), zoom: 2, fit: f, screen: screen)
        XCTAssertEqual(zoomed.x, (2 * f.width - 1376) / 2, accuracy: 0.01)
        XCTAssertEqual(zoomed.y, (2 * f.height - 1032) / 2, accuracy: 0.01)
        let inside = PadGallery.settled(pan: (100, -50), zoom: 2, fit: f, screen: screen)
        XCTAssertEqual(inside.x, 100, accuracy: 1e-9)
        XCTAssertEqual(inside.y, -50, accuracy: 1e-9)
    }
}
