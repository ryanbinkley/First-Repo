import EditionsCore
import SwiftUI
import UIKit

/// A story over the edition (the mockup's story layer). Behind it, its photos on black, coming up as it opens;
/// in front, its scrolling column, and while it opens (or the reader scrolls up into the room above its first
/// card) the card stretching between the edition and the story. Swiping sideways, the column follows the
/// finger, the other story's photo fades in and its edition card arcs in from the side; once it's in the
/// middle the reader is on the edition, and this layer fades away over it.
struct StoryLayer: View {
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize
    let safeTop: Double
    let safeBottom: Double

    var body: some View {
        if let story = motion.story {
            let handoff = motion.phase == .handoff
            let background = Motion.storyBackground(motion.op)
            let dx: Double = motion.swipe?.dx ?? 0
            ZStack(alignment: .topLeading) {
                // A story from The Rabbit Hole opens from its own photo: the edition's under it is another's.
                StoryBackground(story: story, screen: screen)
                    .opacity(motion.relatedOpening ? 1 : background)
                IncomingPhoto(screen: screen)
                // Over the photo, under the cards (the owner, Dec. 5, 2026): the cards stay in front.
                TopFade(safeTop: safeTop)
                    .opacity(motion.gallery == nil ? background : 0)
                StoryScroll(story: story, screen: screen, safeTop: safeTop, safeBottom: safeBottom)
                    .offset(x: dx)
                StoryWindow(story: story, screen: screen)
                    .offset(x: dx)
                IncomingSides(screen: screen)
                IncomingCard(screen: screen)
                GalleryLayer(screen: screen, safeTop: safeTop)
            }
            .frame(width: screen.width, height: screen.height, alignment: .topLeading)
            // Here, over both the text and gallery mode, so a pinch that opens gallery mode goes on zooming.
            .gesture(StoryPinch(began: { motion.pinchBegan() },
                                changed: { scale in motion.pinchChanged(scale) },
                                ended: { motion.pinchEnded() }))
            // Fading away over the edition after a sideways swipe, the layer fades as one picture. Without the
            // group each part faded on its own: halfway, the story's dark layers showed through the incoming
            // card, greying it, and the last story's photo through the incoming one, a blink (the owner,
            // Dec. 6, 2026). The edition under it already shows the same photo and card.
            .compositingGroup()
            .opacity(handoff ? 0 : 1)
            .animation(.easeInOut(duration: Motion.handoffSeconds), value: handoff)
            .allowsHitTesting(!handoff)
        }
    }
}

/// The story's photos on black: the one behind the passage being read, crossfading as the reader moves on
/// (1.2 seconds), and fading to black past The Rabbit Hole. The lead photo holds the pose it had on the
/// edition, so opening the story doesn't move it.
private struct StoryBackground: View {
    @Environment(EditionMotion.self) private var motion
    let story: Story
    let screen: ScreenSize

    var body: some View {
        let shown: Int = motion.gallery ?? motion.storyPhoto
        let lead: Motion.Pose = motion.leadPose ?? .still
        let zoom: Double = motion.galleryZoom
        let pan: CGSize = motion.galleryPan
        let leadShare: Double = motion.leadPhotoShare
        ZStack {
            Color.black
            ZStack {
                ForEach(story.imgs.indices, id: \.self) { k in
                    let zoomed: Bool = motion.gallery == k
                    // Gallery mode: zoomed about the middle of the screen, then moved, inside the photo's view, so
                    // zooming out shows the whole photo.
                    PhotoView(photo: story.imgs[k], screen: screen, pose: k == 0 ? lead : .still,
                              zoom: zoomed ? zoom : 1, pan: zoomed ? pan : .zero, gallery: zoomed,
                              storyShare: k == 0 ? leadShare : 1,
                              front: story.imgs.indices.contains(shown) ? story.imgs[shown] : nil)
                        .opacity(k == shown ? 1 : 0)
                        .animation(.easeInOut(duration: 1.2), value: shown)
                }
            }
            .opacity(motion.storyPhotoAlpha)
        }
        .frame(width: screen.width, height: screen.height)
        .id(story.id)
        .allowsHitTesting(false)
    }
}

/// Swiping sideways: the other story's photo, framed and posed as it will be on the edition, fading in.
private struct IncomingPhoto: View {
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize

    var body: some View {
        if let sw = motion.swipe, let s = sw.story {
            let progress: Double = min(1, abs(sw.dx) / screen.width)
            PhotoView(photo: s.imgs.first, screen: screen, pose: sw.pose ?? .still)
                .opacity(progress)
                .id("incoming-\(s.id)")
                .allowsHitTesting(false)
        }
    }
}

/// Swiping sideways: the other story's edition card arcing in from the side to the middle of the edition.
private struct IncomingCard: View {
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize

