import Foundation

/// A rectangle on the screen, in points.
public struct PadRect: Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var maxX: Double { x + width }
    public var maxY: Double { y + height }
    public var midX: Double { x + width / 2 }
    public var midY: Double { y + height / 2 }
}

/// The iPad in landscape: the owner's working mockup of Dec. 13, 2026 ("deck on the right, two-card story"),
/// drawn on a 1180 by 820 screen and scaled to the iPad's.
///
/// The edition: the story's photo fills the screen; the cards stand upright in a deck down the right side, the
/// one in front full size, two above and two below it smaller and fainter. Opened, the card flies to the left and grows
/// into the story's details (section, headline, byline, when it was published, the author, Down the Rabbit
/// Hole), while the story card rises on the right over the photo, which is reframed behind it into a window
/// above the caption. As the reader scrolls, each photo shows in its break, its caption held under the window.
public struct PadLayout: Hashable, Sendable {
    public let screen: ScreenSize
    /// The scale from the mockup's screen.
    public let k: Double

    public static let design = ScreenSize(width: 1180, height: 820)

    public init(screen: ScreenSize) {
        self.screen = screen
        k = min(screen.width / Self.design.width, screen.height / Self.design.height)
    }

    /// Whether the screen is wide enough for it: an iPad in landscape, the app full screen or nearly. In
    /// portrait, in Split View and on a phone, the phone's layout.
    public static func fits(_ screen: ScreenSize) -> Bool {
        screen.width >= 960 && screen.width > screen.height * 1.2
    }

    // MARK: The edition's deck

    /// The phone's edition card, drawn at this scale in the deck: 240 points wide on the mockup's screen (the
    /// owner, Dec. 14, 2026: "I think the cards on edition view are too large. Make them 40% smaller. It's ok if
    /// a third and fourth card are visible in the stack"; the mockup's were 400).
    public var cardScale: Double { 240 * k / Motion.cardWidth }
    public var cardWidth: Double { Motion.cardWidth * cardScale }
    public var cardHeight: Double { Motion.cardHeight * cardScale }

    /// The middle of the card in front: 56 points from the right edge, halfway down.
    public var deckX: Double { screen.width - 56 * k - cardWidth / 2 }
    public var deckY: Double { screen.height / 2 }
    /// From the middle of the card in front to the next one's. Further out, the cards close up (`cardPose`).
    public var deckStep: Double { cardHeight * 0.7 }
    /// Where the deck starts: the photo's open part is to the left of it.
    public var deckLeft: Double { deckX - cardWidth / 2 - 24 * k }
    /// Behind the edition, the open part: left of the deck, under the masthead. A framing set by hand is measured
    /// from its middle. The weather card covers its lower left, so a photo's subject goes above that
    /// (`editionSubject`), and a map or chart above it or beside it (`editionWhole`).
    public var editionOpen: PadRect {
        PadRect(x: 0, y: 110 * k, width: deckLeft, height: screen.height - 140 * k)
    }

    /// Where the day's weather card stands on the edition: at the foot of the details card's place, as wide as it.
    /// Its text doesn't scale with the screen, so its height with a full forecast is about the same on every iPad.
    public var weatherCard: PadRect {
        let height: Double = 296
        return PadRect(x: infoCard.x, y: infoCard.maxY - height, width: infoCard.width, height: height)
    }

    /// Behind the edition, where a photo's subject goes: the open part less the weather card (the owner, Dec. 23,
    /// 2026, feedback #154, #161). From the masthead to a little below the weather card's top, and a
    /// little right of the middle, since the space right of the card is open too: where the owner put the
    /// subjects of eight photos that day, by hand.
    public var editionSubject: PadRect {
        let x: Double = 110 * k, y: Double = editionOpen.y
        return PadRect(x: x, y: y, width: deckLeft - x, height: weatherCard.y + 44 * k - y)
    }

    /// Behind the edition, where a map or chart is shown whole, none of it under the weather card: above the card,
    /// or beside it.
    public var editionWhole: [PadRect] {
        let y: Double = editionOpen.y, gap: Double = 12 * k
        let side: Double = weatherCard.maxX + gap
        return [PadRect(x: 0, y: y, width: deckLeft, height: weatherCard.y - gap - y),
                PadRect(x: side, y: y, width: deckLeft - side, height: editionOpen.height)]
    }

    /// A card `rel` steps from the one in front (negative: above it), as in the mockup: upright, in a straight
    /// column, smaller and fainter further away. The second card out on each side shows past the first, closer
    /// to it, and the third only just, so the deck stays on the screen: two cards above the one in front and two
    /// below.
    public func cardPose(_ rel: Double) -> (y: Double, scale: Double, opacity: Double, z: Double) {
        let a: Double = abs(rel)
        let scale: Double = max(0.6, 1 - 0.18 * a)
        let opacity: Double = max(0, min(1, 1 - 0.25 * a))
        // How far out, in steps: one to the first card, then closer.
        let reach: Double
        if a <= 1 {
            reach = a
        } else if a <= 2 {
            reach = 1 + (a - 1) * 0.59
        } else {
            reach = 1.59 + (a - 2) * 0.43
        }
        let way: Double = rel < 0 ? -1 : 1
        return (deckY + way * reach * deckStep, scale, opacity, 100 - a * 10)
    }

    /// Drags of at least this far, or as fast, move the deck a card (as in the mockup: 70 points, 0.45 points
    /// a millisecond).
    public var commitDistance: Double { 70 * k }
    public static let commitSpeed: Double = 450

    /// Where a drag lets go: the cards to move by (-1, 0 or 1; negative is up the edition, to the previous).
    public func step(drag dy: Double, velocity vy: Double) -> Int {
        if dy <= -commitDistance || vy <= -Self.commitSpeed { return 1 }
        if dy >= commitDistance || vy >= Self.commitSpeed { return -1 }
        return 0
    }

    /// The deck's give past its first or last card: the drag is followed at a third of the finger's distance.
    public static func rubberBand(_ dy: Double, atStart: Bool, atEnd: Bool) -> Double {
        if (dy > 0 && atStart) || (dy < 0 && atEnd) { return dy / 3 }
        return dy
    }

    // MARK: The story

