import EditionsCore
import SwiftUI
import UIKit

/// The photo open in gallery mode on the iPad: the story, and which of its photos.
struct PadGalleryOpen: Equatable {
    var story: Story
    var photo: Int
    /// Where the photo's caption was on the screen as gallery mode opened, if it showed: it stays there
    /// (feedback #139). None (the lead photo, opened from the top of the story): at the bottom.
    var caption: CGRect? = nil
}

/// Gallery mode on the iPad, with the phone's controls (the owner, Dec. 15, 2026, feedback #113). A tap on a
/// photo's break in a story opens it over everything: the photo whole in the middle of the screen, on black, its caption
/// at the bottom (`PadGallery`). Two fingers zoom it, about the point between them, from whole to five times
/// that, and a trackpad's pinch does the same; one finger moves it, or two on a trackpad; let go, it stays where
/// it can be seen. A tap on it, the X in the top corner, or Escape, goes back to the story where it was.
struct PadGalleryLayer: View {
    @Environment(EditionMotion.self) private var motion
    let pad: PadLayout
    let safeTop: Double
    let open: PadGalleryOpen
    let close: () -> Void

    /// The photo's zoom (1 whole) and how far it's moved from the middle of the screen.
    @State private var zoom: Double = 1
    @State private var pan: CGSize = .zero
    /// Where it was when the finger went down (or a pinch or the trackpad's fingers let go).
    @State private var basePan: CGSize = .zero
    /// A pinch: where it started, the zoom and move then, and the point between the fingers last seen.
    @State private var pinching = false
    @State private var pinchZoom: Double = 1
    @State private var pinchPan: CGSize = .zero
    @State private var pinchAt: CGPoint = .zero
    @State private var lastAt: CGPoint = .zero
    /// How far the finger had moved while a pinch was on: a pinch zooms, it doesn't move the photo.
    @State private var skipped: CGSize = .zero
    /// Where and when this touch began, and whether a pinch came during it: a quick touch that hardly moved,
    /// with no pinch, is a tap, and closes gallery mode (`Motion.closesGallery`, as on the phone). A touch is new
    /// when it starts somewhere else: one that two fingers took over can be cancelled with no end, and nothing
    /// of it may carry over to the next (or the first tap after a pinch wouldn't close).
    @State private var touchStart: CGPoint?
    @State private var touchedAt: Date?
    @State private var pinched = false
    /// The move when two fingers on a trackpad started scrolling it.
    @State private var scrollBase: CGSize?
    /// Where this layer is on the screen, to put the caption back where it was in the story.
    @State private var origin: CGPoint = .zero

