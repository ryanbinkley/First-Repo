import Foundation

/// The mockup's motion (`docs/adn-app/story-engine/edition-logic.js`), ported number for number: where the
/// edition's cards sit as they're swiped, how long each move takes, the card stretching into a story, the
/// photos' slow drift, and The Rabbit Hole's fold and rest. The final design (the owner, round 26) has plain
/// cards; The Rabbit Hole is the one thing that folds.
///
/// Distances are in points. The mockup's screen is 390 by 844; measurements it makes as fractions of the
/// screen stay fractions here, the rest are the same number of points on every phone.
public enum Motion {
    // MARK: - Timing (seconds)

    /// A whole swipe between stories on the edition (FAST_MS); shorter swipes take a share of it.
    public static let swipeSeconds = 1.0
    /// A sideways swipe between stories while reading one (SWIPE_MS).
    public static let storySwipeSeconds = 0.42
    /// The story layer fading away over the edition at the end of a sideways swipe (HANDOFF_MS).
    public static let handoffSeconds = 0.32
    /// A card stretching open into its story (OPEN_MS).
    public static let openSeconds = 0.82
    /// A story pulled part-way open falling back to its card.
    public static let fallBackSeconds = 0.5
    /// A story opened from The Rabbit Hole shows as its edition card, as a tapped card does, for this long after
    /// the black lifts, and then opens (the owner, Dec. 10, 2026: "so the user sees it expand").
    public static let relatedHoldSeconds = 0.2
    /// Each leg of a photo's drift (DRIFT_MS), and how often the edition moves to a story's next photo
    /// (ROTATE_MS), crossfading over `photoFadeSeconds`.
    public static let driftSeconds = 9.0
    public static let rotateSeconds = 8.0
    public static let photoFadeSeconds = 1.6
    /// The black after a story lifting (DUR), and how long it waits for the next photo at least and at most
    /// (BLACK_MIN, LOAD_CAP).
    public static let blackFadeSeconds = 0.46
    public static let blackMinSeconds = 0.06
    public static let loadCapSeconds = 1.2
    /// How long the page holds as The Rabbit Hole lands in the middle of the screen: long enough to end the
    /// swipe that carried it there, then the next swipe scrolls on (feedback #53; END_REST was a second).
    public static let restSeconds = StoryGeometry.restSeconds

    // MARK: - The edition

    /// The edition card: the owner's Dec. 5, 2026 size, 30% wider and 20% taller than the mockup's 244 by
    /// 300 (CARD_W), for more of the headline and summary.
    public static let cardWidth: Double = 317
    public static let cardHeight: Double = 360
    /// Side cards wait this much lower (ARC_DROP), at this size (the owner: 70% of the middle card, almost
    /// covered by it; the mockup's PLAIN_SCALE was 0.494), this far from the screen's edges (EDGE).
    public static let arcDrop: Double = 58
    public static let sideScale: Double = 0.7
    public static let edgeGap: Double = 8
    /// Letting go past this share of the screen's width moves to the next story; less springs back.
    public static let commitAt: Double = 0.3
    /// Swiping up: letting go past this share of the way opens the story; less falls back.
    public static let openAt: Double = 0.22
    /// A flick (points per second) finishes a swipe or an opening however far it got.
    public static let flickSpeed: Double = 500
    public static let openFlickSpeed: Double = 600

    /// A swipe on the edition moves between stories unless it goes clearly up or down: more than `axisLock`
    /// times as far up as across. A thumb swiping across often starts a little upward, and with an even split
    /// that opened the story instead (the owner, Dec. 6, 2026, feedback #56, #58). A story's own sideways
    /// swipe uses the same lock the other way.
    public static let axisLock: Double = 1.2
    /// A swipe taken for an upward one turns into a sideways one once the finger has gone this far across,
    /// and further across than up (by `axisLock`): the story it had started to open closes again.
    public static let turnSidewaysAt: Double = 32

    public enum SwipeAxis: Sendable { case sideways, up, down }

