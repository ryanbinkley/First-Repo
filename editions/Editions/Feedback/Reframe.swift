import EditionsCore
import SwiftUI
import UIKit

/// The photo a feedback note can reframe: the one on screen when the button was tapped, where it was (in a
/// story, at its break, or on the edition), and which story and edition, for the record sent to our CDP.
struct ReframeTarget {
    let photo: Photo
    let inStory: Bool
    let storyID: String
    let editionID: UUID
    /// On the iPad, the open space above the story card, when the story had just opened (feedback #166).
    var opening: PadRect? = nil
}

/// A reframing done: the framing set by hand (nil: back to the app's own framing) and a picture of it.
struct Reframed {
    let hand: HandFraming?
    let picture: UIImage?
}

/// Reframing a photo by hand, from a feedback note (the owner, Dec. 6, 2026: "It would be easier for me to just
/// reframe the photo in the feedback tab vs. describe what I'd like to see. It needs to be exceedingly simple,
/// using touch gestures"). The photo fills the screen as the app shows it, with the edition's card (or, in a
/// story, the caption) drawn where it covers the photo. One finger moves the photo, two zoom it. Done keeps it.
///
/// The framing is kept as a `HandFraming`: how far the photo is zoomed, and which point of it sits in the
/// middle of the open space. The same framing serves every screen, on the edition and in the story.
///
/// On the iPad's landscape layout it's the iPad's geometry (the owner, Dec. 14, 2026: "On iPad, the reframing
/// template reflects the geometry from the phone, not the iPad"): on the edition, the photo as the iPad frames
/// it, with the deck of cards down the right side and the open space on the left; in a story, the photo in its
/// window, with the caption under it and the story's details on the left.
struct ReframeView: View {
    let target: ReframeTarget
    let screen: ScreenSize
    let done: (Reframed) -> Void

    @Environment(\.dismiss) private var dismiss
    /// The framing as shown, and as it was when the gesture under way began.
    @State private var live: HandFraming
    @State private var base: HandFraming
    @State private var pinching = false
    @State private var pinchFrom: HandFraming
    /// How far the finger had moved while a pinch was on: a pinch zooms, it doesn't move the photo.
    @State private var skipped: CGSize = .zero
    @State private var changed = false
    /// Reset: the app's own framing, kept as none set by hand.
    @State private var backToApp = false
    @State private var chrome = true

    init(target: ReframeTarget, screen: ScreenSize, start: HandFraming, done: @escaping (Reframed) -> Void) {
        self.target = target
        self.screen = screen
        self.done = done
        _live = State(initialValue: start)
        _base = State(initialValue: start)
        _pinchFrom = State(initialValue: start)
    }

    /// The photo with the framing as it is now: the edition's, or, in a story on the iPad, the story's.
    private var shown: Photo {
        var p: Photo = PhotoLab.shared.automatic(target.photo)
        if pad != nil && target.inStory {
            p.storyHand = live
        } else {
            p.hand = live
        }
        return p
    }

