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
                StoryBackground(story: story, screen: screen)
                    .opacity(background)
                IncomingPhoto(screen: screen)
                StoryScroll(story: story, screen: screen, safeTop: safeTop, safeBottom: safeBottom)
                    .offset(x: dx)
                StoryWindow(story: story, screen: screen)
                    .offset(x: dx)
                IncomingCard(screen: screen)
                TopFade(safeTop: safeTop)
                    .opacity(background)
            }
            .frame(width: screen.width, height: screen.height, alignment: .topLeading)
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
        let shown = motion.storyPhoto
        let lead: Motion.Pose = motion.leadPose ?? .still
        ZStack {
            Color.black
            ZStack {
                ForEach(story.imgs.indices, id: \.self) { k in
                    PhotoView(photo: story.imgs[k], screen: screen, pose: k == 0 ? lead : .still)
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

/// The top of the screen darkens over a story, so text passing under the clock fades out rather than running
/// into it.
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
        ScrollView {
            StoryColumn(story: story, screen: screen, leadSpace: motion.leadSpace)
                .equatable()
        }
        .scrollPosition($motion.position)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .scrollDisabled(motion.resting || motion.swiping)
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
        .opacity(open ? 1 : 0)
        .allowsHitTesting(open)
        .accessibilityHidden(!open)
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
                StoryCard(story: story, paragraphs: StoryColumn.passages(story).first ?? [])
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
            return abs(v.x) > abs(v.y) * 1.2
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