    /// The card's fold as it flies from the deck to the details card's place, `flight` going from 0 to 1 (or
    /// back, as it returns): over the first half it folds as The Rabbit Hole does on the phone, its bottom half
    /// up and then its right half over, all folded halfway; over the second it unfolds, flat as it lands (the
    /// owner, Dec. 15, 2026: "as it's moving it folds then unfolds to reveal the sidecar. It should land
    /// unfolded"). Nil at either end, where it's flat. The whole card, `height` tall, folds.
    public static func flightFold(_ flight: Double, height: Double) -> Motion.Fold? {
        let t: Double = min(1, max(0, flight))
        let amount: Double = 1 - abs(2 * t - 1)
        guard amount > 0.01 else { return nil }
        return Motion.Fold(amount: amount, flap: .bottom, sheetHeight: height, offset: 0)
    }

    /// The story changing (the owner, Dec. 16, 2026: "when you swipe up on the sidecar, it should flow up off
    /// the screen and there should be a little gap before the next card appears. It should unfold, and then stay
    /// unfolded. Once something is unfolded it stays unfolded."). The details card leaves flat, flowing up off
    /// the screen (`way` 1, to the next story; down for the one before, -1) as the story on the right slides
    /// away; for a moment no card is there; then the next story's appears in its place as a folded square and
    /// unfolds, flat where the card was, and stays so. (Before, feedback #114: the card folded away as the next
    /// unfolded.) `t` goes from 0 to 1 at a steady pace over `turnSeconds`; each part eases on its own.
    public func turnPose(_ t: Double, way: Int) -> PadTurnPose {
        let s: Double = min(1, max(0, t)) * Self.turnSeconds
        let leave: Double = Self.turnLeaveSeconds
        let shows: Double = leave + Self.turnGapSeconds
        if s < leave {
            let u: Double = s / leave
            return PadTurnPose(leaving: turnTravel(way: way) * u * u * (3 - 2 * u), arriving: false, fold: nil,
                               opacity: 0)
        }
        if s < shows { return PadTurnPose(leaving: nil, arriving: false, fold: nil, opacity: 0) }
        let u: Double = min(1, (s - shows) / Self.turnUnfoldSeconds)
        let amount: Double = 1 - u
        // To the next story it opens downward, as The Rabbit Hole does on the phone; to the one before, upward.
        let fold: Motion.Fold? = amount > 0.01
            ? Motion.Fold(amount: amount, flap: way < 0 ? .top : .bottom, sheetHeight: infoCard.height, offset: 0)
            : nil
        // The folded square comes in over the first moments, rather than all at once.
        return PadTurnPose(leaving: nil, arriving: true, fold: fold, opacity: min(1, u / 0.15))
    }

    /// The details card leaving takes this long; then the gap; then the next one unfolding.
    public static let turnLeaveSeconds: Double = 0.42
    public static let turnGapSeconds: Double = 0.16
    public static let turnUnfoldSeconds: Double = 0.5
    public static var turnSeconds: Double { turnLeaveSeconds + turnGapSeconds + turnUnfoldSeconds }

    /// How far the details card goes to be off the screen, shadow and all: up past the top (`way` 1, negative)
    /// or down past the bottom (-1).
    public func turnTravel(way: Int) -> Double {
        let r: PadRect = infoCard
        let shadow: Double = 44
        return way < 0 ? screen.height - r.y + shadow : -(r.maxY + shadow)
    }

    /// The story's details, on the left: the card in front flies here and grows.
    public var infoCard: PadRect {
        PadRect(x: 40 * k, y: 40 * k, width: 400 * k, height: screen.height - 80 * k)
    }

    /// The column the story scrolls in, on the right, and its cards' width.
    public var columnX: Double { 464 * k }
    public var columnWidth: Double { screen.width - columnX }
    public var storyCardWidth: Double { columnWidth - 36 * k }
    public var columnTop: Double { 40 * k }
    /// The story card covers the screen below its top, past the bottom (the mockup's 800, from 40 down).
    public var firstCardMinHeight: Double { screen.height - 20 * k }

    /// Where a story's first card starts as it opens: low, with only its top (the section and the subhead)
    /// above the screen's bottom, the lead photo filling the screen above it; scrolled, the card rises over the
    /// photo (the owner, Dec. 16, 2026, feedback #123). `cardTop` is how far below the card's top its subhead
    /// ends, as measured; until it is, a guess. A subhead too long for that leaves the card at `columnTop`.
    /// However short the subhead, the card starts no lower than `storyStartShare` of the way down, some of the
    /// story's text under it (feedback #156).
    public func storyStart(cardTop: Double?) -> Double {
        let shown: Double = (cardTop ?? 150 * k) + 16 * k
        return max(columnTop, min(screen.height * Self.storyStartShare, screen.height - shown))
    }

    /// The lowest a story's first card starts, as a share of the screen's height: where the owner put it (Dec. 23,
    /// 2026, feedback #156).
    public static let storyStartShare: Double = 0.615

    /// Where the story's text breaks for its photos on the iPad (feedback #116, #118, #122). The feed puts the
    /// lead photo's break about four paragraphs in, for the phone; on the iPad's wider card those fill a third
    /// of the screen, and the card covering the screen was left empty below them. Instead the first card takes
    /// paragraphs until it covers the screen (`cover`), and the lead photo's break comes after them; never
    /// sooner than the feed's, and with at least one paragraph after it (a short story's first card ends where
    /// its text does). Later breaks stay where they were, at least two paragraphs after the one before; one
    /// that no longer fits is left out, as the feed leaves them out.
    ///
    /// `head`: the first card's height with its heading and no paragraphs; `heights`: each paragraph's height
    /// at the card's width, from the first, as many as were measured; `gap`: the space between paragraphs.
    /// Too few measured to cover the screen, while more are to come: the feed's breaks, unchanged.
    public static func cardBreaks(_ breaks: [Int], paragraphs n: Int, head: Double, heights: [Double],
                                  gap: Double, cover: Double) -> [Int] {
        guard let lead = breaks.first, n >= 2 else { return breaks }
        var height: Double = head
        var fill: Int?
        for (i, h) in heights.prefix(n).enumerated() {
            height += h + (i > 0 ? gap : 0)
            if height >= cover {
                fill = i + 1
                break
            }
        }
        if fill == nil {
            // The whole story measured short of the screen: all but its last paragraph.
            guard heights.count >= n else { return breaks }
            fill = n
        }
        var out: [Int] = [min(max(lead, fill ?? lead), n - 1)]
        for b in breaks.dropFirst() {
            let a: Int = max(b, (out.last ?? 0) + 2)
            if a > n - 1 { break }
            out.append(a)
        }
        return out
    }