    var body: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            ZStack(alignment: .topLeading) {
                if let pad {
                    padPhoto(pad)
                        .accessibilityHidden(true)
                } else {
                    PhotoView(photo: shown, screen: screen, storyShare: target.inStory ? 1 : 0, animatesFraming: false)
                        .accessibilityHidden(true)
                }
                guides
                    .allowsHitTesting(false)
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(move)
                    .accessibilityIdentifier("reframe-photo")
                if chrome {
                    controls(top: Double(insets.top))
                }
            }
            .frame(width: screen.width, height: screen.height, alignment: .topLeading)
            .gesture(StoryPinch(began: pinchBegan, changed: pinchChanged, ended: pinchEnded))
            .ignoresSafeArea()
        }
        .background(Color.black)
        .statusBarHidden()
    }

    // MARK: - The iPad

    /// The iPad's landscape layout, when it's the one on screen.
    private var pad: PadLayout? { Self.padLayout(on: screen) }

    static func padLayout(on screen: ScreenSize) -> PadLayout? {
        PadLayout.fits(screen) ? PadLayout(screen: screen) : nil
    }

    /// On the iPad, the box the photo is framed in and where its subject goes: the screen, and the open space
    /// left of the deck, on the edition; in a story, the whole screen, its subject in the story's window
    /// (feedback #120), or above the story card as the story opens (#166).
    static func padPlace(_ pad: PadLayout, _ t: ReframeTarget) -> (box: ScreenSize, open: PadRect?, inStory: Bool) {
        (pad.screen, t.inStory ? t.opening ?? pad.window : pad.editionOpen, t.inStory)
    }

    /// The photo as the iPad shows it: behind the edition, or behind the story, covering the screen.
    private func padPhoto(_ pad: PadLayout) -> some View {
        let at = Self.padPlace(pad, target)
        return PadPhoto(photo: shown, box: at.box, open: at.open, inStory: at.inStory, animates: false)
    }

    /// Where the iPad draws over the photo: the deck down the right side (the card in front, and the ones above
    /// and below it, smaller) and the weather card at the lower left (feedback #154); in a story, the caption under
    /// the window and the story's details on the left, or, as it opens, the details and the story card low on the right.
    @ViewBuilder
    private func padGuides(_ pad: PadLayout) -> some View {
        ZStack(alignment: .topLeading) {
            if target.inStory, let o = target.opening {
                let info: PadRect = pad.infoCard
                let top: Double = o.maxY + 12 * pad.k
                cover(label: "Story details")
                    .frame(width: info.width, height: info.height)
                    .offset(x: info.x, y: info.y)
                cover(label: "Story")
                    .frame(width: o.width, height: max(0, screen.height - top))
                    .offset(x: o.x, y: top)
            } else if target.inStory {
                let w: PadRect = pad.window
                let info: PadRect = pad.infoCard
                // The story's cards above and below the photo's break, the window and its caption between them.
                let breakTop: Double = w.midY - pad.gapHeight / 2
                let breakBottom: Double = w.midY + pad.gapHeight / 2
                cover(label: "Story details")
                    .frame(width: info.width, height: info.height)
                    .offset(x: info.x, y: info.y)
                cover(label: "Story")
                    .frame(width: w.width, height: max(0, breakTop))
                    .opacity(0.6)
                    .offset(x: w.x, y: 0)
                cover(label: "")
                    .frame(width: w.width, height: max(0, screen.height - breakBottom))
                    .opacity(0.6)
                    .offset(x: w.x, y: breakBottom)
                cover(label: "Caption")
                    .frame(width: w.width, height: 44 * pad.k)
                    .offset(x: w.x, y: pad.captionStop)
            } else {
                let weather: PadRect = pad.weatherCard
                cover(label: "Weather")
                    .frame(width: weather.width, height: weather.height)
                    .offset(x: weather.x, y: weather.y)
                ForEach([-2, 2, -1, 1, 0], id: \.self) { rel in
                    let pose = pad.cardPose(Double(rel))
                    let cw: Double = pad.cardWidth * pose.scale
                    let ch: Double = pad.cardHeight * pose.scale
                    cover(label: rel == 0 ? "Story card" : "")
                        .frame(width: cw, height: ch)
                        .opacity(rel == 0 ? 1 : (abs(rel) == 1 ? 0.6 : 0.4))
                        .offset(x: pad.deckX - cw / 2, y: pose.y - ch / 2)
                }
            }
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
    }

    /// The photo framed as the iPad frames it, as a framing set by hand.
    static func padFraming(_ p: Photo, _ pad: PadLayout, _ target: ReframeTarget) -> HandFraming {
        let at = padPlace(pad, target)
        let f: PhotoFrame = PadFraming.frame(p, box: at.box, open: at.open, inStory: at.inStory)
        return PadFraming.handFraming(of: f, box: at.box, open: at.open, inStory: at.inStory)
    }

    // MARK: - What covers the photo

    /// Where the app draws over the photo: the edition's story card, or the caption in a story. The photo's
    /// subject belongs in the open space above it.
    @ViewBuilder
    private var guides: some View {
        if let pad {
            padGuides(pad)
        } else if target.inStory {
            let open = Framing.storyOpening(screen)
            let margin: Double = Double(Theme.sideMargin)
            cover(label: "Caption")
                .frame(width: screen.width - 2 * margin, height: Framing.storyCaption - 12)
                .offset(x: margin, y: open.bottom + 6)
        } else {
            cover(label: "Story card")
                .frame(width: Motion.cardWidth, height: Motion.cardHeight)
                .offset(x: (screen.width - Motion.cardWidth) / 2, y: Motion.cardTop(screen))
        }
    }

    private func cover(label: String) -> some View {
        RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
            .fill(Color.white.opacity(0.88))
            .overlay {
                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.black.opacity(0.35))
            }
    }

    // MARK: - Buttons

    private func controls(top: Double) -> some View {
        VStack(spacing: 10) {
            HStack {
                pill("Cancel", id: "reframe-cancel") { dismiss() }
                Spacer()
                pill("Reset", id: "reframe-reset") { reset() }
                    .accessibilityLabel("Back to the app's framing")
                Spacer()
                pill("Done", id: "reframe-done", bold: true) { finish() }
            }
            Text("Drag to move · Pinch to zoom")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.black.opacity(0.45), in: Capsule())
                .opacity(changed ? 0 : 1)
                .animation(.easeOut(duration: 0.3), value: changed)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 14)
        .padding(.top, max(12, top + 4))
        .frame(width: screen.width, alignment: .top)
    }

    private func pill(_ title: String, id: String, bold: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: bold ? .semibold : .regular))
                .foregroundStyle(bold ? Color.black : Color.white)
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(bold ? Color.white : Color.black.opacity(0.55), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(bold ? 0 : 0.3), lineWidth: 1))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    // MARK: - Gestures

    /// One finger moves the photo with it; past the screen's edges it stops there.
    private var move: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if pinching {
                    skipped = value.translation
                    return
                }
                let dx: Double = Double(value.translation.width - skipped.width)
                let dy: Double = Double(value.translation.height - skipped.height)
                guard abs(dx) + abs(dy) > 0.5 else { return }
                live = moved(dx: dx, dy: dy)
                touched()
            }
            .onEnded { _ in
                if !pinching {
                    settle()
                }
                skipped = .zero
            }
    }

    private func pinchBegan() {
        settle()
        pinching = true
        pinchFrom = base
    }

    /// Two fingers zoom about the middle of the open space.
    private func pinchChanged(_ scale: Double) {
        guard pinching, abs(scale - 1) > 0.001 else { return }
        live = zoomed(by: scale)
        touched()
    }

    private func pinchEnded() {
        pinching = false
        settle()
    }

    /// The framing moved by a drag, on the phone's layout or the iPad's.
    private func moved(dx: Double, dy: Double) -> HandFraming {
        if let pad {
            let at = Self.padPlace(pad, target)
            return PadFraming.moved(base, dx: dx, dy: dy, shown, box: at.box, open: at.open, inStory: at.inStory)
        }
        return Framing.moved(base, dx: dx, dy: dy, shown, on: screen)
    }

    /// The framing zoomed by a pinch, on the phone's layout or the iPad's.
    private func zoomed(by scale: Double) -> HandFraming {
        if let pad {
            let at = Self.padPlace(pad, target)
            return PadFraming.zoomed(pinchFrom, by: scale, shown, box: at.box, open: at.open, inStory: at.inStory)
        }
        return Framing.zoomed(pinchFrom, by: scale, shown, on: screen)
    }

    /// The framing as it shows, stopped at the edges, on the phone's layout or the iPad's.
    private func settledNow() -> HandFraming {
        if let pad {
            let at = Self.padPlace(pad, target)
            return PadFraming.settled(live, shown, box: at.box, open: at.open, inStory: at.inStory)
        }
        return Framing.settled(live, shown, on: screen, inStory: target.inStory)
    }

    private func touched() {
        changed = true
        backToApp = false
    }

    /// The framing as it shows, once the photo has stopped at the screen's edges: the next gesture starts there.
    private func settle() {
        let now: HandFraming = settledNow()
        live = now
        base = now
    }

    /// The app's own framing again.
    private func reset() {
        let app: HandFraming = Self.appFraming(target, on: screen)
        live = app
        base = app
        pinchFrom = app
        changed = true
        backToApp = true
    }

    /// Keeps the framing, with a picture of it (the buttons gone from it), and goes back to the note.
    private func finish() {
        guard changed else {
            dismiss()
            return
        }
        let now: HandFraming = settledNow()
        live = now
        base = now
        chrome = false
        let hand: HandFraming? = backToApp ? nil : now
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            let picture: UIImage? = Feedback.captureScreen()
            done(Reframed(hand: hand, picture: picture))
            dismiss()
        }
    }

    /// The app's own framing of the photo, as a framing set by hand.
    static func appFraming(_ target: ReframeTarget, on screen: ScreenSize) -> HandFraming {
        if let pad = padLayout(on: screen) {
            return padFraming(PhotoLab.shared.automatic(target.photo), pad, target)
        }
        let f: PhotoFrame = Framing.frame(PhotoLab.shared.automatic(target.photo), on: screen)
        return Framing.handFraming(of: f, on: screen, inStory: target.inStory)
    }

    /// The framing the photo shows now, on this phone: where reframing starts.
    static func shownFraming(_ target: ReframeTarget, on screen: ScreenSize) -> HandFraming {
        if let pad = padLayout(on: screen) {
            return padFraming(PhotoLab.shared.photo(target.photo), pad, target)
        }
        let f: PhotoFrame = Framing.frame(PhotoLab.shared.photo(target.photo), on: screen)
        return Framing.handFraming(of: f, on: screen, inStory: target.inStory)
    }
}

extension Feedback {
    /// The screenshot and the photo reframed, side by side, for the note: before on the left, after on the
    /// right, each labeled.
    @MainActor
    static func beforeAfter(_ before: UIImage?, _ after: UIImage?, afterLabel: String) -> UIImage? {
        guard let after else { return before }
        guard let before, before.size.width > 0 else { return after }
        let w: CGFloat = after.size.width, h: CGFloat = after.size.height
        let bh: CGFloat = w * before.size.height / before.size.width
        let label: CGFloat = 48, gap: CGFloat = 16
        let size = CGSize(width: 2 * w + gap, height: max(h, bh) + label)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let type: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 22),
                                                   .foregroundColor: UIColor.black, .paragraphStyle: style]
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            NSAttributedString(string: "Before", attributes: type).draw(in: CGRect(x: 0, y: 11, width: w, height: 30))
            NSAttributedString(string: afterLabel, attributes: type)
                .draw(in: CGRect(x: w + gap, y: 11, width: w, height: 30))
            before.draw(in: CGRect(x: 0, y: label, width: w, height: bh))
            after.draw(in: CGRect(x: w + gap, y: label, width: w, height: h))
        }
    }
}
