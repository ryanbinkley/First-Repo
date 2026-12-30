import Foundation

/// A screen size in points.
public struct ScreenSize: Hashable, Sendable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    /// The mockup's screen (an iPhone 15 / 16).
    public static let mockup = ScreenSize(width: 390, height: 844)
}

/// Where a layout leaves the photo room: the window between the masthead and the card.
public struct FrameLayout: Hashable, Sendable {
    public var cardTop: Double
    public var cardHeight: Double
    /// Where the sharp photo gives way to its blurred fill: halfway down the card, or at its top.
    public var blurAtMiddle: Bool
    public var windowTop: Double

    public init(cardTop: Double, cardHeight: Double, blurAtMiddle: Bool, windowTop: Double = 84) {
        self.cardTop = cardTop
        self.cardHeight = cardHeight
        self.blurAtMiddle = blurAtMiddle
        self.windowTop = windowTop
    }

    /// The edition: its card 40 above the bottom of the screen; the blur starts at the card's top. The final
    /// design (round 26), with the app's bigger card (Dec. 5, 2026).
    public static func edition(_ screen: ScreenSize) -> FrameLayout {
        FrameLayout(cardTop: Motion.cardTop(screen), cardHeight: Motion.cardHeight, blurAtMiddle: false)
    }

    /// A story: the window above its lower third (the card's top at 548 of 844 in the mockup).
    public static func story(_ screen: ScreenSize) -> FrameLayout {
        FrameLayout(cardTop: screen.height - 296, cardHeight: 100, blurAtMiddle: true, windowTop: 44)
    }
}

/// Where a photo is drawn: its size and top-left corner on screen, and how far it may drift.
public struct PhotoFrame: Hashable, Sendable {
    public var scale: Double
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    /// The photo covers the whole screen (otherwise a blurred copy fills around it).
    public var fillsScreen: Bool
    public var isScene: Bool
    /// The slack for the slow drift, in points from the frame's position.
    public var driftXMin: Double
    public var driftXMax: Double
    public var driftYMin: Double
    public var driftYMax: Double
    /// Where its top is in a story, at the photo's own break: lower than on the edition, so what it's about is
    /// in the middle of the open space there, between the top of the screen and the caption (the owner, Dec. 6,
    /// 2026). A map or chart shown whole that's too small to reach from above the window to below the card is
    /// centered on the screen (feedback #14 and #18); a photo that fills the screen stays where it is.
    public var storyY: Double
    /// The part of the photo drawn, when it isn't all of it ([left, top, right, bottom] fractions of the whole
    /// photo; empty for all of it): the picture inside plain bars (feedback #11), or one portrait of a grid on
    /// the edition (feedback #9). The frame's size and position are that part's.
    public var crop: [Double] = []
    /// Shown whole, a map, chart, diagram or grid: on black, with no blurred copy around it and its edges as
    /// they are, not faded (the owner, Dec. 6, 2026, feedback #24).
    public var whole: Bool = false

    /// The frame `share` of the way from where it is on the edition (0) to where it is in a story (1).
    public func placed(storyShare share: Double) -> PhotoFrame {
        var f = self
        f.y = y + (storyY - y) * share
        return f
    }
}

/// Automatic framing (rounds 6–10 and 28). Each photo carries a region of interest found by the analysis
/// step. The photo is scaled and placed so that region sits in the open window between the masthead and
/// the card. If filling the whole screen would crop the region, the photo is shown larger than the window
/// but not full-screen, over a blurred, darkened copy of itself. A port of the mockup's `frameFor`.
public enum Framing {
    /// The least room above the main person's head: its top this share of the screen's height down from the
    /// top (119 points on a 912-point screen; feedback #43 and #44).
    public static let headroom: Double = 0.13
    /// On the edition, the room above one person's head puts the middle of their face no lower than this share of
    /// the way down the space above the card: a close-up has its face in the middle, with less room above
    /// (feedback #69, #80 and #177: the owner put three close-ups' faces 52%, 58% and 56% of the way down, with
    /// the top of the head 39 to 64 points from the top of the screen; the room had put them low, by the card).
    public static let faceLowest: Double = 0.55
    /// However large the face, centering it leaves the top of the head at least this share of the screen's height
    /// down (36 points on a 912-point screen): a head is never cut for it (feedback #80).
    public static let headLeast: Double = 0.04