    var body: some View {
        if let sw = motion.swipe, let s = sw.story, let i = sw.to {
            let progress: Double = min(1, abs(sw.dx) / screen.width)
            let pose = Motion.cardPose(sw.dir * Motion.incomingCardSteps(progress), on: screen)
            EditionCardFace(story: s, index: i)
                .scaleEffect(pose.scale)
                .opacity(pose.opacity)
                .position(x: pose.x, y: pose.y)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// Swiping sideways: the stories either side of the incoming one, waiting small at the screen's edges where the
/// edition will have them, there as soon as the swipe starts (the owner, Dec. 6, 2026: before, they only came
/// once the story had faded away over the edition). Over the story's column, under the incoming card.
private struct IncomingSides: View {
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize

    var body: some View {
        if let sw = motion.swipe, sw.story != nil, let t = sw.to {
            let progress: Double = min(1, abs(sw.dx) / screen.width)
            let shown: Double = min(1, progress / Motion.sidesInAt)
            let n: Int = motion.count
            ForEach([t - 1, t + 1].filter { $0 >= 0 && $0 <= n }, id: \.self) { i in
                let pose = Motion.cardPose(Double(i - t), on: screen)
                Group {
                    if i < n {
                        EditionCardFace(story: motion.stories[i], index: i)
                    } else {
                        EndCardFace()
                    }
                }
                .scaleEffect(pose.scale)
                .opacity(pose.opacity * shown)
                .position(x: pose.x, y: pose.y)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}

/// The top of the screen darkens over a story's photo, under the clock. It's behind the cards, which stay in
/// front of it (the owner, Dec. 5, 2026).
private struct TopFade: View {
    let safeTop: Double

    var body: some View {
        LinearGradient(stops: [.init(color: .black.opacity(0.85), location: 0),
                               .init(color: .black.opacity(0.55), location: 0.45),
                               .init(color: .clear, location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: safeTop + 56)
            .frame(maxWidth: .infinity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Where the story's column is scrolled, and how tall it is.
private struct ScrollMetrics: Equatable {
    var y: Double
    var height: Double
}

/// The story's column, scrolling. It's laid out below the clock, so SwiftUI puts no room of its own above it,
/// and draws over the top of the screen (scrollClipDisabled), so a point in it is where the motion expects
/// (see `EditionMotion.colTop`). Hidden until the story has opened.
private struct StoryScroll: View {
    @Environment(EditionMotion.self) private var motion
    let story: Story
    let screen: ScreenSize
    let safeTop: Double
    let safeBottom: Double

    var body: some View {
        @Bindable var motion = motion
        let open = motion.phase == .open
        // In gallery mode the text is gone and the photo takes the touches.
        let reading = open && motion.gallery == nil
        let held = motion.resting || motion.swiping || motion.gallery != nil
        ScrollView {
            StoryColumn(story: story, screen: screen, leadSpace: motion.leadSpace)
                .equatable()
        }
        .scrollPosition($motion.position)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .scrollDisabled(held)
        .onScrollGeometryChange(for: ScrollMetrics.self) { geo in
            ScrollMetrics(y: Double(geo.contentOffset.y + geo.contentInsets.top),
                          height: Double(geo.contentSize.height))
        } action: { _, now in
            motion.scrolled(now.y, contentHeight: now.height)
        }
        .onScrollPhaseChange { _, phase in
            if phase == .idle { motion.scrollStopped() }
            if phase == .interacting { motion.touchedStory() }
        }
        .gesture(SidewaysPan(changed: { tx in motion.storyPanChanged(tx) },
                             ended: { vx in motion.storyPanEnded(velocity: vx) }))
        .padding(.top, safeTop)
        .padding(.bottom, safeBottom)
        .frame(width: screen.width, height: screen.height)
        .opacity(reading ? 1 : 0)
        .allowsHitTesting(reading)
        .accessibilityHidden(!reading)
        .id(story.id)
    }
}

/// The card stretching between the edition and the story (the mockup's window): at 0 exactly the edition
/// card, at 1 exactly the story's first card. Its top rises, it widens and its bottom runs down; inside, the
/// story's first card is drawn at full width, scaled to the window's width and pinned to its top, fading in
/// over the edition card's face in the first part of the stretch.
private struct StoryWindow: View {
    @Environment(EditionMotion.self) private var motion
    let story: Story
    let screen: ScreenSize

    var body: some View {
        if let w = motion.window {
            let full: Double = screen.width - 2 * Motion.storySide
            let scale: Double = w.width / full
            ZStack(alignment: .topLeading) {
                let cards: [TextCard] = StoryColumn.cards(story)
                StoryCard(story: story, paragraphs: cards.first?.paragraphs ?? [], ends: cards.count == 1 ? story : nil)
                    .equatable()
                    .frame(width: full)
                    .fixedSize(horizontal: false, vertical: true)
                    .scaleEffect(scale, anchor: .topLeading)
                    .opacity(w.storyAlpha)
                EditionCardFace(story: story, index: motion.storyIndex ?? motion.idx)
                    .opacity(1 - w.storyAlpha)
            }
            .frame(width: w.width, height: w.height, alignment: .topLeading)
            .background(Theme.paper)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .shadow(color: .black.opacity(0.3), radius: 20, y: 18)
            .offset(x: w.x, y: w.y)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// Gallery mode: over the photo, one finger moves it (two zoom it: `StoryPinch`, on the whole story); a small X
/// in the top corner, or a tap on the photo (the owner, Dec. 10, 2026), brings the story's text back. The
/// photo's caption stays where it holds in the story, at the bottom of the screen, whatever the photo does
/// behind it (the owner, Dec. 6, 2026, feedback #40). The photo itself is drawn by StoryBackground, with
/// `galleryZoom` and `galleryPan`.
private struct GalleryLayer: View {
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize
    let safeTop: Double
    @State private var basePan: CGSize = .zero
    /// How far the finger had moved while a pinch was on: a pinch zooms, it doesn't move the photo.
    @State private var skipped: CGSize = .zero
    /// When this touch began, and whether a pinch came during it: a quick touch that hardly moved, with no
    /// pinch, is a tap, and closes gallery mode (`Motion.closesGallery`).
    @State private var touchedAt: Date?
    @State private var pinched = false

    var body: some View {
        if let k = motion.gallery {
            ZStack(alignment: .topTrailing) {
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(move)
                    .accessibilityHidden(true)
                if let s = motion.story, s.imgs.indices.contains(k), !s.imgs[k].captionLine.isEmpty {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        CaptionCard(text: s.imgs[k].captionLine)
                    }
                    .padding(.horizontal, Theme.sideMargin)
                    .padding(.bottom, Motion.captionStopAbove)
                    .frame(width: screen.width, height: screen.height)
                    .allowsHitTesting(false)
                }
                Button {
                    motion.closeGallery()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(Color.black.opacity(0.55), in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close the photo")
                .padding(.top, safeTop + 6)
                .padding(.trailing, 10)
            }
            .frame(width: screen.width, height: screen.height)
            .transition(.opacity)
            .onAppear {
                basePan = motion.galleryPan
                touchedAt = nil
                pinched = false
            }
            .onChange(of: motion.pinching) {
                basePan = motion.galleryPan
            }
        }
    }

    private var move: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if touchedAt == nil { touchedAt = value.time }
                if motion.pinching {
                    pinched = true
                    skipped = value.translation
                    return
                }
                let x: Double = Double(basePan.width + value.translation.width - skipped.width)
                let y: Double = Double(basePan.height + value.translation.height - skipped.height)
                motion.galleryPan = CGSize(width: x, height: y)
            }
            .onEnded { value in
                let seconds: Double = value.time.timeIntervalSince(touchedAt ?? value.time)
                let tap: Bool = Motion.closesGallery(dx: Double(value.translation.width),
                                                     dy: Double(value.translation.height),
                                                     seconds: seconds, pinched: pinched || motion.pinching)
                touchedAt = nil
                pinched = false
                skipped = .zero
                if tap {
                    motion.closeGallery()
                    return
                }
                motion.settleGallery()
                basePan = motion.galleryPan
            }
    }
}

/// Two fingers on a story, alongside its scrolling and gallery mode's moves: the pinch's scale from 1.
struct StoryPinch: UIGestureRecognizerRepresentable {
    let began: () -> Void
    let changed: (Double) -> Void
    let ended: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPinchGestureRecognizer {
        let pinch = UIPinchGestureRecognizer()
        pinch.delegate = context.coordinator
        // A pinch away from a photo's stop does nothing, and mustn't stop what else the fingers do.
        pinch.cancelsTouchesInView = false
        return pinch
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPinchGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began:
            began()
            changed(Double(recognizer.scale))
        case .changed:
            changed(Double(recognizer.scale))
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

/// A sideways pan in a story, alongside the column's own scrolling: it starts only when the finger moves
/// more across than up or down (1.2 times), as the mockup's axis lock.
struct SidewaysPan: UIGestureRecognizerRepresentable {
    let changed: (Double) -> Void
    let ended: (Double) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        pan.maximumNumberOfTouches = 1
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            changed(Double(recognizer.translation(in: recognizer.view).x))
        case .ended, .cancelled, .failed:
            ended(Double(recognizer.velocity(in: recognizer.view).x))
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y) * Motion.axisLock
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