    /// Which way a swipe on the edition goes, from the finger's first movement.
    public static func swipeAxis(tx: Double, ty: Double) -> SwipeAxis {
        guard abs(ty) > abs(tx) * axisLock else { return .sideways }
        return ty < 0 ? .up : .down
    }

    /// An upward swipe has turned into one across.
    public static func turnsSideways(tx: Double, ty: Double) -> Bool {
        abs(tx) >= turnSidewaysAt && abs(tx) > abs(ty) * axisLock
    }

    /// The card's top: 40 points above the bottom of the screen.
    public static func cardTop(_ screen: ScreenSize) -> Double { screen.height - 40 - cardHeight }

    /// Where an edition card sits, `rel` steps from the middle (negative: to the left). Side cards wait lower,
    /// smaller and a little faded at the screen's edges, and arc up into place as they come in; past one step
    /// away they slide off (the mockup's edPose).
    public struct CardPose: Equatable, Sendable {
        /// The card's middle.
        public var x: Double
        public var y: Double
        public var scale: Double
        public var opacity: Double
        /// Nearer the middle is in front.
        public var z: Double
    }

    public static func cardPose(_ rel: Double, on screen: ScreenSize) -> CardPose {
        let W = screen.width
        let ar = abs(rel), t = min(ar, 1)
        let sg: Double = rel < 0 ? -1 : 1
        let side = W - edgeGap - cardWidth / 2 * sideScale - W / 2
        let x = W / 2 + sg * (ar <= 1 ? side * ar : side + (ar - 1) * 260)
        let scale = 1 - (1 - sideScale) * t
        let m = min(ar, 1.4)
        let y = cardTop(screen) + cardHeight / 2 + arcDrop * m * m
        return CardPose(x: x, y: y, scale: scale, opacity: 1 - 0.2 * t, z: 50 - (ar * 10).rounded())
    }

    /// How long a swipe on the edition takes to finish from `from` to `to` (points of travel).
    public static func swipeDuration(from: Double, to: Double, width: Double) -> Double {
        swipeSeconds * max(0.25, abs(to - from) / width)
    }

    // MARK: - Opening a story

    /// Stories start this far from the top of the screen (S_TOP), this far in from its sides (S_SIDE).
    public static let storyTop: Double = 56
    public static let storySide: Double = 14

    /// Room above a story's first card to scroll up into (tl().open): as long as the card's trip from the
    /// edition to the top. Scrolling up into it folds the story back into its card.
    public static func lead(_ screen: ScreenSize, top: Double = storyTop) -> Double { cardTop(screen) - top }