    /// The region of interest takes at most this share of the window, so there's some setting around it (the
    /// owner's own framings of the art bank, Dec. 6, 2026: the subject took 55–75% of the window's width; it was
    /// 94%).
    public static let fit: Double = 0.8
    /// A photo that doesn't fill the screen is shown at no more than this share of the size that would (the
    /// owner zoomed out from full screen on 40 of their 47 framings; 0.85 is the middle of their zooms).
    public static let band: Double = 0.85
    /// A texture (detail spread evenly, no one to frame on) is shown at this share of the size that fills the
    /// screen, and no narrower than the screen, with where the eye goes in the middle of the window and, in a
    /// story, of the open space there, over a blurred copy (feedback #125 and #148: the owner zoomed two textures
    /// in stories out from filling the screen to 84% and 93%, and moved where the eye goes into the middle of the
    /// open space; a texture filling the screen can't move, and the second's subject sat high on the screen).
    public static let textureZoom: Double = 0.88
    /// A group a little too wide for the screen (`groupWide` of its width) is shown smaller, so it takes no more
    /// than `groupRoom` of the width, centered on it, down to `groupLeast` of the size it would have; one wider
    /// than that is centered on its main person (feedback #140: the owner zoomed a row of three people out from
    /// 75% to 52% and centered them, the third no longer off the screen).
    public static let groupWide: Double = 0.86
    public static let groupRoom: Double = 0.7
    public static let groupLeast: Double = 2.0 / 3.0
    /// On the edition, a main object at least this tall (a share of the photo's height), with no one in the photo,
    /// is centered in the window itself, not with the scene around it, and the photo may end this far below the
    /// card's top for it (feedback #171: the owner moved a truck, 42% of the photo's height, up into the middle of
    /// the space above the card. Three smaller objects, about a fifth of it, they left lower, with their setting).
    public static let objectTall: Double = 0.4
    public static let objectBelow: Double = 20
    /// A caption's height for the open space in a story, about three lines (the caption is measured only when
    /// it's drawn).
    public static let storyCaption: Double = 90
    /// One person found only roughly may be this many times as wide as the screen has room for before the photo is made
    /// smaller for them.
    public static let roughOver: Double = 1.2
    /// In a story, a photo smaller than the open space is centered there, leaning this share of the way toward
    /// having what it's about in the middle (the owner, feedback #87; of their framings in stories from build 166
    /// to 199, the eight of photos smaller than the open space fit a quarter best).
    public static let storyLean: Double = 0.25
    /// In a story, one person who fits in the open space with room above their head is centered in it, all of them
    /// the photo shows, and the photo may end this far above the caption for it, over its blurred copy (feedback
    /// #179: the owner moved a man in a chair up until the middle of him, not of his head and shoulders, was in the
    /// middle of the space).
    public static let storyAbove: Double = 110
    /// A close-up with all of the head in the photo, at least this much of the open space's height: the whole of it, from the
    /// hair to the chin, goes in the middle of it (feedback #178). The face finder's box ends above the chin: the
    /// chin is this much of the box's height lower.
    public static let closeHead: Double = 0.5
    public static let chinBelow: Double = 0.25
    /// ...with the photo's top edge no lower than this share of the screen's height (the owner's was at 0.16).
    public static let closeDrop: Double = 0.165

    /// The open space in a story at a photo's break: from where the cards start at the top of the screen down to
    /// the photo's caption, which stops `Motion.captionStopAbove` over the bottom of the screen.
    public static func storyOpening(_ screen: ScreenSize) -> (top: Double, bottom: Double) {
        (StoryGeometry.top, screen.height - Motion.captionStopAbove - storyCaption)
    }

    /// One framing per photo, on the edition and in the story: the more zoomed in of the two (round 28),
    /// so opening a story never zooms the photo.
    /// A framing set by hand (`Photo.hand`) is used as it is.
    public static func frame(_ photo: Photo, on screen: ScreenSize) -> PhotoFrame {
        if let h = photo.hand { return handFrame(photo, h, on: screen) }
        var none: [String]? = nil
        let a = frame(photo, on: screen, layout: .edition(screen))
        let b = storyFrame(photo, on: screen, edition: a, explaining: &none)
        return b.scale > a.scale ? onEdition(b, photo, on: screen) : a
    }

    /// The story's own framing. The story has more room above its card than the edition, so a photo can fill
    /// the screen there with what it's about under the edition's card. Then it's zoomed out in the story too.
    static func storyFrame(_ photo: Photo, on screen: ScreenSize, edition: PhotoFrame,
                           explaining why: inout [String]?) -> PhotoFrame {
        let b = frame(photo, on: screen, layout: .story(screen), explaining: &why)
        guard b.fillsScreen, !edition.fillsScreen else { return b }
        var lines: [String]? = why == nil ? nil : []
        let z = frame(photo, on: screen, layout: .story(screen), fillable: false, explaining: &lines)
        if why != nil {
            why = ["it would fill the screen in the story, but on the edition what it's about couldn't be above the card: "
                   + "zoomed out in the story too"] + (lines ?? [])
        }
        return z
    }

    /// The story's framing (it zooms in more) as the edition shows it: placed for the edition's own window, so
    /// what the photo is about is in the space above the edition's card, not under it (the owner, Dec. 6, 2026,
    /// feedback #29). As the story opens it moves to its place there. Only for a photo that doesn't fill the screen: one that fills it is where it is in the
    /// story.
    static func onEdition(_ b: PhotoFrame, _ photo: Photo, on screen: ScreenSize) -> PhotoFrame {
        guard !b.fillsScreen else { return b }
        var none: [String]? = nil
        let e = frame(photo, on: screen, layout: .edition(screen), scale: b.scale, explaining: &none)
        var f = b
        f.y = e.y
        // As the story opens it only moves down.
        f.storyY = max(b.storyY, e.y)
        return f
    }