    /// The photo's window, above its caption: the story card's width, the mockup's 680 by 440, its middle a
    /// little above the screen's.
    public var window: PadRect {
        let w: Double = storyCardWidth
        let h: Double = min(w * 440 / 680, screen.height - 180 * k)
        let y: Double = max(40 * k, (screen.height - h) / 2 - 54 * k)
        return PadRect(x: columnX, y: y, width: w, height: h)
    }

    /// The open space as a story opens: right of the details card, from its top to the story card, which starts at
    /// `start`. The lead photo's subject goes in the middle of it (the owner, Dec. 23, 2026, feedback #166), and
    /// moves to the window, further down, for the photo's break. Nil if a long subhead leaves little open above the
    /// card: the photo is in the window from the start.
    public func opening(start: Double) -> PadRect? {
        let height: Double = start - 12 * k - columnTop
        guard height >= window.height / 2 else { return nil }
        return PadRect(x: window.x, y: columnTop, width: window.width, height: height)
    }

    /// Whether the lead photo shows in the story's opening rather than in its break: more of the screen is open above
    /// the first card, its top at `cardTop`, than below it, where the break has come up (its middle at `breakMid`;
    /// nil, no break). The first card covers the screen in between (`cardBreaks`), so the photo moves behind it.
    public func showsOpening(cardTop: Double, breakMid: Double?) -> Bool {
        let below: Double = breakMid.map { screen.height - ($0 - gapHeight / 2) } ?? 0
        return cardTop > max(0, below)
    }

    /// Where a caption stops as it rises with the card above it, and holds until the next card covers it:
    /// just under the window.
    public var captionStop: Double { window.maxY + 12 * k }
    /// How far below the card above a caption follows it.
    public var captionFollow: Double { 16 * k }

    /// A photo's break between two cards: the window's height and room for its caption.
    public var gapHeight: Double { window.height + 140 * k }

    /// How far below the screen's bottom a photo's break is when the photo changes to it.
    public var photoLead: Double { 80 * k }

    /// The photo to show in the window: the last one whose break is on the screen, or is about to come up on it. So
    /// it changes just before its caption appears at the bottom (the owner, Dec. 24, 2026, feedback #174). It was the
    /// one whose break was nearest the window's middle: after a short card, the next photo's caption was up under the
    /// one before. `gapMids` are the
    /// middles of the story's breaks on the screen, in order; no breaks, the lead photo. A break counts only if those
    /// before it do: while the breaks are laid out again as a story opens, a later one's old place can be above the
    /// first one's new place, and for a moment the second photo was picked (feedback #158: a note about the lead
    /// photo named the second).
    public func photoIndex(gapMids: [Double]) -> Int {
        let line: Double = screen.height + photoLead + gapHeight / 2
        return max(0, gapMids.prefix { $0 <= line }.count - 1)
    }

    /// Pulled down this far past the story's top, it closes.
    public var pullToClose: Double { 90 * k }
    /// Scrolled this far past its end, the next story in the edition opens.
    public var pushToNext: Double { 60 * k }

    /// In a story, a swipe sideways anywhere, either way, goes back to the edition (feedback #121): mostly
    /// sideways, and far enough, or a quick flick. Up and down are the story's and the details card's.
    public func swipesBack(dx: Double, dy: Double, vx: Double) -> Bool {
        guard abs(dx) > abs(dy) * 1.6 else { return false }
        return abs(dx) > 110 * k || (abs(dx) > 40 * k && abs(vx) > 700)
    }

    // MARK: The stack on the left

    /// While a story is open, the edition cards of the stories before and after it stand behind its details
    /// card (the owner, Dec. 14, 2026: "Maybe the sidebar card also has the story cards from those stories behind
    /// it, like they are in the edition view"). They're smaller, and the one before peeks out above the details
    /// card, the one after below it. Two away, a card is tucked out of sight behind, ready to come out.
    /// `rel`: the cards from the open story's (not 0; negative is up the edition, before it).
    /// The scale is the deck card's: these are 0.88 of the details card's width (0.8 two away), whatever the
    /// deck's size.
    public func stackPose(_ rel: Int) -> (y: Double, scale: Double, opacity: Double, z: Double) {
        let a: Int = abs(rel)
        let scale: Double = (a <= 1 ? 0.88 : 0.8) * infoCard.width / cardWidth
        let half: Double = cardHeight * scale / 2
        let peek: Double = a <= 1 ? stackPeek : 0
        let y: Double = rel < 0 ? infoCard.y - peek + half : infoCard.maxY + peek - half
        return (y, scale, a <= 1 ? 1 : 0, 100 - Double(a) * 10)
    }

    /// How much of the cards before and after shows past the details card.
    public var stackPeek: Double { 22 * k }

    /// The details card pulled down past its top, or pushed up past its end, this far and let go: the story
    /// before or after it opens. Or a quick flick: at least `turnFlick` past, still moving outward at
    /// `turnFlickSpeed` points a second.
    public var turnPull: Double { 56 * k }
    public var turnFlick: Double { 16 * k }
    public static let turnFlickSpeed: Double = 300
}

/// Where the story change is on the left (`PadLayout.turnPose`): the details card leaving, or the next one's
/// unfolding in its place.
public struct PadTurnPose: Equatable, Sendable {
    /// How far the details card leaving has moved, in points (up, negative); nil once it's off the screen.
    public var leaving: Double?
    /// Whether the next story's details card shows yet.
    public var arriving: Bool
    /// Its fold as it opens: nil once it's flat, and before it shows.
    public var fold: Motion.Fold?
    /// How clear it is as it comes in.
    public var opacity: Double

    public init(leaving: Double?, arriving: Bool, fold: Motion.Fold?, opacity: Double) {
        self.leaving = leaving
        self.arriving = arriving
        self.fold = fold
        self.opacity = opacity
    }
}

/// The details card on the left pulled past either end while a story is open on the iPad (the owner, Dec. 14,
/// 2026: "swiping up or down on the sidebar card (on the left) takes you to the next or previous story"). The
/// details scroll on their own, so a swipe that scrolls them doesn't turn; a pull past their top or end does,
/// as the story card on the right closes when pulled past its top. Details that fit on the card can't scroll,
/// so there any swipe up or down pulls past an end.
public struct PadPull: Sendable {
    /// How far past the top (positive: pulled down) or the end (negative: pushed up), in points.
    public private(set) var amount: Double = 0
    private var recent: [Sample] = []

