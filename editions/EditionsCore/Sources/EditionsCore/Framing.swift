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
    /// Where its top is in a story, at the photo's own break: the same as `y`, except for a photo too small to
    /// reach from above the window to below the card (a map shown whole, a photo made smaller to keep people
    /// whole), which is centered on the screen there (the owner, Dec. 5, 2026, feedback #14 and #18).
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

    /// One framing per photo, on the edition and in the story: the more zoomed in of the two (round 28),
    /// so opening a story never zooms the photo.
    public static func frame(_ photo: Photo, on screen: ScreenSize) -> PhotoFrame {
        let a = frame(photo, on: screen, layout: .edition(screen))
        let b = frame(photo, on: screen, layout: .story(screen))
        return b.scale > a.scale ? onEdition(b, photo, on: screen) : a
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
        return f
    }

    /// The edition's own framing, for a grid of portraits: the main person's picture alone, cropped from the
    /// grid and larger (the owner, Dec. 5, 2026, feedback #9). Nil for other photos, which are framed the same
    /// on the edition and in the story. As a story opens, its photo fades from this to the whole grid.
    public static func editionFrame(_ photo: Photo, on screen: ScreenSize) -> PhotoFrame? {
        guard let p = portrait(photo) else { return nil }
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
        p.content = []
        p.cell = []
        p.cellRegion = []
        return p
    }

    /// Why the photo is framed as it is on this screen: which layout's framing is used, whether it fills the
    /// screen, and what it's centered on. With the analysis's reasons (`photo.why`), for feedback notes.
    public static func reasons(_ photo: Photo, on screen: ScreenSize) -> [String] {
        if let p = portrait(photo) {
            let c = photo.cell.map { String(format: "%.2f", $0) }
            return ["on the edition, the main person's own picture in the grid (x \(c[0])–\(c[2]), y \(c[1])–\(c[3])), "
                    + "framed on its own: " + reasons(p, on: screen).joined(separator: "; ")
                    + "; as a story opens it fades to the whole grid, framed as: "
                    + reasons(withoutCell(photo), on: screen).joined(separator: "; ")]
        }
        var a: [String] = [], b: [String] = []
        let edition = frame(photo, on: screen, layout: .edition(screen), why: &a)
        let story = frame(photo, on: screen, layout: .story(screen), why: &b)
        if story.scale > edition.scale {
            var lines: [String] = ["the story's framing (it zooms in more than the edition's, so opening the story never zooms)"] + b
            let shown = onEdition(story, photo, on: screen)
            if abs(shown.y - story.y) > 0.5 {
                lines.append("on the edition, placed so what it's about is above the card (\(Int(shown.y.rounded())) from the top, "
                             + "\(Int(story.y.rounded())) in the story); it moves there as the story opens")
            }
            return lines
        }
        return ["the edition's framing (it zooms in at least as much as the story's)"] + a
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
    static func frame(_ photo: Photo, on screen: ScreenSize, layout: FrameLayout, scale forced: Double? = nil,
                      explaining why: inout [String]?) -> PhotoFrame {
        // Plain bars that are part of the file are left out: the picture inside them is framed as the photo.
        if let c = photo.contentBox {
            why?.append("the plain bars along its sides are left out; the picture inside them is framed")
            var f = frame(cropped(photo, to: c), on: screen, layout: layout, scale: forced, explaining: &why)
            f.crop = photo.content
            return f
        }
        let W = screen.width, H = screen.height
        let w = photo.width > 0 ? photo.width : 1600, h = photo.height > 0 ? photo.height : 1067
        let r = photo.region
        let wy0 = layout.windowTop, wy1 = layout.cardTop - 14, winH = wy1 - wy0
        let edge = layout.blurAtMiddle ? layout.cardTop + layout.cardHeight / 2 : layout.cardTop
        let topReq = wy0 - 20, botReq = edge + 45
        let rw = (r.x1 - r.x0) * w, rh = (r.y1 - r.y0) * h
        let sCover = max(W / w, H / h)
        let sFit = min(W * 0.94 / rw, winH * 0.94 / rh)
        let sFloor = max(W / w, (botReq - topReq) / h)
        // Judgement: textures fill the screen; so does any photo that would only lose a sliver by filling.
        // Everything else keeps its region of interest in view.
        var s = (photo.fill || sFit >= sCover * 0.85) ? sCover : max(sFit, sFloor)
        if why != nil {
            let share = Int((sFit / sCover * 100).rounded())
            if photo.whole {
            } else if photo.fill {
                why?.append("a texture: fills the screen")
            } else if sFit >= sCover * 0.85 {
                why?.append("filling the screen keeps the region in view, or loses only a sliver (it fits at \(share)% of the fill zoom; 85% is enough): fills the screen")
            } else {
                why?.append("filling the screen would cut the region (it fits only at \(share)% of the fill zoom; 85% is needed): shown from above the window to below the card, over a blurred copy")
            }
        }
        // The whole photo on the screen, however small: maps, charts and diagrams (the owner, Dec. 5, 2026).
        let sWhole = min(W / w, H / h)
        if photo.whole {
            s = sWhole
            why?.append("a map, chart or diagram: the whole of it is shown")
        }
        // People and animals are never cut in two by the screen's sides (the owner, Dec. 5, 2026): if they
        // don't fit side by side, the photo is shown smaller, down to its whole width.
        var keep = photo.keepBox
        var keepWhat: String = photo.keepWhat
        let margin: Double = 8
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
            cx = (photo.solo || photo.groupWidth * dw > W * 0.86) ? (photo.mainX ?? ax) : ax
            if why != nil {
                if photo.solo {
                    why?.append("centered on the person's face")
                } else if photo.groupWidth * dw > W * 0.86 {
                    why?.append("the group is too wide for the screen (\(Int(photo.groupWidth * dw)) of \(Int(W)) points): centered on the main person")
                } else {
                    why?.append("the group fits on the screen: centered on the group")
                }
            }
        } else if photo.kind == .scene, let ax = photo.anchorX {
            cx = ax
            why?.append("a scene: centered where the eye goes (x \(String(format: "%.2f", ax)))")
        } else if why != nil {
            why?.append(photo.kind == .subject ? "centered on the region" : "a scene: centered on its region")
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
        var oy = (wy0 + wy1) / 2 - (r.y0 + r.y1) / 2 * dh
        if photo.whole {
            // In the middle of the window if it fits there; otherwise as high as it needs to be to show it all.
            oy = max(0, min((wy0 + wy1) / 2 - dh / 2, H - dh))
        } else if full {
            oy = clamp(oy, H - dh, 0)
        } else if dh < botReq - topReq - 0.5 {
            // Too small to reach from above the window to below the card: in the middle of the window.
            oy = max(0, (wy0 + wy1) / 2 - dh / 2)
        } else {
            oy = clamp(oy, botReq - dh, topReq)
        }
        // Room above the main person's head (the owner, Dec. 6, 2026, feedback #43 and #44): its top at least
        // `headroom` of the screen's height down. The photo moves down for it, over its blurred copy; one that fills the screen only as far as its own top
        // edge, and none so far that the person's face goes below the window.
        if !photo.whole, photo.kind == .subject, let top = photo.headTop, top >= 0.01 {
            let line: Double = headroom * H
            var moved: Double = line - top * dh
            if full { moved = min(moved, 0) }
            if !full { moved = min(moved, max(oy, H - dh)) }
            if let my = photo.mainY ?? photo.anchorY { moved = min(moved, max(oy, wy1 - my * dh)) }
            if moved > oy + 0.5 {
                why?.append("moved down \(Int((moved - oy).rounded())) for room above the person's head (its top at least "
                            + "\(Int(line.rounded())) from the top of the screen)")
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
        // In a story, a photo too small to reach from above the window to below the card is centered on the
        // screen.
        let story = FrameLayout.story(screen)
        let storySpan: Double = (story.cardTop + story.cardHeight / 2 + 45) - (story.windowTop - 20)
        let storyY: Double = !full && dh < storySpan - 0.5 ? (H - dh) / 2 : oy
        return PhotoFrame(
            scale: s, x: ox, y: oy, width: dw, height: dh, fillsScreen: full, isScene: scene,
            driftXMin: xMin, driftXMax: xMax,
            driftYMin: full ? max(H - dh - oy, -slackY) : (photo.whole ? 0 : -slackY),
            driftYMax: full ? min(-oy, slackY) : (photo.whole ? 0 : slackY),
            storyY: storyY, whole: photo.whole)
    }

    /// Whether some place for the photo's left edge (from `W - dw` to 0) has every span on the screen or off it.
    static func uncut(_ spans: [(x0: Double, x1: Double)], _ dw: Double, _ W: Double) -> Bool {
        var places: [Double] = [0, W - dw]
        for t in spans {
            places += [-t.x0 * dw, W - t.x1 * dw, -t.x1 * dw, W - t.x0 * dw]
        }
        return places.contains { o in o >= W - dw - 1e-9 && o <= 1e-9 && !cutsHead(o, spans, dw, W) }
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
