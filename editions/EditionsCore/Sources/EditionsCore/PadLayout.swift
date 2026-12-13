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
/// one in front full size, the ones above and below it smaller. Opened, the card flies to the left and grows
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

    /// The phone's edition card, drawn this much larger in the deck: 400 points wide on the mockup's screen.
    public var cardScale: Double { 400 * k / Motion.cardWidth }
    public var cardWidth: Double { Motion.cardWidth * cardScale }
    public var cardHeight: Double { Motion.cardHeight * cardScale }

    /// The middle of the card in front: 56 points from the right edge, halfway down.
    public var deckX: Double { screen.width - 56 * k - cardWidth / 2 }
    public var deckY: Double { screen.height / 2 }
    /// From one card's middle to the next one's.
    public var deckStep: Double { cardHeight * 0.84 }
    /// Where the deck starts: the photo's open part is to the left of it.
    public var deckLeft: Double { deckX - cardWidth / 2 - 24 * k }

    /// A card `rel` steps from the one in front (negative: above it), as in the mockup: upright, in a straight
    /// column, smaller and fainter further away.
    public func cardPose(_ rel: Double) -> (y: Double, scale: Double, opacity: Double, z: Double) {
        let a: Double = abs(rel)
        let scale: Double = max(0.6, 1 - 0.18 * a)
        let opacity: Double = max(0, min(1, 1.25 - 0.5 * a))
        return (deckY + rel * deckStep, scale, opacity, 100 - a * 10)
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

    /// The photo's window, above its caption: the story card's width, the mockup's 680 by 440, its middle a
    /// little above the screen's.
    public var window: PadRect {
        let w: Double = storyCardWidth
        let h: Double = min(w * 440 / 680, screen.height - 180 * k)
        let y: Double = max(40 * k, (screen.height - h) / 2 - 54 * k)
        return PadRect(x: columnX, y: y, width: w, height: h)
    }

    /// Where a caption stops as it rises with the card above it, and holds until the next card covers it:
    /// just under the window.
    public var captionStop: Double { window.maxY + 12 * k }
    /// How far below the card above a caption follows it.
    public var captionFollow: Double { 16 * k }

    /// A photo's break between two cards: the window's height and room for its caption.
    public var gapHeight: Double { window.height + 140 * k }

    /// The photo to show in the window: the one whose break is nearest the window's middle. `gapMids` are the
    /// middles of the story's breaks on the screen, in order; no breaks, the lead photo.
    public func photoIndex(gapMids: [Double]) -> Int {
        guard !gapMids.isEmpty else { return 0 }
        var best = 0
        var bestDistance: Double = .infinity
        for (i, mid) in gapMids.enumerated() {
            let d: Double = abs(mid - window.midY)
            if d < bestDistance {
                best = i
                bestDistance = d
            }
        }
        return best
    }

    /// Pulled down this far past the story's top, it closes.
    public var pullToClose: Double { 90 * k }
    /// Scrolled this far past its end, the next story in the edition opens.
    public var pushToNext: Double { 60 * k }
}

/// Framing on the iPad: a photo covering a box (the screen behind the edition, or the story's window), with
/// its region of interest in view, in `open` where it can (the part of the screen left of the deck). If the
/// region can't fit while the photo covers the box, the photo is shown smaller, over a blurred copy of itself;
/// a map or chart is shown whole. Plain bars in the file are left out, as on the phone.
public enum PadFraming {
    public static func frame(_ photo: Photo, box: ScreenSize, open: PadRect? = nil) -> PhotoFrame {
        if let c = photo.contentBox {
            var f = frame(Framing.cropped(photo, to: c), box: box, open: open)
            f.crop = photo.content
            return f
        }
        let W: Double = box.width, H: Double = box.height
        let w: Double = photo.width > 0 ? photo.width : 1600
        let h: Double = photo.height > 0 ? photo.height : 1067
        let room: PadRect = open ?? PadRect(x: 0, y: 0, width: W, height: H)
        let r = photo.region
        let rw: Double = max(0.01, r.x1 - r.x0) * w
        let rh: Double = max(0.01, r.y1 - r.y0) * h
        let sCover: Double = max(W / w, H / h)
        let sContain: Double = min(W / w, H / h)
        // The region, with a little room around it, in the open part of the box.
        let sRoom: Double = min(room.width * 0.92 / rw, room.height * 0.92 / rh)
        var s: Double = max(sContain, min(sRoom, sCover * 0.8))
        var fills = false
        if photo.whole {
            s = sContain
        } else if photo.fill {
            s = sCover
            fills = true
        } else if let z = coverScale(r, w: w, h: h, box: box, room: room, from: sCover, to: min(sRoom, sCover * maxZoom)) {
            // Covering the box, zoomed in no more than it takes to bring the region into the open part.
            s = z
            fills = true
        }
        let dw: Double = w * s, dh: Double = h * s
        // The region's middle at the open part's middle, as near as the photo's edges allow.
        let wantX: Double = room.midX - (r.x0 + r.x1) / 2 * dw
        let wantY: Double = room.midY - (r.y0 + r.y1) / 2 * dh
        let x: Double = place(wantX, size: dw, box: W)
        let y: Double = place(wantY, size: dh, box: H)
        return PhotoFrame(scale: s, x: x, y: y, width: dw, height: dh, fillsScreen: fills, isScene: photo.kind == .scene,
                          driftXMin: 0, driftXMax: 0, driftYMin: 0, driftYMax: 0, storyY: y, whole: photo.whole)
    }

    /// Covering the box, a photo may be zoomed in this far past the size that just covers it, to bring its
    /// region into the open part (left of the deck).
    static let maxZoom: Double = 1.6

    /// The least scale from `from` to `to` at which the photo covers the box with its region inside `room`.
    static func coverScale(_ r: (x0: Double, y0: Double, x1: Double, y1: Double), w: Double, h: Double, box: ScreenSize,
                           room: PadRect, from: Double, to: Double) -> Double? {
        guard to >= from else { return nil }
        let steps = 40
        for i in 0...steps {
            let s: Double = from + (to - from) * Double(i) / Double(steps)
            let dw: Double = w * s, dh: Double = h * s
            let xOK: Bool = max(box.width - dw, room.x - r.x0 * dw) <= min(0, room.maxX - r.x1 * dw) + 0.5
            let yOK: Bool = max(box.height - dh, room.y - r.y0 * dh) <= min(0, room.maxY - r.y1 * dh) + 0.5
            if xOK && yOK { return s }
        }
        return nil
    }

    /// An edge for a photo `size` long in a box `box` long: as wanted, but covering the box if the photo is
    /// bigger than it, and inside it if smaller.
    static func place(_ want: Double, size: Double, box: Double) -> Double {
        if size >= box { return min(0, max(box - size, want)) }
        return min(box - size, max(0, want))
    }
}