    private struct Sample: Sendable {
        var time: Double
        var amount: Double
    }

    public init() {}

    /// The details scrolled: `offset` from their top (negative past it), `content` their height, `visible` the
    /// card's, at `time` (seconds).
    public mutating func scrolled(offset: Double, content: Double, visible: Double, at time: Double) {
        let past: Double = offset - max(0, content - visible)
        if offset < 0 {
            amount = -offset
        } else if past > 0 {
            amount = -past
        } else {
            amount = 0
        }
        recent.append(Sample(time: time, amount: amount))
        recent.removeAll { $0.time < time - 0.2 }
    }

    /// Let go at `time`: the stories to move by (-1 the one before, 1 the one after, 0 to stay).
    public func turn(_ pad: PadLayout, at time: Double) -> Int {
        let a: Double = abs(amount)
        guard a > 0 else { return 0 }
        let way: Int = amount > 0 ? -1 : 1
        if a >= pad.turnPull { return way }
        guard a >= pad.turnFlick else { return 0 }
        // How fast it was still going outward in the last tenth of a second.
        let lately: [Sample] = recent.filter { $0.time >= time - 0.1 }
        guard let first = lately.first, let last = lately.last, last.time - first.time > 0.008 else { return 0 }
        let outward: Double = (last.amount - first.amount) * (amount > 0 ? 1 : -1)
        return outward / (last.time - first.time) >= PadLayout.turnFlickSpeed ? way : 0
    }
}

/// Framing on the iPad. Behind the edition, the photo's subject goes in the open space left of the deck (the
/// owner, Dec. 14, 2026: "framings on the iPad need to gravitate to the open space on the left") and above the
/// weather card (Dec. 23, feedback #154): the photo covers the screen from its left edge to the deck, or nearly,
/// and its region of interest is brought there (`PadLayout.editionSubject`), its middle as near the middle of it
/// as the photo's edges allow. Where the photo ends under the deck, a blurred copy of it fills the rest. In a
/// story (`inStory`, `open` the story's window), the photo covers the whole screen, behind the cards, its region
/// in the middle of the window, the empty space in the story where its break comes, as on the phone (feedback
/// #120, Dec. 16, 2026).
///
/// Photos are large (the owner, Dec. 23, 2026, feedback #157). One whose
/// region doesn't fit while it covers that part is only a little smaller than covers it, over the blurred copy;
/// one of people is made smaller only as far as shows them all; a person small in the photo is brought closer. A
/// map or chart is shown whole in the open part. In a story the photo covers the screen if it can show its
/// region in the window that way; if not, it need only cover the window (`windowFrame`). A framing set by hand
/// is used as it is, on the edition (`Photo.hand`) or in the story (`Photo.storyHand`), where it was set: its
/// zoom is of the size that covers that part (the screen, in a story), and its point goes in the middle of the
/// open part. Plain bars in the file are left out, as on the phone.
public enum PadFraming {
    public static func frame(_ photo: Photo, box: ScreenSize, open: PadRect? = nil,
                             inStory: Bool = false) -> PhotoFrame {
        if let c = photo.contentBox {
            var f = frame(Framing.cropped(photo, to: c), box: box, open: open, inStory: inStory)
            f.crop = photo.content
            return f
        }
        if let hand = photo.hand(inPadStory: inStory) {
            // One set in a story before it had an opening of its own is measured from the window.
            let from: PadRect? = inStory && hand.follows != true ? open.map { _ in PadLayout(screen: box).window } : open
            return handFrame(photo, hand, box: box, open: from, inStory: inStory)
        }
        let (w, h) = Framing.drawnSize(photo)
        let room: PadRect = self.room(box, open)
        if photo.whole {
            // A map or chart: whole, in the middle of the open part; behind the edition, clear of the weather
            // card, above it or beside it, whichever shows it larger.
            func fit(_ r: PadRect) -> Double { min(r.width / w, r.height / h) }
            let rooms: [PadRect] = inStory || open == nil ? [room] : PadLayout(screen: box).editionWhole
            let room: PadRect = rooms.max { fit($0) < fit($1) } ?? room
            let s: Double = fit(room)
            let dw: Double = w * s, dh: Double = h * s
            return made(photo, scale: s, x: room.midX - dw / 2, y: room.midY - dh / 2, dw: dw, dh: dh, box: box)
        }
        return inStory ? storyFrame(photo, w: w, h: h, box: box, window: room)
            : editionFrame(photo, w: w, h: h, box: box, open: open)
    }

    /// Behind the edition: covering the part left of the deck, zoomed in no more than it takes to bring the region
    /// into the subject's place; or, if it can't be brought there whole, a little smaller than that, over the
    /// blurred copy, its middle there.
    static func editionFrame(_ photo: Photo, w: Double, h: Double, box: ScreenSize, open: PadRect?) -> PhotoFrame {
        let part: PadRect = covered(box, open)
        let room: PadRect = subjectRoom(box, open)
        let r = photo.region
        let rw: Double = max(0.01, r.x1 - r.x0) * w, rh: Double = max(0.01, r.y1 - r.y0) * h
        let sCover: Double = max(part.width / w, part.height / h)
        // Never narrower than the part left of the deck: no blurred bars at its sides.
        let sWide: Double = part.width / w
        let sRoom: Double = min(room.width * 0.92 / rw, room.height * 0.92 / rh)
        // The people or animals to keep in view, side to side: the people the photo is about, or, in a scene,
        // whoever is in it.
        let living: (x0: Double, x1: Double)? = photo.keepBox.flatMap { k in
            guard photo.keepsLiving else { return nil }
            return photo.kind == .subject ? (r.x0, r.x1) : (k.x0, k.x1)
        }
        var s: Double = sCover
        if !photo.fill {
            if let z = coverScale(r, w: w, h: h, part: part, room: room, from: sCover,
                                  to: min(sRoom, sCover * maxZoom)) {
                s = z
            } else {
                s = max(sWide, min(sCover, max(sRoom, sCover * leastCover)))
            }
            if photo.kind == .subject, photo.solo {
                // One person small in the photo is brought closer, so they're large on the screen.
                s = max(s, min(sCover * soloZoom, min(part.width / rw, part.height / rh) * soloShare))
            }
            // They're all in view, even if it takes the photo's whole width.
            if let living {
                s = max(sWide, min(s, part.width * 0.96 / (max(0.01, living.x1 - living.x0) * w)))
            }
            // Big lettering isn't cut in the middle of a word by the deck (feedback #163; on the phone, #28).
            if let widest = letters(photo).map({ $0.x1 - $0.x0 }).max() {
                s = max(sWide, min(s, part.width * 0.96 / (max(0.01, widest) * w)))
            }
        }
        let dw: Double = w * s, dh: Double = h * s
        var wantX: Double = room.midX - (r.x0 + r.x1) / 2 * dw
        if let living {
            wantX = brought(living.x0, living.x1, dw, into: part, from: wantX)
        } else {
            wantX = brought(letters(photo), dw, into: part, from: wantX)
        }
        let x: Double = place(wantX, size: dw, from: part.x, to: part.maxX)
        // The region's top (a person's head) stays on the screen, however tall the region.
        let wantY: Double = max(part.y - r.y0 * dh, room.midY - (r.y0 + r.y1) / 2 * dh)
        // One shorter than the screen can move up, its subject clear of the weather card, a little past the top if
        // it takes that, as long as it reaches `leastFoot` of the way down (the blurred copy below, mostly behind
        // the weather card); it never sits below the middle (feedback #110, the owner: "it's too low, needs to be
        // centered vertically").
        let y: Double = dh < part.height - 0.5
            ? min(part.midY - dh / 2, max(min(part.y, part.height * leastFoot - dh), wantY))
            : place(wantY, size: dh, from: part.y, to: part.maxY)
        return made(photo, scale: s, x: x, y: y, dw: dw, dh: dh, box: box)
    }

