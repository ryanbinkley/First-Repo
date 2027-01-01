import EditionsCore
import SwiftUI

/// A photo, framed by EditionsCore's `Framing` (the mockup's frameFor) for this screen. When the photo doesn't
/// fill the screen, a blurred, darkened copy of it fills the rest, and the photo's top and bottom edges fade
/// into it rather than stopping in a hard line (the owner, Dec. 5, 2026). `pose` is where it is in its slow
/// drift (scaled about its middle, then moved); with `drifting`, a new pose is reached linearly over a drift
/// leg, as the mockup's CSS transition does.
///
/// Gallery mode (`zoom`, `pan`) zooms the photo about the middle of the screen, then moves it, before the
/// screen cuts it: zoomed out, the whole photo shows, not just the part its framing showed (feedback #2).
///
/// Plain bars in the photo's file are left out (feedback #11). A grid of portraits shows the main person's
/// picture alone on the edition and fades to the whole grid in the story (feedback #9).
struct PhotoView: View {
    let photo: Photo?
    let screen: ScreenSize
    var pose: Motion.Pose = .still
    var drifting = false
    var zoom: Double = 1
    var pan: CGSize = .zero
    var gallery = false
    /// From where it is on the edition (0) to where it is in a story, at its break (1): a small photo is
    /// centered on the screen there.
    var storyShare: Double = 0
    /// A photo whose framing changes while it's on screen moves gently into it; not while it's reframed by hand.
    var animatesFraming = true
    /// The photo showing, when this one may be faded out behind it: that one is fetched first.
    var front: Photo? = nil

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black
            if let photo {
                // With what the phone's analysis found, once it's done (PhotoLab).
                let p: Photo = PhotoLab.shared.photo(photo)
                let whole: PhotoFrame = Framing.frame(p, on: screen).placed(storyShare: storyShare)
                // A grid of portraits: the main person's picture alone on the edition, fading to the whole grid
                // as the story's card comes over it (feedback #9). The grid holds still; gallery mode shows it.
                if let edition = Framing.editionFrame(p, on: screen) {
                    if gallery || storyShare > 0 {
                        layer(photo, whole, pose: .still)
                    }
                    if !gallery && storyShare < 1 {
                        layer(photo, edition, pose: pose)
                            .opacity(1 - storyShare)
                    }
                } else {
                    layer(photo, whole, pose: pose)
                }
            }
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .clipped()
        // A photo on screen that isn't analyzed yet goes first: one still waiting its turn, or one whose analysis
        // failed (feedback #66: a story's photo was still framed on its middle).
        .fetching(photo, behind: front)
        .accessibilityElement()
        .accessibilityLabel(photo?.caption ?? "")
        .accessibilityHidden(photo?.caption.isEmpty ?? true)
    }

    /// The photo in one framing: over a blurred, darkened copy of itself when it doesn't fill the screen. A map,
    /// chart, diagram or grid shown whole is on black instead, its edges as they are (feedback #24).
    private func layer(_ photo: Photo, _ frame: PhotoFrame, pose: Motion.Pose) -> some View {
        let midX: Double = screen.width / 2, midY: Double = screen.height / 2
        let x: Double = midX + (frame.x + frame.width / 2 + pose.x - midX) * zoom + Double(pan.width) - frame.width / 2
        let y: Double = midY + (frame.y + frame.height / 2 + pose.y - midY) * zoom + Double(pan.height) - frame.height / 2
        // The blurred copy covers the screen.
        let cover: Double = max(screen.width / max(1, frame.width), screen.height / max(1, frame.height))
        return ZStack(alignment: .topLeading) {
            if !frame.fillsScreen && !frame.whole {
                CroppedPicture(photo: photo, crop: frame.crop, width: frame.width * cover, height: frame.height * cover)
                    .frame(width: screen.width, height: screen.height)
                    .clipped()
                    .blur(radius: 28)
                    .overlay { Color.black.opacity(0.35) }
            }
            CroppedPicture(photo: photo, crop: frame.crop, width: frame.width, height: frame.height)
                .mask {
                    // In gallery mode the photo's edges show as they are.
                    if frame.fillsScreen || gallery || frame.whole {
                        Rectangle()
                    } else {
                        EdgeFade(height: frame.height)
                    }
                }
                .scaleEffect(pose.s * zoom)
                .offset(x: x, y: y)
                .animation(drifting ? .linear(duration: Motion.driftSeconds) : nil, value: pose)
                // A photo whose analysis lands while it's on screen moves gently into its framing.
                .animation(animatesFraming ? .easeInOut(duration: 0.6) : nil, value: frame)
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
    }
}