    /// The edition's own framing, for a grid of portraits: the main person's picture alone, cropped from the
    /// grid and larger (the owner, Dec. 5, 2026, feedback #9). Nil for other photos, which are framed the same
    /// on the edition and in the story. As a story opens, its photo fades from this to the whole grid.
    public static func editionFrame(_ photo: Photo, on screen: ScreenSize) -> PhotoFrame? {
        guard photo.hand == nil, let p = portrait(photo) else { return nil }
        var f = frame(p, on: screen)
        f.crop = photo.cell
        return f
    }

    /// The framing on the edition: `editionFrame` for a grid of portraits, `frame` for the rest.
    public static func shown(_ photo: Photo, on screen: ScreenSize) -> PhotoFrame {
        editionFrame(photo, on: screen) ?? frame(photo, on: screen)
    }

    /// A grid's portrait on its own, as a photo: the main person's picture, framed on their head and shoulders.
    static func portrait(_ photo: Photo) -> Photo? {
        guard let c = photo.cellBox, let r = photo.cellRegionBox else { return nil }
        var p = cropped(photo, to: c)
        let cw: Double = c.x1 - c.x0, ch: Double = c.y1 - c.y0
        let roi: [Double] = [(r.x0 - c.x0) / cw, (r.y0 - c.y0) / ch, (r.x1 - c.x0) / cw, (r.y1 - c.y0) / ch].map { min(1, max(0, $0)) }
        p.roi = Photo.box(roi) != nil ? roi : [0, 0, 1, 1]
        p.kind = .subject
        p.solo = true
        p.fill = false
        p.whole = false
        p.groupWidth = 0
        p.anchorX = (p.roi[0] + p.roi[2]) / 2
        p.anchorY = (p.roi[1] + p.roi[3]) / 2
        p.mainX = p.anchorX
        p.mainY = p.anchorY
        p.keep = []
        p.keepLabel = ""
        p.heads = []
        p.letters = []
        p.figure = []
        p.wholeHead = []
        return p
    }

    /// The photo cut to `c` (fractions of it): its size, and every position the analysis found, are the cut's.
    public static func cropped(_ photo: Photo, to c: (x0: Double, y0: Double, x1: Double, y1: Double)) -> Photo {
        var p = photo
        let cw: Double = max(1e-6, c.x1 - c.x0), ch: Double = max(1e-6, c.y1 - c.y0)
        func x(_ v: Double) -> Double { min(1, max(0, (v - c.x0) / cw)) }
        func y(_ v: Double) -> Double { min(1, max(0, (v - c.y0) / ch)) }
        p.width = (photo.width > 0 ? photo.width : 1600) * cw
        p.height = (photo.height > 0 ? photo.height : 1067) * ch
        let r = photo.region
        let roi: [Double] = [x(r.x0), y(r.y0), x(r.x1), y(r.y1)]
        p.roi = Photo.box(roi) != nil ? roi : [0, 0, 1, 1]
        p.anchorX = photo.anchorX.map(x)
        p.anchorY = photo.anchorY.map(y)
        p.mainX = photo.mainX.map(x)
        p.mainY = photo.mainY.map(y)
        p.headTop = photo.headTop.map(y)
        p.chin = photo.chin.map(y)
        p.figure = photo.figure.map(y)
        p.wholeHead = photo.wholeHead.map(x)
        p.groupWidth = min(1, photo.groupWidth / cw)
        if let k = photo.keepBox {
            let keep: [Double] = [x(k.x0), y(k.y0), x(k.x1), y(k.y1)]
            p.keep = Photo.box(keep) != nil ? keep : []
        }
        var heads: [Double] = []
        for h in photo.headSpans where h.x1 > c.x0 && h.x0 < c.x1 {
            heads += [x(h.x0), x(h.x1)]
        }
        p.heads = heads
        var letters: [Double] = []
        for t in photo.letterSpans where t.x1 > c.x0 && t.x0 < c.x1 {
            letters += [x(t.x0), x(t.x1)]
        }
        p.letters = letters
        var crowd: [Double] = []
        for b in photo.crowdSpans where b.x0 >= c.x0 && b.x1 <= c.x1 {
            crowd += [x(b.x0), x(b.x1)]
        }
        p.crowd = crowd
        p.content = []
        p.cell = []
        p.cellRegion = []
        return p
    }

    /// Why the photo is framed as it is on this screen: which layout's framing is used, whether it fills the
    /// screen, and what it's centered on. With the analysis's reasons (`photo.why`), for feedback notes.
    public static func reasons(_ photo: Photo, on screen: ScreenSize) -> [String] {
        if let h = photo.hand { return ["framed by hand: " + h.line] }
        if let p = portrait(photo) {
            let c = photo.cell.map { String(format: "%.2f", $0) }
            return ["on the edition, the main person's own picture in the grid (x \(c[0])–\(c[2]), y \(c[1])–\(c[3])), "
                    + "framed on its own: " + reasons(p, on: screen).joined(separator: "; ")
                    + "; as a story opens it fades to the whole grid, framed as: "
                    + reasons(withoutCell(photo), on: screen).joined(separator: "; ")]
        }
        var a: [String] = []
        var b: [String]? = []
        let edition = frame(photo, on: screen, layout: .edition(screen), why: &a)
        let story = storyFrame(photo, on: screen, edition: edition, explaining: &b)
        var lines: [String]
        let shown: PhotoFrame
        if story.scale > edition.scale {
            lines = ["the story's framing (it zooms in more than the edition's, so opening the story never zooms)"] + (b ?? [])
            shown = onEdition(story, photo, on: screen)
            if abs(shown.y - story.y) > 0.5 {
                let place: String = objectMiddle(photo) == nil ? "placed so what it's about is above the card"
                    : "the main object, a big one, centered up and down in the space above the card"
                lines.append("on the edition, \(place) (\(Int(shown.y.rounded())) from the top, "
                             + "\(Int(story.y.rounded())) for the story's own window)")
            }
        } else {
            lines = ["the edition's framing (it zooms in at least as much as the story's)"] + a
            shown = edition
        }
        if !shown.fillsScreen, !shown.whole, shown.storyY > shown.y + 0.5 {
            lines.append("in the story, moved down so what it's about is in the middle of the open space above the caption "
                         + "(\(Int(shown.storyY.rounded())) from the top, \(Int(shown.y.rounded())) on the edition); it moves there "
                         + "as the story opens")
        }
        if !shown.fillsScreen, let person = storyPerson(photo, height: shown.height, on: screen) {
            lines.append("in the story, \(person.what) goes in the middle of the open space above the caption")
        }
        return lines
    }