    /// Behind a story: covering the screen, if that shows the region in the window, zoomed in no more than it
    /// takes; if not, covering only the window (`windowFrame`).
    static func storyFrame(_ photo: Photo, w: Double, h: Double, box: ScreenSize, window room: PadRect) -> PhotoFrame {
        let part: PadRect = covered(box, room, inStory: true)
        let r = photo.region
        let rw: Double = max(0.01, r.x1 - r.x0) * w, rh: Double = max(0.01, r.y1 - r.y0) * h
        let sCover: Double = max(part.width / w, part.height / h)
        let sRoom: Double = min(room.width * 0.92 / rw, room.height * 0.92 / rh)
        var s: Double = sCover
        if !photo.fill, let z = coverScale(r, w: w, h: h, part: part, room: room, from: sCover,
                                           to: min(sRoom, sCover * maxZoom)) {
            s = z
        }
        let dw: Double = w * s, dh: Double = h * s
        let x: Double = place(room.midX - (r.x0 + r.x1) / 2 * dw, size: dw, from: part.x, to: part.maxX)
        let y: Double = place(room.midY - (r.y0 + r.y1) / 2 * dh, size: dh, from: part.y, to: part.maxY)
        if photo.fill || inside(r, x: x, y: y, dw: dw, dh: dh, room) {
            return kept(made(photo, scale: s, x: x, y: y, dw: dw, dh: dh, box: box), photo, w: w, h: h, box: box, window: room)
        }
        // People are zoomed out until they fit the window (feedback #136, #137). A scene isn't: it stays as large
        // as the screen, in area, whatever its shape (feedback #159, #160, #162, where the owner zoomed three that
        // had been zoomed out to 50-60% back to 86-111%, and before that a tall one from 57% to 72%).
        var least: Double = sRoom
        if photo.kind == .scene {
            least = max(sRoom, (box.width * box.height / (w * h)).squareRoot())
        } else if photo.solo, let head = headWidth(photo) {
            // One person alone needn't fit whole: only far enough out that their face is still large (feedback #167).
            least = max(sRoom, room.height * storyFace / (head * w))
        }
        return kept(windowFrame(photo, w: w, h: h, region: r, box: box, window: room, cover: sCover, fit: least), photo,
                    w: w, h: h, box: box, window: room)
    }

    /// In a story, a scene's big lettering isn't cut by the screen's side or the details card (feedback #175: the last
    /// word across a building was), if there's a good deal of it (`storyLettering`), not a sign at one side; with none,
    /// the object in focus is whole in the window (feedback #173: a memorial's plaque was behind the details card and the
    /// caption), unless a bigger, surer one is beside it (`Photo.outdone`). The photo moves as little as that takes, still
    /// covering the window, and is only slightly smaller (`leastCover`) if that's what all the lettering needs. A photo
    /// of a sign, a line of it most of the photo's width (`signWidth`), is as small as shows it all (feedback #176).
    static func kept(_ f: PhotoFrame, _ photo: Photo, w: Double, h: Double, box: ScreenSize, window: PadRect) -> PhotoFrame {
        guard photo.kind == .scene, !photo.fill, !photo.keepsLiving else { return f }
        let left: Double = PadLayout(screen: box).infoCard.maxX
        let space = PadRect(x: left, y: window.y, width: box.width - left, height: window.height)
        let spans = lettering(photo) >= storyLettering ? letters(photo) : []
        let sign: Bool = spans.contains { $0.x1 - $0.x0 >= signWidth }
        var s: Double = f.scale, x: Double = f.x, y: Double = f.y
        if let x0 = spans.map({ $0.x0 }).min(), let x1 = spans.map({ $0.x1 }).max() {
            let fits: Double = max(space.width * 0.96 / (max(0.01, x1 - x0) * w), window.width / w, window.height / h)
            if fits < s, sign || fits >= s * leastCover {
                x = window.midX - (window.midX - x) / s * fits
                y = window.midY - (window.midY - y) / s * fits
                s = fits
            }
            x = brought(spans, w * s, into: space, from: x)
        } else if photo.keepLabel == Photo.mainObject, !photo.outdone, let k = photo.keepBox {
            x = brought(k.x0, k.x1, w * s, into: space, from: x)
            // The same, up and down: `brought` with the window on its side.
            y = brought(k.y0, k.y1, h * s, into: PadRect(x: space.y, y: 0, width: space.height, height: 0), from: y)
        } else {
            return f
        }
        let dw: Double = w * s, dh: Double = h * s
        x = place(x, size: dw, from: window.x, to: window.maxX)
        y = place(y, size: dh, from: window.y, to: window.maxY)
        return made(photo, scale: s, x: x, y: y, dw: dw, dh: dh, box: box)
    }

