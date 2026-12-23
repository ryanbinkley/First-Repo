import Foundation

/// A photo's framing set by hand: by a tester reframing the photo in a feedback note (the owner, Dec. 6, 2026:
/// "It would be easier for me to just reframe the photo in the feedback tab vs. describe what I'd like to
/// see"), by the owner for the art bank, and later by an editor as a story is published.
///
/// Two things, as on the art bank's framing page: how far the photo is zoomed, as a share of the size that just
/// covers the screen, and which point of the photo sits in the middle of the open space. On the edition that's
/// the window above the card; in a story, at the photo's break, it's the space between the top of the screen
/// and the caption, which is lower, so the same point moves down there (the owner: "The subject should stay
/// more or less in the middle of the open space"). One framing serves every screen size.
///
/// Each one is also a lesson for the automatic framing: the app's own framing is recorded beside it, so the
/// rules can be compared with what people chose and improved.
public struct HandFraming: Codable, Hashable, Sendable {
    /// Times the size that just covers the screen: 1 fills it, less shows more of the photo.
    public var zoom: Double
    /// The point of the photo (0–1 across, 0–1 down) in the middle of the open space.
    public var focusX: Double
    public var focusY: Double
    /// Put past the screen's edges by hand (feedback #138): the photo stays where it was put, as long as some of
    /// it is on the screen. Otherwise (and in framings from before, or from the art bank) it stops at the
    /// screen's edges, covering the screen if it's longer than it, as it always did.
    public var free: Bool?
    /// Set in a story on the iPad: its point goes in the middle of the open space wherever that is, above the story
    /// card as the story opens (`PadLayout.opening`) or in the photo's break. Framings from before there were two
    /// (feedback #166) don't have it, and stay where they were put, measured from the break's window.
    public var follows: Bool?

    public init(zoom: Double, focusX: Double, focusY: Double, free: Bool? = nil, follows: Bool? = nil) {
        self.zoom = zoom
        self.focusX = focusX
        self.focusY = focusY
        self.free = free
        self.follows = follows
    }

    /// The most a photo can be zoomed in by hand.
    public static let most: Double = 4
    /// The least: this share of the size that shows the whole photo in the open space (the owner, Dec. 17,
    /// 2026: "it wont always let me zoom all the way out and move them around. It's constrained by the screen
    /// dimensions"). Before, it was the whole photo on the screen, partly under the card or the caption.
    public static let leastOfWhole: Double = 0.5
    /// A photo moved by hand can go past the screen's edges, until only this share of it is left on the screen
    /// (of the screen, if the photo is longer than it) (feedback #138). Before, it stopped at the edges.
    public static let leastShown: Double = 0.25

    /// As a feedback note says it.
    public var line: String {
        "zoom \(Int((zoom * 100).rounded()))% of the size that fills the screen; the point x "
            + String(format: "%.2f", focusX) + ", y " + String(format: "%.2f", focusY)
            + " of the photo in the middle of the open space" + (free == true ? ", past the screen's edges" : "")
    }
}

extension Framing {
    /// The middle of the open space: the window above the card on the edition; between the top of the screen
    /// and the caption in a story, at the photo's break.
    public static func openMiddle(_ screen: ScreenSize, inStory: Bool) -> Double {
        let open = openSpace(screen, inStory: inStory)
        return (open.top + open.bottom) / 2
    }

    /// The open space, top to bottom: the window above the card on the edition; between the top of the screen
    /// and the caption in a story, at the photo's break.
    static func openSpace(_ screen: ScreenSize, inStory: Bool) -> (top: Double, bottom: Double) {
        if inStory { return storyOpening(screen) }
        let e = FrameLayout.edition(screen)
        return (e.windowTop, e.cardTop - 14)
    }

