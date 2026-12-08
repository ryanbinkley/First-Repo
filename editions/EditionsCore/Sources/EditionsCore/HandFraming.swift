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

    public init(zoom: Double, focusX: Double, focusY: Double) {
        self.zoom = zoom
        self.focusX = focusX
        self.focusY = focusY
    }

    /// The most a photo can be zoomed in by hand.
    public static let most: Double = 4

    /// As a feedback note says it.
    public var line: String {
        "zoom \(Int((zoom * 100).rounded()))% of the size that fills the screen; the point x "
            + String(format: "%.2f", focusX) + ", y " + String(format: "%.2f", focusY)
            + " of the photo in the middle of the open space"
    }
}

extension Framing {
    /// The middle of the open space: the window above the card on the edition; between the top of the screen
    /// and the caption in a story, at the photo's break.
    public static func openMiddle(_ screen: ScreenSize, inStory: Bool) -> Double {
        if inStory {
            let open = storyOpening(screen)
            return (open.top + open.bottom) / 2
        }
        let e = FrameLayout.edition(screen)
        return (e.windowTop + e.cardTop - 14) / 2
    }

    /// The photo's size as framed: the picture inside plain bars, if its file has them.
    static func drawnSize(_ photo: Photo) -> (w: Double, h: Double) {
        let w: Double = photo.width > 0 ? photo.width : 1600, h: Double = photo.height > 0 ? photo.height : 1067
        guard let c = photo.contentBox else { return (w, h) }
        return (w * (c.x1 - c.x0), h * (c.y1 - c.y0))
    }

    /// The photo framed by `hand`: at its zoom, its point in the middle of the edition's window and, at the
    /// photo's break in a story, in the middle of the open space there. A photo that doesn't fill the screen
    /// still reaches from above the window to below the card on the edition and covers the open space in a
    /// story; one too short for that stays wholly on the screen above the card, or in the open space.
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
        let full = dh >= H - 0.5 && dw >= W - 0.5
        let x: Double = dw >= W ? clamp(W / 2 - hand.focusX * dw, W - dw, 0) : (W - dw) / 2
        let y: Double = handY(hand.focusY, dh, full, on: screen, inStory: false)
        let storyY: Double = handY(hand.focusY, dh, full, on: screen, inStory: true)
        let slackX: Double = dw <= W ? 0 : 22
        let slackY: Double = full ? 16 : 8
        return PhotoFrame(
            scale: s, x: x, y: y, width: dw, height: dh, fillsScreen: full, isScene: photo.kind == .scene,
            driftXMin: dw <= W ? 0 : max(W - dw - x, -slackX), driftXMax: dw <= W ? 0 : min(-x, slackX),
            driftYMin: full ? max(H - dh - y, -slackY) : -slackY, driftYMax: full ? min(-y, slackY) : slackY,
            storyY: storyY, whole: photo.whole && dw <= W + 0.5 && dh <= H + 0.5)
    }

    static func handY(_ focusY: Double, _ dh: Double, _ full: Bool, on screen: ScreenSize, inStory: Bool) -> Double {
        let H = screen.height
        let want: Double = openMiddle(screen, inStory: inStory) - focusY * dh
        if full { return clamp(want, H - dh, 0) }
        if inStory {
            let open = storyOpening(screen)
            return dh >= open.bottom - open.top ? clamp(want, open.bottom - dh, open.top)
                                                : clamp(want, open.top, open.bottom - dh)
        }
        let e = FrameLayout.edition(screen)
        let topReq: Double = e.windowTop - 20, botReq: Double = e.cardTop + 45
        if dh >= botReq - topReq { return clamp(want, botReq - dh, topReq) }
        return clamp(want, 0, max(0, e.cardTop - dh))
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
        return out
    }

    /// A hand framing zoomed by a pinch (`factor` > 1 zooms in) about the middle of the open space: the point
    /// there stays. From the whole photo on the screen to `HandFraming.most` times the size that fills it.
    public static func zoomed(_ hand: HandFraming, by factor: Double, _ photo: Photo,
                              on screen: ScreenSize) -> HandFraming {
        let (w, h) = drawnSize(photo)
        let least: Double = min(screen.width / w, screen.height / h) / max(screen.width / w, screen.height / h)
        var out = hand
        out.zoom = min(HandFraming.most, max(least, hand.zoom * factor))
        return out
    }

    /// The hand framing as it shows, once the photo has stopped at the screen's edges: a drag past an edge
    /// leaves nothing to undo.
    public static func settled(_ hand: HandFraming, _ photo: Photo, on screen: ScreenSize,
                               inStory: Bool) -> HandFraming {
        handFraming(of: handFrame(photo, hand, on: screen), on: screen, inStory: inStory)
    }
}