    /// Behind the edition, a photo that can't show its region while it covers the part left of the deck is at
    /// least this share of the size that covers it. It was 0.8, and often less (feedback #155, #157, #163, #164: the
    /// owner zoomed photos at 65-77% to 92-95%; two scenes were left at 76%, only moved).
    static let leastCover: Double = 0.92
    static let leastFoot: Double = 0.8
    /// In a story, one person's face is at least this share of the window's height, as far as the photo's size that
    /// covers the screen allows. The three the owner zoomed by hand are 42%, 47% and 63% of it (feedback #167, #136,
    /// and Dec. 14, 2026).
    static let storyFace: Double = 0.42

    /// The main face's width, as a fraction of the photo's: `Photo.heads` has each a little wider than the face.
    static func headWidth(_ photo: Photo) -> Double? {
        let spans: [Double] = stride(from: 0, to: photo.heads.count - 1, by: 2).map { photo.heads[$0 + 1] - photo.heads[$0] }
        return spans.max().flatMap { $0 > 0 ? $0 / 1.3 : nil }
    }
    /// One person alone is brought closer until their region takes this share of the screen, up to `soloZoom`
    /// times the size that covers the part left of the deck (feedback #157: zoomed by hand from 100% to 141%).
    static let soloShare: Double = 0.7
    static let soloZoom: Double = 1.4

    /// The least of the photo's width its big lettering is across, for a story to keep it uncut, and a line's width that
    /// makes it a photo of a sign.
    static let storyLettering: Double = 0.4
    static let signWidth: Double = 0.6

    /// How much of the photo's width its big lettering is across, its lines side by side.
    static func lettering(_ photo: Photo) -> Double {
        var total: Double = 0, end: Double = 0
        for t in letters(photo).sorted(by: { $0.x0 < $1.x0 }) {
            total += max(0, t.x1 - max(t.x0, end))
            end = max(end, t.x1)
        }
        return total
    }

    /// The photo's big lettering that isn't to be cut, as on the phone: none where there's someone to keep whole.
    static func letters(_ photo: Photo) -> [(x0: Double, x1: Double)] {
        photo.keepsLiving ? [] : photo.letterSpans
    }

    /// A photo's left edge, `dw` wide, moved as little as brings `x0` to `x1` of it into `part`, if it fits there.
    static func brought(_ x0: Double, _ x1: Double, _ dw: Double, into part: PadRect, from x: Double) -> Double {
        let margin: Double = part.width * 0.02
        guard (x1 - x0) * dw <= part.width - 2 * margin + 0.5 else { return x }
        return min(part.maxX - margin - x1 * dw, max(part.x + margin - x0 * dw, x))
    }

    /// The same for lines of lettering: all of them, or, if they're too far apart, the widest.
    static func brought(_ spans: [(x0: Double, x1: Double)], _ dw: Double, into part: PadRect,
                        from x: Double) -> Double {
        guard let widest = spans.max(by: { $0.x1 - $0.x0 < $1.x1 - $1.x0 }) else { return x }
        let x0: Double = spans.map { $0.x0 }.min() ?? 0, x1: Double = spans.map { $0.x1 }.max() ?? 1
        if (x1 - x0) * dw <= part.width * 0.96 + 0.5 { return brought(x0, x1, dw, into: part, from: x) }
        return brought(widest.x0, widest.x1, dw, into: part, from: x)
    }

    /// Where a photo's subject goes behind the edition: clear of the weather card (`PadLayout.editionSubject`).
    /// The whole box, when there's no open part.
    static func subjectRoom(_ box: ScreenSize, _ open: PadRect?) -> PadRect {
        open == nil ? room(box, nil) : PadLayout(screen: box).editionSubject
    }

    /// The region, in a photo drawn at `x`, `y`, `dw` by `dh`, inside `room`.
    static func inside(_ r: (x0: Double, y0: Double, x1: Double, y1: Double), x: Double, y: Double, dw: Double,
                       dh: Double, _ room: PadRect) -> Bool {
        x + r.x0 * dw >= room.x - 0.5 && x + r.x1 * dw <= room.maxX + 0.5
            && y + r.y0 * dh >= room.y - 0.5 && y + r.y1 * dh <= room.maxY + 0.5
    }

    /// In a story, a photo that can't show its region in the window while it covers the screen need only cover
    /// the window: the cards cover most of the rest, and the blurred copy fills what's left. Its region's middle
    /// goes in the window's middle, and a region too big for the window is zoomed out toward fitting it, but
    /// only as far as keeps its middle there with the window covered. Where the photo's edge keeps the region's
    /// middle from the window's middle even at the size that covers the screen, the photo's edge stops at the
    /// window's. The owner reframed two such photos in a story so (feedback #136, #137, Dec. 17, 2026): a face
    /// low in the photo, cut by the card below the window, zoomed out to 74% and centered in it; a row of people
    /// at a long table zoomed out to 85%, more of them in the window.
    static func windowFrame(_ photo: Photo, w: Double, h: Double,
                            region r: (x0: Double, y0: Double, x1: Double, y1: Double), box: ScreenSize,
                            window: PadRect, cover sCover: Double, fit sFit: Double) -> PhotoFrame {
        let cx: Double = (r.x0 + r.x1) / 2, cy: Double = (r.y0 + r.y1) / 2
        // The least size that covers the window, and on each side, the least at which the region's middle can
        // sit at the window's middle with the window covered (none, if not even at the size covering the screen).
        let sWindow: Double = max(window.width / w, window.height / h)
        func centered(_ c: Double, _ length: Double, _ photoLength: Double) -> Double {
            let need: Double = length / (2 * max(1e-3, min(c, 1 - c))) / photoLength
            return need <= sCover + 1e-9 ? need : 0
        }
        let need: Double = max(sWindow, centered(cx, window.width, w), centered(cy, window.height, h))
        let s: Double = min(sCover, max(sFit, need))
        let dw: Double = w * s, dh: Double = h * s
        let x: Double = place(window.midX - cx * dw, size: dw, from: window.x, to: window.maxX)
        var y: Double = place(window.midY - cy * dh, size: dh, from: window.y, to: window.maxY)
        // One person too large to fit whole: the top of their head stays in the window.
        if photo.kind == .subject, photo.solo, (r.y1 - r.y0) * dh > window.height, let top = photo.headTop {
            y = min(window.y, max(y, window.y - top * dh))
        }
        return made(photo, scale: s, x: x, y: y, dw: dw, dh: dh, box: box)
    }