    public static func frame(_ photo: Photo, on screen: ScreenSize, layout: FrameLayout) -> PhotoFrame {
        var none: [String]? = nil
        return frame(photo, on: screen, layout: layout, explaining: &none)
    }

    static func frame(_ photo: Photo, on screen: ScreenSize, layout: FrameLayout, why: inout [String]) -> PhotoFrame {
        var lines: [String]? = []
        let f = frame(photo, on: screen, layout: layout, explaining: &lines)
        why = lines ?? []
        return f
    }

    static func withoutCell(_ photo: Photo) -> Photo {
        var p = photo
        p.cell = []
        p.cellRegion = []
        return p
    }

    /// The framing, and with `why` not nil, the reasons for it. With `forced`, at that scale (the story's,
    /// placed for the edition).
    /// `fillable` false: zoomed out even if it would fill the screen (`storyFrame`).
    static func frame(_ photo: Photo, on screen: ScreenSize, layout: FrameLayout, scale forced: Double? = nil,
                      fillable: Bool = true, explaining why: inout [String]?) -> PhotoFrame {
        // Plain bars that are part of the file are left out: the picture inside them is framed as the photo.
        if let c = photo.contentBox {
            why?.append("the plain bars along its sides are left out; the picture inside them is framed")
            var f = frame(cropped(photo, to: c), on: screen, layout: layout, scale: forced, fillable: fillable,
                          explaining: &why)
            f.crop = photo.content
            return f
        }
        let W = screen.width, H = screen.height
        let w = photo.width > 0 ? photo.width : 1600, h = photo.height > 0 ? photo.height : 1067
        let r = photo.region
        let wy0 = layout.windowTop, wy1 = layout.cardTop - 14, winH = wy1 - wy0
        let edge = layout.blurAtMiddle ? layout.cardTop + layout.cardHeight / 2 : layout.cardTop
        let topReq = wy0 - 20, botReq = edge + 45
        // On the edition, a big main object is what goes in the middle of the window (`objectTall`).
        var middleY: Double = (r.y0 + r.y1) / 2
        var least: Double = botReq
        if layout == .edition(screen), let y = objectMiddle(photo) {
            middleY = y
            least = layout.cardTop + objectBelow
            why?.append("the main object, a big one, centered up and down in the space above the card (y \(String(format: "%.2f", y)))")
        } else if layout == .edition(screen), photo.lying, photo.figure.count == 2 {
            middleY = (photo.figure[0] + photo.figure[1]) / 2
            least = layout.cardTop + objectBelow
            why?.append("all of the person, lying down, centered up and down in the space above the card "
                        + "(y \(String(format: "%.2f", middleY)))")
        }
        let rw = (r.x1 - r.x0) * w, rh = (r.y1 - r.y0) * h
        let sCover = max(W / w, H / h)
        let sFit = min(W * fit / rw, winH * fit / rh)
        let sFloor = max(W / w, (botReq - topReq) / h)
        // Judgement (the owner's own framings of the art bank, Dec. 6, 2026): textures fill the screen; so does a
        // photo whose region, at the size that fills the screen, fits in the window with room around it and can
        // sit wholly in the window, above the card. Everything else is zoomed out, to show more of the photo:
        // from above the window to below the card, over a blurred copy, at no more than `band` of the fill size.
        let coverH: Double = h * sCover
        let roomy: Bool = sFit >= sCover
        let above: Bool = max(H - coverH, wy0 - r.y0 * coverH) <= min(0, wy1 - r.y1 * coverH) + 0.5
        // A texture with no one in it to keep whole is shown a little smaller (`textureZoom`); with people or
        // animals to keep, it fills the screen and is made smaller only as they need (feedback #71: the owner praised two dogs kept whole).
        let texture: Bool = photo.fill && photo.keepBox == nil
        let fills: Bool = (photo.fill && !texture) || (fillable && roomy && above && !texture)
        var s = fills ? sCover : max(sFloor, min(sFit, sCover * band))
        if texture { s = max(sFloor, sCover * textureZoom) }
        if why != nil {
            let share = Int((sFit / sCover * 100).rounded())
            let zoom = Int((s / sCover * 100).rounded())
            if photo.whole {
            } else if photo.fill {
                why?.append(s < sCover - 1e-9
                            ? "a texture: shown at \(zoom)% of the fill zoom, where the eye goes in the middle of the open space, over a blurred copy"
                            : "a texture: fills the screen")
            } else if fills {
                why?.append("at the size that fills the screen, the region fits in the window with room around it (it fits at \(share)% of the fill zoom) and sits above the card: fills the screen")
            } else if !fillable {
                why?.append("zoomed out to \(zoom)% of the fill zoom, shown from above the window to below the card, over a blurred copy")
            } else if roomy {
                why?.append("at the size that fills the screen, the region couldn't sit wholly above the card: zoomed out to \(zoom)% of the fill zoom, shown from above the window to below the card, over a blurred copy")
            } else {
                why?.append("filling the screen would leave no room around the region (it fits only at \(share)% of the fill zoom): zoomed out to \(zoom)%, shown from above the window to below the card, over a blurred copy")
            }
        }
        // The whole photo on the screen, however small: maps, charts and diagrams (the owner, Dec. 5, 2026).
        let sWhole = min(W / w, H / h)
        if photo.whole {
            s = sWhole
            why?.append("a map, chart or diagram: the whole of it is shown")
        }
        // No one's face cut off by the card (the owner, Dec. 7, 2026, feedback #69: "Remember no cutting people's
        // faces off"): from the top of the highest head to the lowest chin fits between the room above their
        // heads and the bottom of the edition's window, the smaller of the two windows (one framing serves the
        // edition and the story). If it doesn't, the photo is shown smaller, down to its whole width.
        if !photo.whole, !fills, photo.kind == .subject, let top = photo.headTop, let chin = photo.chin, chin > top {
            let room: Double = FrameLayout.edition(screen).cardTop - 14 - headroom * H
            let most: Double = max(sWhole, room / ((chin - top) * h))
            if most < s {
                why?.append("smaller, so the whole of their faces fits above the card with room above their heads "
                            + "(\(Int((most / s * 100).rounded()))% of the size)")
                s = most
            }
        }
        // People and animals are never cut in two by the screen's sides (the owner, Dec. 5, 2026): if they
        // don't fit side by side, the photo is shown smaller, down to its whole width.
        var keep = photo.keepBox
        var keepWhat: String = photo.keepWhat
        let margin: Double = 8
        if let k = keep, !photo.whole, photo.keepLabel == Photo.personFound, let mx = photo.mainX {
            // Found roughly, and only a little too wide: a little of the side away from their face goes off the screen,
            // rather than the photo made smaller (feedback #182).
            let room: Double = (W - 2 * margin) / (w * s), over: Double = (k.x1 - k.x0) / room
            if over > 1, over <= roughOver {
                let left: Bool = mx <= (k.x0 + k.x1) / 2
                keep = left ? (k.x0, k.y0, k.x0 + room, k.y1) : (k.x1 - room, k.y0, k.x1, k.y1)
                why?.append("a little too wide for the screen: the side away from their face goes off it, not smaller")
            }
        }
        if let k = keep, !photo.whole {
            let need = (k.x1 - k.x0) * w
            if need * s > W - 2 * margin {
                let fit = max(sWhole, (W - 2 * margin) / need)
                if fit < s {
                    why?.append("smaller, so the screen's sides don't cut \(photo.keepWhat) (\(Int((fit / s * 100).rounded()))% of the size)")
                    s = fit
                }
            }
        }
        // Big lettering isn't cut in the middle of a word by the screen's sides (the owner, Dec. 6, 2026,
        // feedback #28): each line is on the screen or off it. If no place does that at this size, the photo is
        // shown smaller, down to its whole width, so all of the lettering can be read.
        let letters: [(x0: Double, x1: Double)] = photo.whole || keep != nil ? [] : photo.letterSpans
        if !letters.isEmpty, w * s > W + 0.5, !uncut(letters, w * s, W) {
            let x0: Double = letters.map { $0.x0 }.min() ?? 0, x1: Double = letters.map { $0.x1 }.max() ?? 1
            let fit = max(sWhole, (W - 2 * margin) / max(1, (x1 - x0) * w))
            if fit < s {
                why?.append("smaller, so the screen's sides don't cut the lettering (\(Int((fit / s * 100).rounded()))% of the size)")
                s = fit
            }
            keep = (x0: x0, y0: 0, x1: x1, y1: 1)
            keepWhat = "the lettering"
        }
        if !photo.whole, !fills, photo.kind == .subject, !photo.solo, photo.groupWidth > 0,
           photo.groupWidth * w * s > W * groupWide {
            let fit: Double = W * groupRoom / (photo.groupWidth * w)
            if fit >= s * groupLeast {
                why?.append("smaller, so the group fits on the screen with room at its sides "
                            + "(\(Int((fit / s * 100).rounded()))% of the size)")
                s = fit
            }
        }
        if let forced { s = forced }
        let dw = w * s, dh = h * s
        let full = dh >= H - 0.5 && dw >= W - 0.5
        let people = photo.headSpans
        // Heads and lines of lettering: on the screen or off it, never cut by its sides.
        let heads: [(x0: Double, x1: Double)] = people + letters
        // Center the subject, not the box around it: one person's face goes in the middle; a group's middle
        // if the group fits on the screen, else its main person. Scenes center where the eye goes.
        var cx = (r.x0 + r.x1) / 2
        if photo.whole {
            cx = 0.5
        } else if photo.kind == .subject, let ax = photo.anchorX {
            cx = (photo.solo || photo.groupWidth * dw > W * groupWide + 0.5) ? (photo.mainX ?? ax) : ax
            if why != nil {
                if photo.solo, headCut(photo, dw, W, at: cx, margin: margin) != nil {
                    why?.append("centered on the whole of the person's head: centered on their face, it would be cut by the "
                                + "side of the screen")
                } else if photo.solo {
                    why?.append("centered on the person's face")
                } else if photo.groupWidth * dw > W * groupWide + 0.5 {
                    why?.append("the group is too wide for the screen (\(Int(photo.groupWidth * dw)) of \(Int(W)) points): centered on the main person")
                } else {
                    why?.append("the group fits on the screen: centered on the group")
                }
            }
            if let middle = headCut(photo, dw, W, at: cx, margin: margin) { cx = middle }
        } else if photo.kind == .scene, let ax = photo.anchorX {
            cx = ax
            why?.append("a scene: centered where the eye goes (x \(String(format: "%.2f", ax)))")
        } else if why != nil {
            why?.append(photo.kind == .subject ? "centered on the region" : "a scene: centered on its region")
        }
        // A crowd, too many to keep whole: centered on the most of them that fit whole on the screen, and those
        // are kept whole (feedback #170).
        if keep == nil, !photo.whole, dw > W + 0.5,
           let c = crowdBox(photo.crowdSpans, room: (W - 2 * margin) / dw, eye: cx, reach: W / 2 / dw) {
            cx = (c.x0 + c.x1) / 2
            keep = (x0: c.x0, y0: 0, x1: c.x1, y1: 1)
            keepWhat = "the people in front"
            why?.append("a crowd: centered instead on the \(c.count) people who fit whole on the screen "
                        + "(x \(String(format: "%.2f", c.x0))–\(String(format: "%.2f", c.x1)))")
        }
        var ox = dw <= W ? (W - dw) / 2 : clamp(W / 2 - cx * dw, W - dw, 0)
        // ...but moved, if need be, so the people and animals are on the screen.
        // The photo's left edge may go from keepLo (what's kept starts a margin in from the screen's left) to
        // keepHi (it ends a margin in from the screen's right).
        var keepLo = -Double.infinity, keepHi = Double.infinity
        if let k = keep, dw > W {
            keepLo = margin - k.x0 * dw
            keepHi = W - margin - k.x1 * dw
            if keepLo > keepHi {
                // Just too wide (or wider than the screen at the whole photo's width): centered.
                let middle = (keepLo + keepHi) / 2
                keepLo = middle
                keepHi = middle
            }
            let moved = clamp(clamp(ox, keepLo, keepHi), W - dw, 0)
            if abs(moved - ox) > 0.5 { why?.append("moved to keep \(keepWhat) on the screen") }
            ox = moved
        }
        // No one's head cut in half by the screen's sides (the owner, Dec. 5, 2026, feedback #9): each head is
        // on the screen or off it. If one is cut, the nearest place where none is and the head it's centered
        // on is still on the screen; one that shows the cut heads is preferred to one that pushes them off,
        // unless it's half as far again (feedback #20).
        if dw > W, !heads.isEmpty, cutsHead(ox, heads, dw, W) {
            let centered = people.first { $0.x0 <= cx && cx <= $0.x1 }
            let cut: [(x0: Double, x1: Double)] = heads.filter { cutsHead(ox, [$0], dw, W) }
            var best: Double?
            var bestCost: Double = .infinity
            for h in heads {
                for o in [-h.x0 * dw, W - h.x1 * dw, -h.x1 * dw, W - h.x0 * dw] {
                    let inside: Bool = o >= W - dw - 1e-9 && o <= 1e-9 && o >= keepLo - 0.5 && o <= keepHi + 0.5
                    var seen = true
                    if let c = centered {
                        seen = o + c.x0 * dw >= -0.5 && o + c.x1 * dw <= W + 0.5
                    }
                    guard inside, seen, !cutsHead(o, heads, dw, W) else { continue }
                    let shows: Bool = cut.allSatisfy { o + $0.x0 * dw >= -0.5 && o + $0.x1 * dw <= W + 0.5 }
                    let cost: Double = abs(o - ox) * (shows ? 1 : 1.5)
                    if cost < bestCost {
                        best = o
                        bestCost = cost
                    }
                }
            }
            let what: String = cutsHead(ox, people, dw, W) ? "no one's head is" : "the lettering isn't"
            if let b = best {
                why?.append("moved so \(what) cut by the side of the screen")
                ox = b
            } else {
                why?.append(what == "no one's head is" ? "a head is cut by the side of the screen wherever the photo goes"
                            : "the lettering is cut by the side of the screen wherever the photo goes")
            }
        }
        var oy = (wy0 + wy1) / 2 - middleY * dh
        if photo.whole {
            // In the middle of the window if it fits there; otherwise as high as it needs to be to show it all.
            oy = max(0, min((wy0 + wy1) / 2 - dh / 2, H - dh))
        } else if full {
            oy = clamp(oy, H - dh, 0)
        } else if dh < botReq - topReq - 0.5 {
            // Too small to reach from above the window to below the card: in the middle of the window.
            oy = max(0, (wy0 + wy1) / 2 - dh / 2)
        } else {
            oy = clamp(oy, least - dh, topReq)
        }
        // Room above the main person's head (the owner, Dec. 6, 2026, feedback #43 and #44): its top at least
        // `headroom` of the screen's height down. The photo moves down for it, over its blurred copy; one that
        // fills the screen only as far as its own top edge, and none so far that the person's chin goes below the
        // window (feedback #69). A head that reaches the photo's top edge has the edge for its top, so the edge
        // comes down on the screen (feedback #80: it had been left above it, and the head was cut).
        // In a story there's more space, and all of that room: the least its top is down there.
        var storyLeast: Double = oy
        if !photo.whole, photo.kind == .subject, let top = photo.headTop {
            let line: Double = headroom * H
            var moved: Double = line - top * dh
            if full { moved = min(moved, 0) }
            if !full { moved = min(moved, max(oy, H - dh)) }
            if let low = photo.chin ?? photo.mainY ?? photo.anchorY { moved = min(moved, max(oy, wy1 - low * dh)) }
            storyLeast = max(oy, moved)
            // On the edition, only until a close-up's face is in the middle of the window (feedback #177).
            var close = false
            if layout == .edition(screen), photo.solo, let face = photo.mainY {
                let middle: Double = max(oy, wy0 + faceLowest * winH - face * dh, headLeast * H - top * dh)
                close = middle < moved - 0.5
                moved = min(moved, middle)
            }
            if moved > oy + 0.5 {
                let what: String = top < 0.01 ? "the top of the photo, where their head reaches," : "its top"
                let how: String = close
                    ? "\(what) \(Int((moved + top * dh).rounded())) from the top of the screen: a close-up, so no further "
                        + "than puts their face in the middle of the space above the card"
                    : "\(what) at least \(Int(line.rounded())) from the top of the screen"
                why?.append("moved down \(Int((moved - oy).rounded())) for room above the person's head (\(how))")
                oy = moved
            }
        }
        let scene = photo.kind == .scene
        var slackX: Double = scene ? 70 : 22
        let slackY: Double = full ? 16 : 8
        if photo.whole || dw <= W { slackX = 0 }
        var xMin = max(W - dw - ox, -slackX), xMax = min(-ox, slackX)
        if dw <= W { xMin = 0; xMax = 0 }
        // The drift doesn't carry the people and animals off the screen either.
        if keepLo.isFinite {
            xMin = max(xMin, min(0, keepLo - ox))
            xMax = min(xMax, max(0, keepHi - ox))
        }
        // ...nor cut a head: each stays on the screen, or off it, as it is.
        if dw > W {
            for h in heads {
                let a: Double = ox + h.x0 * dw, b: Double = ox + h.x1 * dw
                if a >= -0.5 && b <= W + 0.5 {
                    xMin = max(xMin, min(0, -a))
                    xMax = min(xMax, max(0, W - b))
                } else if b <= 0.5 {
                    xMax = min(xMax, max(0, -b))
                } else if a >= W - 0.5 {
                    xMin = max(xMin, min(0, W - a))
                }
            }
        }
        // In a story, at the photo's break: what it's about in the middle of the open space there, from the top of
        // the screen down to the caption, which is lower than the edition's window (the owner, Dec. 6, 2026: their
        // framings put it in the middle of the space above the edition's card; in the story it moves down with the
        // space). The photo still covers the open space, or, smaller than that, is wholly in it; and it only
        // moves down. A map or chart shown whole that's too small to reach from above the window to below the card
        // is centered on the screen; a photo that fills the screen stays where it is.
        let story = FrameLayout.story(screen)
        let storySpan: Double = (story.cardTop + story.cardHeight / 2 + 45) - (story.windowTop - 20)
        var storyY: Double = storyLeast
        if photo.whole {
            if !full && dh < storySpan - 0.5 { storyY = (H - dh) / 2 }
        } else if !full {
            let open = storyOpening(screen)
            let want: Double = (open.top + open.bottom) / 2 - (r.y0 + r.y1) / 2 * dh
            let centered: Double = (open.top + open.bottom) / 2 - dh / 2
            // A texture may come down from the top of the open space, the blurred copy above it, until its bottom
            // is at the bottom of the screen (feedback #148: the owner moved one down, so what it's about was in
            // the middle of the open space, not high on the screen). So may one with something in focus in it (#184).
            let ceiling: Double = texture || photo.texture ? max(open.top, H - dh) : open.top
            let middle: Double = dh >= open.bottom - open.top ? clamp(want, open.bottom - dh, ceiling)
                : clamp(centered + storyLean * (want - centered), open.top, open.bottom - dh)
            storyY = max(storyLeast, middle)
            if let y = storyPerson(photo, height: dh, on: screen) { storyY = max(storyLeast, y.y) }
        }
        return PhotoFrame(
            scale: s, x: ox, y: oy, width: dw, height: dh, fillsScreen: full, isScene: scene,
            driftXMin: xMin, driftXMax: xMax,
            driftYMin: full ? max(H - dh - oy, -slackY) : (photo.whole ? 0 : -slackY),
            driftYMax: full ? min(-oy, slackY) : (photo.whole ? 0 : slackY),
            storyY: storyY, whole: photo.whole)
    }