    /// Where a photo set by hand can go along one side of the screen, `length` long: anywhere on the screen if
    /// it's shorter than the screen that way, covering it if longer (the owner, Dec. 17, 2026: "Need to be
    /// able to move the zoomed out photo anywhere"); `free`, past the screen's edges too, as long as
    /// `HandFraming.leastShown` of it stays on the screen (feedback #138). And wherever the layout let it go
    /// before, too.
    static func handRange(_ length: Double, screen: Double, free: Bool = false,
                          also: (lo: Double, hi: Double)? = nil) -> (lo: Double, hi: Double) {
        var lo: Double = min(0, screen - length), hi: Double = max(0, screen - length)
        if free {
            let keep: Double = HandFraming.leastShown * max(0, min(length, screen))
            lo = min(lo, keep - length)
            hi = max(hi, screen - keep)
        }
        guard let also else { return (lo, hi) }
        return (min(lo, also.lo), max(hi, also.hi))
    }

    /// The photo's size as framed: the picture inside plain bars, if its file has them.
    static func drawnSize(_ photo: Photo) -> (w: Double, h: Double) {
        let w: Double = photo.width > 0 ? photo.width : 1600, h: Double = photo.height > 0 ? photo.height : 1067
        guard let c = photo.contentBox else { return (w, h) }
        return (w * (c.x1 - c.x0), h * (c.y1 - c.y0))
    }

    /// The photo framed by `hand`: at its zoom, its point in the middle of the edition's window and, at the
    /// photo's break in a story, in the middle of the open space there, as near as the photo's edges allow. A
    /// photo longer than the screen, across or down, covers it that way; a shorter one can go anywhere on it. Put
    /// past the screen's edges by hand (`HandFraming.free`), it stays there, as long as some of it is on the
    /// screen (`handRange`). Where it doesn't cover the screen, the blurred copy fills the rest.
    static func handFrame(_ photo: Photo, _ hand: HandFraming, on screen: ScreenSize) -> PhotoFrame {
        if let c = photo.contentBox {
            var f = handFrame(cropped(photo, to: c), hand, on: screen)
            f.crop = photo.content
            return f
        }
        let W = screen.width, H = screen.height
        let (w, h) = drawnSize(photo)
        let s: Double = max(W / w, H / h) * hand.zoom
        let dw = w * s, dh = h * s
        let free: Bool = hand.free == true
        let large: Bool = dh >= H - 0.5 && dw >= W - 0.5
        let across = handRange(dw, screen: W, free: free)
        let x: Double = clamp(W / 2 - hand.focusX * dw, across.lo, across.hi)
        let y: Double = handY(hand.focusY, dh, large: large, free: free, on: screen, inStory: false)
        let storyY: Double = handY(hand.focusY, dh, large: large, free: free, on: screen, inStory: true)
        // Covering the screen where it was put: across, and down on the edition and in the story.
        let coversX: Bool = x <= 0.5 && x + dw >= W - 0.5
        let full: Bool = coversX && y <= 0.5 && y + dh >= H - 0.5 && storyY <= 0.5 && storyY + dh >= H - 0.5
        let slackX: Double = coversX ? 22 : 0
        let slackY: Double = full ? 16 : 8
        return PhotoFrame(
            scale: s, x: x, y: y, width: dw, height: dh, fillsScreen: full, isScene: photo.kind == .scene,
            driftXMin: coversX ? max(W - dw - x, -slackX) : 0, driftXMax: coversX ? min(-x, slackX) : 0,
            driftYMin: full ? max(H - dh - y, -slackY) : -slackY, driftYMax: full ? min(-y, slackY) : slackY,
            storyY: storyY, whole: photo.whole && dw <= W + 0.5 && dh <= H + 0.5)
    }