    /// Covering the part left of the deck, a photo may be zoomed in this far past the size that just covers
    /// it, to bring its region into the open part.
    static let maxZoom: Double = 1.6

    /// Where the photo's subject goes: the open part, or the whole box.
    static func room(_ box: ScreenSize, _ open: PadRect?) -> PadRect {
        open ?? PadRect(x: 0, y: 0, width: box.width, height: box.height)
    }

    /// What the photo has to cover: the screen from its left edge to the deck (the open part's right side), top
    /// to bottom; the whole box in a story, or when there's no open part.
    static func covered(_ box: ScreenSize, _ open: PadRect?, inStory: Bool = false) -> PadRect {
        guard let open, !inStory else { return PadRect(x: 0, y: 0, width: box.width, height: box.height) }
        return PadRect(x: 0, y: 0, width: min(box.width, open.maxX), height: box.height)
    }

    static func made(_ photo: Photo, scale s: Double, x: Double, y: Double, dw: Double, dh: Double,
                     box: ScreenSize) -> PhotoFrame {
        let fills: Bool = x <= 0.5 && y <= 0.5 && x + dw >= box.width - 0.5 && y + dh >= box.height - 0.5
        return PhotoFrame(scale: s, x: x, y: y, width: dw, height: dh, fillsScreen: fills, isScene: photo.kind == .scene,
                          driftXMin: 0, driftXMax: 0, driftYMin: 0, driftYMax: 0, storyY: y,
                          whole: photo.whole && dw <= box.width + 0.5 && dh <= box.height + 0.5)
    }

    /// The least scale from `from` to `to` at which the photo covers `part` with its region inside `room`.
    static func coverScale(_ r: (x0: Double, y0: Double, x1: Double, y1: Double), w: Double, h: Double, part: PadRect,
                           room: PadRect, from: Double, to: Double) -> Double? {
        guard to >= from else { return nil }
        let steps = 40
        for i in 0...steps {
            let s: Double = from + (to - from) * Double(i) / Double(steps)
            let dw: Double = w * s, dh: Double = h * s
            let xOK: Bool = max(part.maxX - dw, room.x - r.x0 * dw) <= min(part.x, room.maxX - r.x1 * dw) + 0.5
            let yOK: Bool = max(part.maxY - dh, room.y - r.y0 * dh) <= min(part.y, room.maxY - r.y1 * dh) + 0.5
            if xOK && yOK { return s }
        }
        return nil
    }

    /// An edge for a photo `size` long, to cover from `from` to `to`: as wanted, but covering that stretch if
    /// the photo is longer than it, and inside it if shorter.
    static func place(_ want: Double, size: Double, from: Double, to: Double) -> Double {
        if size >= to - from { return min(from, max(to - size, want)) }
        return min(to - size, max(from, want))
    }

    // MARK: Framing by hand

    /// The end card's scenery for the iPad. The art bank's framings were set on the phone, where zooming out
    /// past the size that fills the screen shows more of a wide scene across its narrow screen. On the iPad the
    /// part left of the deck already shows most of a landscape's width, and zoomed out the photo sits small over
    /// the blurred copy: the owner reframed one from 51% to 100% there (feedback #111), and one from 100% to 118%
    /// (#165). There it's at least `sceneryZoom` of the size that covers that part, and the point the art bank
    /// put in the middle of the phone's open space goes above the weather card, as a story's subject does.
    public static func scenery(_ photo: Photo, on screen: ScreenSize) -> Photo {
        var p = photo
        guard var h = p.hand else { return p }
        h.zoom = max(sceneryZoom, h.zoom)
        let pad = PadLayout(screen: screen)
        let (dw, dh) = Framing.drawnSize(photo)
        let part: PadRect = covered(screen, pad.editionOpen)
        let height: Double = dh * max(part.width / dw, part.height / dh) * h.zoom
        h.focusY += (pad.editionOpen.midY - pad.editionSubject.midY) / height
        p.hand = h
        return p
    }

    static let sceneryZoom: Double = 1.18

    /// The photo framed by `hand`: at its zoom of the size that covers the part left of the deck (the screen,
    /// in a story), its point in the middle of the open part (the story's window), as near as the photo's
    /// edges allow. Shorter than the screen, across or down, it can go anywhere on it (the owner, Dec. 17,
    /// 2026: "Need to be able to move the zoomed out photo anywhere"); longer, it covers it, or the part left of
    /// the deck, as before. Put past the screen's edges by hand (`HandFraming.free`), it stays there, as long as
    /// some of it is on the screen (feedback #138).
    static func handFrame(_ photo: Photo, _ hand: HandFraming, box: ScreenSize, open: PadRect?,
                          inStory: Bool = false) -> PhotoFrame {
        let (w, h) = Framing.drawnSize(photo)
        let room: PadRect = self.room(box, open)
        let part: PadRect = covered(box, open, inStory: inStory)
        let s: Double = max(part.width / w, part.height / h) * hand.zoom
        let dw: Double = w * s, dh: Double = h * s
        let free: Bool = hand.free == true
        let x: Double = handPlace(room.midX - hand.focusX * dw, size: dw, from: part.x, to: part.maxX,
                                  screen: box.width, free: free)
        let y: Double = handPlace(room.midY - hand.focusY * dh, size: dh, from: part.y, to: part.maxY,
                                  screen: box.height, free: free)
        return made(photo, scale: s, x: x, y: y, dw: dw, dh: dh, box: box)
    }

    /// An edge for a photo set by hand: where `place` would let it go, or anywhere on the screen (covering it,
    /// if the photo is longer than the screen); `free`, past the screen's edges as long as some of it stays on
    /// the screen (`Framing.handRange`).
    static func handPlace(_ want: Double, size: Double, from: Double, to: Double, screen: Double,
                          free: Bool = false) -> Double {
        let before: (lo: Double, hi: Double) = size >= to - from ? (to - size, from) : (from, to - size)
        let r = Framing.handRange(size, screen: screen, free: free, also: before)
        return min(r.hi, max(r.lo, want))
    }