    /// Where a photo of one person, shown `dh` points tall, goes in a story, from the top of the screen, and what's in
    /// the middle of the open space there: the whole of a close-up's head (`closeHead`), or all of the person the
    /// photo shows if they fit with room above their head (`storyAbove`). Nil for anything else.
    static func storyPerson(_ photo: Photo, height dh: Double, on screen: ScreenSize) -> (y: Double, what: String)? {
        guard photo.kind == .subject, photo.solo, !photo.whole else { return nil }
        let open = storyOpening(screen)
        let center: Double = (open.top + open.bottom) / 2, space: Double = open.bottom - open.top
        if photo.figure.count == 2, dh >= space,
           (photo.figure[1] - photo.figure[0]) * dh <= open.bottom - headroom * screen.height {
            let y: Double = center - (photo.figure[0] + photo.figure[1]) / 2 * dh
            return (clamp(y, open.bottom - dh - storyAbove, open.top), "all of the person the photo shows")
        }
        // One that reaches the photo's top edge isn't all in the photo: its face is what's centered (#177).
        if let top = photo.headTop, top > 0, let low = photo.chin, let face = photo.mainY, low > face {
            let chin: Double = min(1, low + chinBelow * 2 * (low - face))
            if (chin - top) * dh >= closeHead * space {
                return (min(closeDrop * screen.height, center - (top + chin) / 2 * dh), "a close-up: the whole of the head")
            }
        }
        return nil
    }

