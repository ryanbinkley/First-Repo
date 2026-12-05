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
}

/// Automatic framing (rounds 6–10 and 28). Each photo carries a region of interest found by the analysis
/// step. The photo is scaled and placed so that region sits in the open window between the masthead and
/// the card. If filling the whole screen would crop the region, the photo is shown larger than the window
/// but not full-screen, over a blurred, darkened copy of itself. A port of the mockup's `frameFor`.
public enum Framing {
    /// One framing per photo, on the edition and in the story: the more zoomed in of the two (round 28),
    /// so opening a story never zooms the photo.
    public static func frame(_ photo: Photo, on screen: ScreenSize) -> PhotoFrame {
        let a = frame(photo, on: screen, layout: .edition(screen))
        let b = frame(photo, on: screen, layout: .story(screen))
        return b.scale > a.scale ? b : a
    }

    /// Why the photo is framed as it is on this screen: which layout's framing is used, whether it fills the
    /// screen, and what it's centered on. With the analysis's reasons (`photo.why`), for feedback notes.
    public static func reasons(_ photo: Photo, on screen: ScreenSize) -> [String] {
        var a: [String] = [], b: [String] = []
        let edition = frame(photo, on: screen, layout: .edition(screen), why: &a)
        let story = frame(photo, on: screen, layout: .story(screen), why: &b)
        if story.scale > edition.scale {
            return ["the story's framing (it zooms in more than the edition's, so opening the story never zooms)"] + b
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

    /// The framing, and with `why` not nil, the reasons for it.
    static func frame(_ photo: Photo, on screen: ScreenSize, layout: FrameLayout,
                      explaining why: inout [String]?) -> PhotoFrame {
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
        let keep = photo.keepBox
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
        let dw = w * s, dh = h * s
        let full = dh >= H - 0.5 && dw >= W - 0.5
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
            if abs(moved - ox) > 0.5 { why?.append("moved to keep \(photo.keepWhat) on the screen") }
            ox = moved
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
        return PhotoFrame(
            scale: s, x: ox, y: oy, width: dw, height: dh, fillsScreen: full, isScene: scene,
            driftXMin: xMin, driftXMax: xMax,
            driftYMin: full ? max(H - dh - oy, -slackY) : (photo.whole ? 0 : -slackY),
            driftYMax: full ? min(-oy, slackY) : (photo.whole ? 0 : slackY))
    }

    /// The mockup's clamp: at least `lo`, and no more than `hi` unless `lo` is more.
    static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { max(lo, min(hi, v)) }
}