    /// The photo's top, set by hand: anywhere on the screen, or covering it if it covers the screen both ways
    /// (`large`), or past its edges if put there (`free`, `handRange`); and, as before, a photo tall enough may
    /// reach from above the window to below the card on the edition, or cover the open space in a story.
    static func handY(_ focusY: Double, _ dh: Double, large: Bool, free: Bool, on screen: ScreenSize,
                      inStory: Bool) -> Double {
        let H = screen.height
        let want: Double = openMiddle(screen, inStory: inStory) - focusY * dh
        if large && !free { return clamp(want, H - dh, 0) }
        let before: (lo: Double, hi: Double)
        if inStory {
            let open = storyOpening(screen)
            before = dh >= open.bottom - open.top ? (open.bottom - dh, open.top) : (open.top, open.bottom - dh)
        } else {
            let e = FrameLayout.edition(screen)
            let topReq: Double = e.windowTop - 20, botReq: Double = e.cardTop + 45
            before = dh >= botReq - topReq ? (botReq - dh, topReq) : (0, max(0, e.cardTop - dh))
        }
        let down = handRange(dh, screen: H, free: free, also: before)
        return clamp(want, down.lo, down.hi)
    }

    /// The framing a frame shows, as placed on the edition or, `inStory`, at the photo's break in a story: where
    /// reframing by hand starts.
    public static func handFraming(of f: PhotoFrame, on screen: ScreenSize, inStory: Bool) -> HandFraming {
        let s: Double = max(1e-9, f.scale)
        let w: Double = f.width / s, h: Double = f.height / s
        let cover: Double = max(screen.width / w, screen.height / h)
        let y: Double = inStory ? f.storyY : f.y
        return HandFraming(zoom: f.scale / cover,
                           focusX: (screen.width / 2 - f.x) / max(1, f.width),
                           focusY: (openMiddle(screen, inStory: inStory) - y) / max(1, f.height))
    }

    /// A hand framing moved by a finger's drag of `dx`, `dy` points: the photo follows the finger.
    public static func moved(_ hand: HandFraming, dx: Double, dy: Double, _ photo: Photo,
                             on screen: ScreenSize) -> HandFraming {
        let (w, h) = drawnSize(photo)
        let s: Double = max(screen.width / w, screen.height / h) * hand.zoom
        var out = hand
        out.focusX = hand.focusX - dx / (w * s)
        out.focusY = hand.focusY - dy / (h * s)
        out.free = true
        return out
    }

    /// A hand framing zoomed by a pinch (`factor` > 1 zooms in) about the middle of the open space: the point
    /// there stays. From `HandFraming.leastOfWhole` of the size that shows the whole photo in the open space
    /// (the smaller of the edition's and the story's) to `HandFraming.most` times the size that fills the screen.
    public static func zoomed(_ hand: HandFraming, by factor: Double, _ photo: Photo,
                              on screen: ScreenSize) -> HandFraming {
        let (w, h) = drawnSize(photo)
        let cover: Double = max(screen.width / w, screen.height / h)
        let whole: Double = [false, true].map { inStory -> Double in
            let open = openSpace(screen, inStory: inStory)
            return min(screen.width / w, max(1, open.bottom - open.top) / h)
        }.min() ?? cover
        let least: Double = HandFraming.leastOfWhole * whole / cover
        var out = hand
        out.zoom = min(HandFraming.most, max(least, hand.zoom * factor))
        return out
    }

    /// The hand framing as it shows, once the photo has stopped where it can go (`handRange`): a drag past
    /// that leaves nothing to undo.
    public static func settled(_ hand: HandFraming, _ photo: Photo, on screen: ScreenSize,
                               inStory: Bool) -> HandFraming {
        let shown: PhotoFrame = handFrame(photo, hand, on: screen)
        var out: HandFraming = handFraming(of: shown, on: screen, inStory: inStory)
        // Past the screen's edges only if it's there: a photo moved and left inside them frames as any other.
        if hand.free == true {
            var bound = hand
            bound.free = nil
            out.free = moves(shown, from: handFrame(photo, bound, on: screen)) ? true : nil
        }
        return out
    }

    /// Two frames of the same photo in different places.
    static func moves(_ a: PhotoFrame, from b: PhotoFrame) -> Bool {
        abs(a.x - b.x) > 0.5 || abs(a.y - b.y) > 0.5 || abs(a.storyY - b.storyY) > 0.5
    }
}