    /// The middle, up and down, of a main object big enough to be centered itself on the edition (`objectTall`).
    static func objectMiddle(_ photo: Photo) -> Double? {
        guard photo.kind == .scene, !photo.whole, photo.keepLabel == Photo.mainObject, let k = photo.keepBox,
              k.y1 - k.y0 >= objectTall else { return nil }
        return (k.y0 + k.y1) / 2
    }

    /// The most people in a crowd, side by side, who fit whole in `room` (a share of the photo's width): their left
    /// and right edges. Where the eye goes (`eye`) stays on the screen, no more than `reach` from their middle; of
    /// two places for as many, the one nearer to it. Nil if no two fit.
    static func crowdBox(_ people: [(x0: Double, x1: Double)], room: Double, eye: Double,
                         reach: Double) -> (x0: Double, x1: Double, count: Int)? {
        var best: (x0: Double, x1: Double, count: Int)?
        for a in people {
            for b in people where b.x1 > a.x0 && b.x1 - a.x0 <= room {
                let middle: Double = (a.x0 + b.x1) / 2
                let n: Int = people.filter { $0.x0 >= a.x0 && $0.x1 <= b.x1 }.count
                guard n >= 2, abs(middle - eye) <= reach else { continue }
                if let t = best {
                    let nearer: Bool = abs(middle - eye) < abs((t.x0 + t.x1) / 2 - eye)
                    if n < t.count || (n == t.count && !nearer) { continue }
                }
                best = (a.x0, b.x1, n)
            }
        }
        return best
    }