/// The picture, or the part of it that `crop` names ([left, top, right, bottom] fractions; empty for all of it:
/// the picture inside plain bars, a grid's portrait), drawn at `width` by `height`.
struct CroppedPicture: View {
    let photo: Photo
    let crop: [Double]
    let width: Double
    let height: Double

    var body: some View {
        if let c = Photo.box(crop) {
            let fullWidth: Double = width / (c.x1 - c.x0), fullHeight: Double = height / (c.y1 - c.y0)
            Picture(photo: photo, fill: false)
                .frame(width: fullWidth, height: fullHeight)
                .offset(x: -c.x0 * fullWidth, y: -c.y0 * fullHeight)
                .frame(width: width, height: height, alignment: .topLeading)
                .clipped()
        } else {
            Picture(photo: photo, fill: false)
                .frame(width: width, height: height)
                .clipped()
        }
    }
}

/// A photo that doesn't fill the screen fades in over its top `fade` points and out over its bottom ones.
struct EdgeFade: View {
    let height: Double
    static let fade: Double = 56

    var body: some View {
        let f: Double = min(0.3, Self.fade / max(1, height))
        LinearGradient(stops: [.init(color: .clear, location: 0),
                               .init(color: .black, location: f),
                               .init(color: .black, location: 1 - f),
                               .init(color: .clear, location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }
}

/// The picture itself: a demo drawing, or the photo from adn.com. A photo from the web fills its frame: the
/// frame has the photo's own shape, so nothing is cut unless the feed gave the wrong size.
private struct Picture: View {
    let photo: Photo
    let fill: Bool

    var body: some View {
        if photo.src.hasPrefix("demo:") {
            DemoPicture(photo: photo)
        } else {
            RemotePicture(url: URL(string: photo.src))
        }
    }
}

/// A stand-in for a photo: a soft gradient, a dashed box around the region of interest, and a dot on the
/// subject, so the framing can be seen working before there are real photos.
struct DemoPicture: View {
    let photo: Photo

    private static let palettes: [(Color, Color)] = [
        (Color(hex: 0x2E4A62), Color(hex: 0xC98B5A)),
        (Color(hex: 0x3B5641), Color(hex: 0xB9C7A3)),
        (Color(hex: 0x4A3B5C), Color(hex: 0xD9A2A0)),
        (Color(hex: 0x23394F), Color(hex: 0x8FB3C9)),
        (Color(hex: 0x5B4632), Color(hex: 0xE0C08A)),
        (Color(hex: 0x2F3E46), Color(hex: 0x84A98C)),
    ]

    private var palette: (Color, Color) {
        let number = Int(photo.src.split(separator: ":").dropFirst().first ?? "") ?? 0
        return Self.palettes[number % Self.palettes.count]
    }

    var body: some View {
        GeometryReader { g in
            let w = Double(g.size.width), h = Double(g.size.height)
            let r = photo.region
            let dot = min(w, h) * 0.09
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [palette.0, palette.1], startPoint: .top, endPoint: .bottom)
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.white.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    .frame(width: (r.x1 - r.x0) * w, height: (r.y1 - r.y0) * h)
                    .offset(x: r.x0 * w, y: r.y0 * h)
                if photo.kind == .subject, let ax = photo.anchorX, let ay = photo.anchorY {
                    Circle()
                        .fill(Color.white.opacity(0.85))
                        .frame(width: dot, height: dot)
                        .offset(x: ax * w - dot / 2, y: ay * h - dot / 2)
                }
            }
        }
    }
}