    /// The framing a frame shows, as a framing set by hand: where reframing on the iPad starts. A frame a
    /// framing set by hand couldn't show inside the screen's edges (a photo in a story covering only the
    /// window, `windowFrame`) is marked as put past them, so it shows where it was.
    public static func handFraming(of f: PhotoFrame, box: ScreenSize, open: PadRect?,
                                   inStory: Bool = false) -> HandFraming {
        let s: Double = max(1e-9, f.scale)
        let w: Double = f.width / s, h: Double = f.height / s
        let room: PadRect = self.room(box, open)
        let part: PadRect = covered(box, open, inStory: inStory)
        let cover: Double = max(part.width / w, part.height / h)
        var out = HandFraming(zoom: f.scale / cover,
                              focusX: (room.midX - f.x) / max(1, f.width),
                              focusY: (room.midY - f.y) / max(1, f.height))
        let photo = Photo(src: "", width: w, height: h)
        if Framing.moves(handFrame(photo, out, box: box, open: open, inStory: inStory), from: f) { out.free = true }
        if inStory { out.follows = true }
        return out
    }

    /// A hand framing moved by a finger's drag of `dx`, `dy` points: the photo follows the finger.
    public static func moved(_ hand: HandFraming, dx: Double, dy: Double, _ photo: Photo, box: ScreenSize,
                             open: PadRect?, inStory: Bool = false) -> HandFraming {
        let (w, h) = Framing.drawnSize(photo)
        let part: PadRect = covered(box, open, inStory: inStory)
        let s: Double = max(part.width / w, part.height / h) * hand.zoom
        var out = hand
        out.focusX = hand.focusX - dx / (w * s)
        out.focusY = hand.focusY - dy / (h * s)
        out.free = true
        return out
    }

    /// A hand framing zoomed by a pinch (`factor` > 1 zooms in): from `HandFraming.leastOfWhole` of the size
    /// that shows the whole photo in the open part (the story's window, in a story) to `HandFraming.most` times
    /// the size that covers the part left of the deck (the screen).
    public static func zoomed(_ hand: HandFraming, by factor: Double, _ photo: Photo, box: ScreenSize,
                              open: PadRect?, inStory: Bool = false) -> HandFraming {
        let (w, h) = Framing.drawnSize(photo)
        let part: PadRect = covered(box, open, inStory: inStory)
        let room: PadRect = self.room(box, open)
        let whole: Double = min(room.width / w, room.height / h)
        let least: Double = HandFraming.leastOfWhole * whole / max(part.width / w, part.height / h)
        var out = hand
        out.zoom = min(HandFraming.most, max(least, hand.zoom * factor))
        return out
    }

    /// The hand framing as it shows, once the photo has stopped at the edges: a drag past one leaves nothing
    /// to undo.
    public static func settled(_ hand: HandFraming, _ photo: Photo, box: ScreenSize, open: PadRect?,
                               inStory: Bool = false) -> HandFraming {
        let p: Photo = photo.contentBox.map { Framing.cropped(photo, to: $0) } ?? photo
        let shown: PhotoFrame = handFrame(p, hand, box: box, open: open, inStory: inStory)
        var out: HandFraming = handFraming(of: shown, box: box, open: open, inStory: inStory)
        // Past the screen's edges only if it's there (`Framing.settled`).
        if hand.free == true {
            var bound = hand
            bound.free = nil
            out.free = Framing.moves(shown, from: handFrame(p, bound, box: box, open: open, inStory: inStory))
                ? true : nil
        }
        return out
    }
}

/// Gallery mode on the iPad, with the phone's controls (the owner, Dec. 15, 2026, feedback #113). A tap on a
/// photo's break in a story opens it: the photo whole in the middle of the screen, on black (`fit`), its caption at the
/// bottom. Two fingers zoom it, about the point between them (`zoomed`), from whole to `maxZoom` times that; one
/// finger, or two on a trackpad, moves it; let go, it stays where it can be seen (`settled`); a tap closes it.
/// The photo is drawn at `fit`, scaled by the zoom about the screen's middle (the fit's middle) and then moved by
/// the pan.
public enum PadGallery {
    /// As far in as two fingers can zoom: five times the whole photo, as on the phone.
    public static let maxZoom: Double = Motion.galleryZoomMax
    /// While pinching, the photo can go this much smaller than whole, and springs back when let go.
    public static let pinchUnder: Double = 0.85

    /// The photo whole on the screen, inside `margin` from its edges, in the middle of it (plain bars in the file
    /// left out, as everywhere).
    public static func fit(_ photo: Photo, screen: ScreenSize, margin: Double) -> PadRect {
        let (w, h) = Framing.drawnSize(photo)
        let roomW: Double = max(1, screen.width - 2 * margin), roomH: Double = max(1, screen.height - 2 * margin)
        let s: Double = min(roomW / w, roomH / h)
        let fw: Double = w * s, fh: Double = h * s
        return PadRect(x: (screen.width - fw) / 2, y: (screen.height - fh) / 2, width: fw, height: fh)
    }

    /// The pan that keeps the point under the fingers (`at`, on the screen) where it is as the zoom goes from
    /// `from` to `to`.
    public static func zoomed(pan: (x: Double, y: Double), from z0: Double, to z1: Double,
                              at point: (x: Double, y: Double), screen: ScreenSize) -> (x: Double, y: Double) {
        let cx: Double = screen.width / 2, cy: Double = screen.height / 2
        let r: Double = z1 / max(0.0001, z0)
        return (x: point.x - cx - (point.x - cx - pan.x) * r, y: point.y - cy - (point.y - cy - pan.y) * r)
    }

    /// The zoom a pinch can reach: a little smaller than whole while the fingers are down (`pinching`), whole to
    /// `maxZoom` once let go.
    public static func clampedZoom(_ z: Double, pinching: Bool) -> Double {
        min(maxZoom * (pinching ? 1.1 : 1), max(pinching ? pinchUnder : 1, z))
    }

    /// Where the photo stays once let go, at zoom `z`: on each side, one longer than the screen covers it (no
    /// black past its edges), one shorter stays wholly on it.
    public static func settled(pan: (x: Double, y: Double), zoom z: Double, fit: PadRect,
                               screen: ScreenSize) -> (x: Double, y: Double) {
        (x: within(pan.x, size: fit.width * z, screen: screen.width),
         y: within(pan.y, size: fit.height * z, screen: screen.height))
    }

    /// A move along one side of a photo `size` long whose middle is the screen's before the move.
    static func within(_ move: Double, size: Double, screen: Double) -> Double {
        let limit: Double = abs(size - screen) / 2
        return min(limit, max(-limit, move))
    }
}