    /// Whether some place for the photo's left edge (from `W - dw` to 0) has every span on the screen or off it.
    static func uncut(_ spans: [(x0: Double, x1: Double)], _ dw: Double, _ W: Double) -> Bool {
        var places: [Double] = [0, W - dw]
        for t in spans {
            places += [-t.x0 * dw, W - t.x1 * dw, -t.x1 * dw, W - t.x0 * dw]
        }
        return places.contains { o in o >= W - dw - 1e-9 && o <= 1e-9 && !cutsHead(o, spans, dw, W) }
    }

    /// The middle of a close-up's whole head, if the screen's side would cut it, or be within `margin` of it, with the
    /// photo centered at `cx` (feedback #178). Nil if it wouldn't, if the head is wider than the screen, or if it
    /// wasn't measured.
    static func headCut(_ photo: Photo, _ dw: Double, _ W: Double, at cx: Double, margin: Double) -> Double? {
        guard photo.solo, photo.wholeHead.count == 2, dw > W else { return nil }
        let a: Double = photo.wholeHead[0], b: Double = photo.wholeHead[1]
        guard (b - a) * dw <= W, W / 2 + (a - cx) * dw < margin || W / 2 + (b - cx) * dw > W - margin else { return nil }
        return (a + b) / 2
    }

    /// Whether the screen's sides cut a head, with the photo's left edge at `ox`.
    static func cutsHead(_ ox: Double, _ heads: [(x0: Double, x1: Double)], _ dw: Double, _ W: Double) -> Bool {
        for h in heads {
            let a: Double = ox + h.x0 * dw, b: Double = ox + h.x1 * dw
            if (a < -0.5 && b > 0.5) || (a < W - 0.5 && b > W + 0.5) { return true }
        }
        return false
    }

    /// The mockup's clamp: at least `lo`, and no more than `hi` unless `lo` is more.
    static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { max(lo, min(hi, v)) }
}