    var body: some View {
        let screen: ScreenSize = pad.screen
        let photo: Photo? = self.photo
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                Color.black
                if let photo {
                    let p: Photo = PhotoLab.shared.photo(photo)
                    let f: PadRect = PadGallery.fit(p, screen: screen, margin: 24 * pad.k)
                    // Scaled about its middle (the screen's), then moved.
                    CroppedPicture(photo: photo, crop: p.content, width: f.width, height: f.height)
                        .scaleEffect(zoom)
                        .offset(x: f.x + Double(pan.width), y: f.y + Double(pan.height))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(move)
                    .accessibilityElement()
                    .accessibilityLabel(label)
                    .accessibilityHint("Pinch to zoom. Tap to go back to the story.")
                    .accessibilityAddTraits(.isImage)
            }
            .frame(width: screen.width, height: screen.height, alignment: .topLeading)
            // Two fingers on a trackpad move the photo as a finger does.
            .gesture(PadTrackpadScroll(enabled: true,
                                       moved: { t in scrolled(t) },
                                       ended: { _, _ in scrollEnded() },
                                       cancelled: { scrollEnded() }))
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .onGeometryChange(for: CGPoint.self) { g in g.frame(in: .global).origin } action: { o in
            origin = o
        }
        .overlay(alignment: .topLeading) {
            // The caption stays where it was in the story, at its width (feedback #139).
            if let photo, !photo.captionLine.isEmpty, let at = open.caption {
                CaptionCard(text: photo.captionLine)
                    .frame(width: at.width, alignment: .leading)
                    .offset(x: at.minX - origin.x, y: at.minY - origin.y)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if let photo, !photo.captionLine.isEmpty, open.caption == nil {
                // Left, short of the feedback button in the bottom corner.
                CaptionCard(text: photo.captionLine)
                    .frame(maxWidth: 640 * pad.k, alignment: .leading)
                    .padding(.leading, 40 * pad.k)
                    .padding(.bottom, 32 * pad.k)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button {
                close()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.black.opacity(0.55), in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close the photo")
            .accessibilityIdentifier("pad-gallery-close")
            .padding(.top, safeTop + 8)
            .padding(.trailing, 14)
        }
        // Over the whole of it, alongside the finger's moves: two fingers zoom (the phone's `StoryPinch`, with
        // the point between them).
        .gesture(PadPinch(began: { at in pinchBegan(at) },
                          changed: { scale, at in pinchChanged(scale, at: at) },
                          ended: { pinchEnded() }))
        .accessibilityAction(.escape) { close() }
        .onAppear {
            zoom = 1
            pan = .zero
            basePan = .zero
            report()
        }
        .onDisappear {
            motion.padReading?.gallery = nil
        }
    }

    private var photo: Photo? {
        open.story.imgs.indices.contains(open.photo) ? open.story.imgs[open.photo] : nil
    }

    private var label: String {
        guard let photo, !photo.captionLine.isEmpty else { return "Photo" }
        return "Photo: " + photo.captionLine
    }

    /// The photo whole on the screen, before the zoom and move.
    private var fit: PadRect {
        guard let photo else { return PadRect(x: 0, y: 0, width: pad.screen.width, height: pad.screen.height) }
        return PadGallery.fit(PhotoLab.shared.photo(photo), screen: pad.screen, margin: 24 * pad.k)
    }

    // MARK: One finger

    private var move: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if touchStart != value.startLocation {
                    touchStart = value.startLocation
                    touchedAt = value.time
                    pinched = pinching
                    skipped = .zero
                    basePan = pan
                }
                if pinching {
                    pinched = true
                    skipped = value.translation
                    return
                }
                pan = CGSize(width: basePan.width + value.translation.width - skipped.width,
                             height: basePan.height + value.translation.height - skipped.height)
            }
            .onEnded { value in
                let seconds: Double = value.time.timeIntervalSince(touchedAt ?? value.time)
                let tap: Bool = Motion.closesGallery(dx: Double(value.translation.width),
                                                     dy: Double(value.translation.height),
                                                     seconds: seconds, pinched: pinched || pinching)
                touchStart = nil
                touchedAt = nil
                pinched = false
                skipped = .zero
                if tap {
                    close()
                    return
                }
                if !pinching { settle(at: nil) }
            }
    }

    // MARK: Two fingers

    private func pinchBegan(_ at: CGPoint) {
        pinching = true
        pinched = true
        pinchZoom = zoom
        pinchPan = pan
        pinchAt = at
        lastAt = at
    }

    /// The zoom follows the fingers, the point between them staying under them, and the photo moves with them.
    private func pinchChanged(_ scale: Double, at: CGPoint) {
        guard pinching else { return }
        let z: Double = PadGallery.clampedZoom(pinchZoom * scale, pinching: true)
        let p = PadGallery.zoomed(pan: (x: Double(pinchPan.width), y: Double(pinchPan.height)), from: pinchZoom,
                                  to: z, at: (x: Double(pinchAt.x), y: Double(pinchAt.y)), screen: pad.screen)
        zoom = z
        pan = CGSize(width: p.x + Double(at.x - pinchAt.x), height: p.y + Double(at.y - pinchAt.y))
        lastAt = at
    }

    private func pinchEnded() {
        guard pinching else { return }
        pinching = false
        settle(at: lastAt)
        // A finger still down moves it on from here.
        basePan = pan
    }

    // MARK: A trackpad

    private func scrolled(_ t: CGSize) {
        let base: CGSize = scrollBase ?? pan
        scrollBase = base
        pan = CGSize(width: base.width + t.width, height: base.height + t.height)
    }

    private func scrollEnded() {
        guard scrollBase != nil else { return }
        scrollBase = nil
        settle(at: nil)
    }

    // MARK: Letting go

    /// Back between whole and the most zoom (about `at`, or the middle), and moved where it can be seen.
    private func settle(at point: CGPoint?) {
        let screen: ScreenSize = pad.screen
        let z: Double = PadGallery.clampedZoom(zoom, pinching: false)
        var p: (x: Double, y: Double) = (x: Double(pan.width), y: Double(pan.height))
        if abs(z - zoom) > 0.0001 {
            let at: CGPoint = point ?? CGPoint(x: screen.width / 2, y: screen.height / 2)
            p = PadGallery.zoomed(pan: p, from: zoom, to: z, at: (x: Double(at.x), y: Double(at.y)), screen: screen)
        }
        p = PadGallery.settled(pan: p, zoom: z, fit: fit, screen: screen)
        let to = CGSize(width: p.x, height: p.y)
        withAnimation(.easeOut(duration: 0.22)) {
            zoom = z
            pan = to
        }
        basePan = to
        report()
    }

    /// For a feedback note: gallery mode, the photo open in it, its zoom and how far it's moved.
    private func report() {
        motion.padReading?.photo = open.photo
        motion.padReading?.gallery = EditionMotion.PadGalleryView(zoom: zoom, x: Double(pan.width),
                                                                  y: Double(pan.height))
    }
}

/// Two fingers on the iPad's gallery, or a pinch on a trackpad, alongside the finger's moves: the scale from 1,
/// and the point between the fingers in the window (the app fills it, so that's on the screen too).
struct PadPinch: UIGestureRecognizerRepresentable {
    let began: (CGPoint) -> Void
    let changed: (Double, CGPoint) -> Void
    let ended: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPinchGestureRecognizer {
        let pinch = UIPinchGestureRecognizer()
        pinch.delegate = context.coordinator
        pinch.cancelsTouchesInView = false
        return pinch
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPinchGestureRecognizer, context: Context) {
        let at: CGPoint = recognizer.location(in: nil)
        switch recognizer.state {
        case .began:
            began(at)
            changed(Double(recognizer.scale), at)
        case .changed:
            changed(Double(recognizer.scale), at)
        case .ended, .cancelled, .failed:
            ended()
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