    /// The card stretching open: `op` 0 is the edition card, 1 the story's first card, its top at `top` and
    /// its bottom at `bottom` (the mockup's winFor). `storyAlpha` is how far the story's own heading has
    /// faded in over the edition card's text, in the first sixth of the stretch.
    public struct Window: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var storyAlpha: Double
    }

    public static func window(_ op: Double, bottom: Double, on screen: ScreenSize, top: Double = storyTop) -> Window {
        let x0 = (screen.width - cardWidth) / 2, y0 = cardTop(screen), b0 = y0 + cardHeight
        let storyWidth = screen.width - 2 * storySide
        let x = x0 + (storySide - x0) * op
        let w = cardWidth + (storyWidth - cardWidth) * op
        let y = y0 + (top - y0) * op
        let b = b0 + (bottom - b0) * op
        return Window(x: x, y: y, width: w, height: b - y, storyAlpha: clamp(op / 0.16, 0, 1))
    }

    /// As a story opens, the masthead blurs away (`mastheadFade`), the edition's cards and progress line fade
    /// (`cardsAlpha`), and the story's black background comes up behind it (`storyBackground`).
    public static func mastheadFade(_ op: Double) -> Double { clamp(op / 0.5, 0, 1) }
    public static func cardsAlpha(_ op: Double) -> Double { 1 - clamp(op / 0.2, 0, 1) }
    public static func storyBackground(_ op: Double) -> Double { clamp((op - 0.1) / 0.6, 0, 1) }

    /// How long the opening (or falling back) takes from `from` to `to`.
    public static func openDuration(from: Double, to: Double, seconds: Double = openSeconds) -> Double {
        max(0.14, seconds * abs(to - from))
    }

    /// Letting go part-way into the lead: back open (scrolled to `lead`) or closed (0).
    public static func settle(_ y: Double, lead: Double) -> Double { y < lead * 0.6 ? 0 : lead }

    /// How long scrolling from `from` to `to` takes as the story settles.
    public static func settleDuration(from: Double, to: Double, lead: Double) -> Double {
        openSeconds * clamp(abs(to - from) / max(1, lead), 0.3, 1)
    }

    // MARK: - Swiping in a story

    /// Letting go past this share of the screen (SWIPE_AT) moves to the other story.
    public static let storySwipeAt: Double = 0.3
    /// The other story's edition card comes in from this many steps out (SW_REACH).
    public static let swipeReach: Double = 1.5

    /// Where the other story's edition card is when the swipe is `progress` of the way across: arcing in from
    /// `swipeReach` steps out to the middle.
    public static func incomingCardSteps(_ progress: Double) -> Double { swipeReach * (1 - clamp(progress, 0, 1)) }
    /// The cards either side of the incoming one are all there by this share of the swipe (the owner,
    /// Dec. 6, 2026: from its start, with the incoming card).
    public static let sidesInAt: Double = 0.12

    public static func storySwipeDuration(from: Double, to: Double, width: Double) -> Double {
        max(0.16, storySwipeSeconds * abs(to - from) / width)
    }

    // MARK: - The end of a story

    /// Reading on past The Rabbit Hole, the photo fades to black over `outDistance` points of scrolling;
    /// `blackDistance` points later, as The Rabbit Hole leaves the screen, the reader is on the edition.
    public static let outDistance: Double = 300
    public static let blackDistance: Double = 160

    /// The story's photo, fading to black: 1 until the fade starts, 0 once it's done. `endTop` and `endHeight`
    /// are The Rabbit Hole's place in the column.
    public static func photoAlpha(scroll y: Double, endTop: Double, endHeight: Double) -> Double {
        1 - clamp((y - (endTop + endHeight - blackDistance - outDistance)) / outDistance, 0, 1)
    }

    /// The reader has scrolled The Rabbit Hole off the top: on to the edition.
    public static func pastTheEnd(scroll y: Double, endTop: Double, endHeight: Double) -> Bool { y >= endTop + endHeight }

    /// One swipe on past The Rabbit Hole carries the reader on to the edition's next story, fading to black
    /// (the owner, Dec. 8, 2026: it took two or three swipes to scroll it all the way off the top, more than
    /// half a screen from where it lands). Carried on once the page is `carryOnDistance` past where The Rabbit
    /// Hole lands, or past where its bottom is on screen if it's too tall to land whole.
    public static let carryOnDistance: Double = 40

    public static func carryOnAt(endTop: Double, height: Double, on screen: ScreenSize, top: Double = storyTop) -> Double {
        let landed = restAt(endTop: endTop, height: height, on: screen, top: top)
        let bottomShown = endTop + height + carryOnDistance - screen.height
        return max(landed, bottomShown) + carryOnDistance
    }

    // MARK: - The Rabbit Hole

    /// Where The Rabbit Hole stops to rest: centered on the screen, or at `top` if it's taller than that
    /// (rhStop).
    public static func rabbitHoleStop(height: Double, on screen: ScreenSize, top: Double = storyTop) -> Double {
        max(top, ((screen.height - height) / 2).rounded())
    }

    // MARK: - Photo stops (the owner, Dec. 5, 2026)

    /// A photo's caption rises this far behind the card above it, then stops this far above the bottom of the
    /// screen (rounds 20 and 27).
    public static let captionFollow: Double = 480
    public static let captionStopAbove: Double = 110
    /// The caption starts to fade as the next card comes within this of it.
    public static let captionFadeFrom: Double = 22
    /// How far the photo can be zoomed out (to see all of it) and in, in gallery mode.
    public static let galleryZoomMin: Double = 0.4
    public static let galleryZoomMax: Double = 5
    /// A pinch opens gallery mode wherever a photo shows between the cards over at least this many points
    /// of the screen's height (the owner, Dec. 6, 2026, feedback #38), not only while its caption holds.
    public static let galleryRoom: Double = 180
    /// In gallery mode a tap on the photo closes it, as the X does (the owner, Dec. 10, 2026): a touch that moved
    /// less than `galleryTapSlop` points and lifted within `galleryTapSeconds`, with no pinch while it was down.
    /// Anything more moves the photo.
    public static let galleryTapSlop: Double = 10
    public static let galleryTapSeconds: Double = 0.35

    public static func closesGallery(dx: Double, dy: Double, seconds: Double, pinched: Bool) -> Bool {
        !pinched && (dx * dx + dy * dy).squareRoot() < galleryTapSlop && seconds <= galleryTapSeconds
    }

    /// The scroll position at which a photo's caption lands in its spot: rising `captionFollow` behind the
    /// card above, its bottom reaches `captionStopAbove` over the bottom of the screen, and holds there as the
    /// story scrolls on (feedback #33, #34). `gapTop` is the photo's gap in the column, as the cards are reported.
    public static func photoStop(gapTop: Double, captionHeight: Double, on screen: ScreenSize) -> Double {
        gapTop - (screen.height - captionStopAbove - captionHeight - captionFollow)
    }

    /// The scroll position at which The Rabbit Hole is at its stop.
    public static func restAt(endTop: Double, height: Double, on screen: ScreenSize, top: Double = storyTop) -> Double {
        endTop - rabbitHoleStop(height: height, on: screen, top: top)
    }

    /// A card rising from the bottom unfolds over this many points (UNF_R); one leaving folds away as its
    /// bottom edge moves from `foldStart` to `foldEnd` (FOLD_START, FOLD_END).
    public static func unfoldRise(_ screen: ScreenSize) -> Double { (screen.height * 0.46).rounded() }
    public static func foldStart(_ screen: ScreenSize) -> Double { (screen.height * 0.5).rounded() }
    public static func foldEnd(_ screen: ScreenSize) -> Double { (screen.height * 0.18).rounded() }

    /// A sheet of paper folding: `amount` 0 is flat, 1 a small square. Folding, the flap (half the sheet) goes
    /// first and then the right half over the left; unfolding plays it backwards, so a card opens left to right
    /// and then top to bottom. `sheetHeight` is the part of the card that folds, starting `offset` points down
    /// it; the rest of the card stays flat.
    public struct Fold: Equatable, Sendable {
        public enum Flap: Sendable { case bottom, top }
        public var amount: Double
        public var flap: Flap
        public var sheetHeight: Double
        public var offset: Double
    }

    /// The Rabbit Hole's fold with its top at `top` on screen (the mockup's storyVals): coming up from the
    /// bottom it arrives as a folded square and opens, all open by the time it stops; leaving, it folds away at
    /// the top. Nil while it's flat.
    public static func rabbitHoleFold(top rhTop: Double, height rhH: Double, on screen: ScreenSize,
                                      storyTop: Double = storyTop) -> Fold? {
        let H = screen.height
        let stop = rabbitHoleStop(height: rhH, on: screen, top: storyTop)
        let rise = min(unfoldRise(screen), H - stop)
        if rhTop > H - rise && rhTop < H + 40 {
            let sheet = min(rhH, unfoldRise(screen) + 30)
            return Fold(amount: 1 - clamp((H - rhTop) / rise, 0, 1), flap: .bottom, sheetHeight: sheet, offset: 0)
        }
        let bottom = rhTop + rhH, start = foldStart(screen)
        if bottom < start && bottom > -60 {
            let sheet = min(rhH, start)
            let g = clamp((start - bottom) / max(60, start - foldEnd(screen)), 0, 1)
            return Fold(amount: g, flap: .top, sheetHeight: sheet, offset: rhH - sheet)
        }
        return nil
    }

    /// The folding angles (degrees) for `amount`: `flap` turns the flap over (B_MAX at most), then `half`
    /// turns the right half over the left (A_MAX). `lift` raises the right half as it turns; `crease` is how
    /// dark the creases are.
    public struct FoldAngles: Equatable, Sendable {
        public var half: Double
        public var flap: Double
        public var lift: Double
        public var crease: Double
    }

    public static let halfMax: Double = 174
    public static let flapMax: Double = 177
    public static let creaseMax: Double = 0.09

    public static func foldAngles(_ amount: Double) -> FoldAngles {
        let ka = clamp((amount - 0.5) / 0.5, 0, 1), kb = clamp(amount / 0.5, 0, 1)
        return FoldAngles(half: halfMax * ease(ka), flap: flapMax * ease(kb), lift: ka, crease: creaseMax * clamp(amount * 4, 0, 1))
    }

    // MARK: - Photos

    /// Where a photo is in its slow drift: scaled by `s` about its middle, then moved by `x` and `y`. `h` is the
    /// heading it's wandering on.
    public struct Pose: Equatable, Sendable {
        public var s: Double
        public var x: Double
        public var y: Double
        public var h: Double

        public init(s: Double = 1, x: Double = 0, y: Double = 0, h: Double = 0) {
            self.s = s
            self.x = x
            self.y = y
            self.h = h
        }

        public static let still = Pose()

        /// `t` of the way from `self` to `to`, as the drift is drawn (linearly).
        public func toward(_ to: Pose, _ t: Double) -> Pose {
            let k = clamp(t, 0, 1)
            return Pose(s: s + (to.s - s) * k, x: x + (to.x - x) * k, y: y + (to.y - y) * k, h: to.h)
        }
    }

    /// The next waypoint of a photo's endless drift (the mockup's drift): each leg starts where the last one
    /// ended, at a constant slow speed, inside the slack its frame allows; wide scenes wander further.
    /// Obituaries and tragedies (`quiet`) barely move.
    public static func drift<R: RandomNumberGenerator>(quiet: Bool, from prev: Pose?, frame F: PhotoFrame,
                                                       using rng: inout R) -> Pose {
        func r() -> Double { Double.random(in: 0..<1, using: &rng) }
        let sMin = 1.0
        let sMax = quiet ? 1.025 : (F.isScene ? 1.04 : 1.06)
        var xmin = min(F.driftXMin, 0), xmax = max(F.driftXMax, 0)
        var ymin = min(F.driftYMin, 0), ymax = max(F.driftYMax, 0)
        if quiet {
            xmin *= 0.3
            xmax *= 0.3
            ymin *= 0.3
            ymax *= 0.3
        }
        guard let prev else {
            let s = sMin + r() * (sMax - sMin) * 0.5
            let x = xmin + r() * (xmax - xmin)
            let y = ymin + r() * (ymax - ymin)
            return Pose(s: s, x: x, y: y, h: r() * Double.pi * 2)
        }
        var h = prev.h + (r() - 0.5) * 1.4
        let step: Double = quiet ? 3 : (F.isScene ? 14 + r() * 8 : 6 + r() * 4)
        var x = prev.x + cos(h) * step
        var y = prev.y + sin(h) * step * 0.6
        if x < xmin || x > xmax {
            x = clamp(x, xmin, xmax)
            h = Double.pi - h
        }
        if y < ymin || y > ymax {
            y = clamp(y, ymin, ymax)
            h = -h
        }
        let ds: Double = quiet ? 0.008 : 0.02
        let s = clamp(prev.s + (r() - 0.5) * ds, sMin, sMax)
        return Pose(s: s, x: x, y: y, h: h)
    }

    // MARK: - Easing

    /// The mockup's curves: `easeOut` (cubic) for moves that follow a finger, `ease` (in and out) for moves
    /// that start from rest.
    public static func easeOut(_ k: Double) -> Double { 1 - pow(1 - k, 3) }
    public static func ease(_ k: Double) -> Double { k < 0.5 ? 2 * k * k : 1 - pow(-2 * k + 2, 2) / 2 }
    public static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { max(lo, min(hi, v)) }
}
