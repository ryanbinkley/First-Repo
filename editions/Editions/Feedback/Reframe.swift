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

    /// The photo with the framing as it is now.
    private var shown: Photo {
        var p: Photo = PhotoLab.shared.automatic(target.photo)
        p.hand = live
        return p
    }

    var body: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            ZStack(alignment: .topLeading) {
                PhotoView(photo: shown, screen: screen, storyShare: target.inStory ? 1 : 0, animatesFraming: false)
                    .accessibilityHidden(true)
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

    // MARK: - What covers the photo

    /// Where the app draws over the photo: the edition's story card, or the caption in a story. The photo's
    /// subject belongs in the open space above it.
    @ViewBuilder
    private var guides: some View {
        if target.inStory {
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
                live = Framing.moved(base, dx: dx, dy: dy, shown, on: screen)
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
        live = Framing.zoomed(pinchFrom, by: scale, shown, on: screen)
        touched()
    }

    private func pinchEnded() {
        pinching = false
        settle()
    }

    private func touched() {
        changed = true
        backToApp = false
    }

    /// The framing as it shows, once the photo has stopped at the screen's edges: the next gesture starts there.
    private func settle() {
        let now: HandFraming = Framing.settled(live, shown, on: screen, inStory: target.inStory)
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
        let now: HandFraming = Framing.settled(live, shown, on: screen, inStory: target.inStory)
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
        let f: PhotoFrame = Framing.frame(PhotoLab.shared.automatic(target.photo), on: screen)
        return Framing.handFraming(of: f, on: screen, inStory: target.inStory)
    }

    /// The framing the photo shows now, on this phone: where reframing starts.
    static func shownFraming(_ target: ReframeTarget, on screen: ScreenSize) -> HandFraming {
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
