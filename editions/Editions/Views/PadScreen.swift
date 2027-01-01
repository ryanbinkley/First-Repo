import EditionsCore
import SwiftUI

/// The iPad in landscape (`PadLayout`), from the owner's working mockup (Dec. 13, 2026: the deck on the right
/// and the two-card story). The edition: the story's photo fills the screen, its subject kept left of the deck;
/// the cards stand upright down the right side. Drag them up or down (or tap the card above or below) to move
/// through the edition. Tap the card in front, or swipe it left, to read: it flies to the left, folding up and
/// unfolding on the way as The Rabbit Hole does on the phone (the owner, Dec. 15), and lands grown into
/// the story's details (section, headline, byline, when it was published, Save and Clip, the author, Down the
/// Rabbit Hole) while the story card rises on the right with the subhead and opening, and the photo behind moves
/// to fill the screen, its subject in the window, where its break comes (feedback #120). As the story scrolls,
/// each photo shows in its break, its caption held just under the window until the next card covers it ("the
/// caption should be sticky when it hits the right spot", the owner, Dec. 13). Pull down at the top, tap outside
/// the cards, or swipe sideways anywhere (feedback #121), to go back; scroll on past the
/// end and the next story in the edition comes up from below (the owner, Dec. 14). Swipe the details card down
/// or up for the story before or after (the owner, Dec. 14): their edition cards stand behind it, and the one
/// swiped to rises into its place. A trackpad's two-finger swipes and the arrow keys do what a finger does
/// (`PadInput.swift`).
///
/// The rest is the phone's: the store, the masthead, the edition and end cards, the settings, onboarding and
/// feedback. In portrait and in Split View the phone's layout is used (`PadLayout.fits`).
struct PadScreen: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize
    let safeTop: Double

    /// Where a finger has dragged the deck (points; up is negative).
    @State private var dragY: Double = 0
    @State private var dragging = false
    @State private var lastDrag = Date.distantPast
    @GestureState private var touching = false
    /// The story open, and where its open and close have got to.
    @State private var reading: PadReading?
    @State private var flown = false
    @State private var shown = false
    @State private var fading = false
    @State private var closing = false
    /// The story is changing to the one before or after it: black behind while one slides into the other.
    @State private var turning = false
    /// Which way the story on the right goes as it changes: 1 to the next (it slides up and away and the next
    /// comes up from below, as if scrolled on), -1 to the one before (down, the one before coming from above),
    /// 0 when it isn't changing.
    @State private var turnWay = 0
    /// Each press of the up or down arrow key in a story, to scroll it (`PadKeys`).
    @State private var keyScroll = PadKeyScroll()
    /// A photo open in gallery mode, over the story (feedback #113).
    @State private var gallery: PadGalleryOpen?
    /// The details card flowing off the screen as the story changes, and the next one's unfolding in its place
    /// after a moment (the owner, Dec. 16, 2026).
    @State private var turnMotion: PadTurn?
    /// The details card has landed on the left, over the weather card, which is then left out until the card
    /// starts back (`PadWeatherCard`).
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pad = PadLayout(screen: screen)
        ZStack(alignment: .topLeading) {
            PadEditionPhotos(pad: pad, position: Double(store.page) - dragY / pad.deckStep)
            PadShades(screen: screen, safeTop: safeTop)
            Masthead(screen: ScreenSize(width: pad.deckLeft, height: screen.height), safeTop: safeTop)
            PadDeck(pad: pad, dragY: dragY, dragging: dragging, held: heldCard,
                    open: { i in open(i) }, go: { i in go(to: i) })
            if let reading {
                if turning {
                    Color.black
                        .allowsHitTesting(false)
                }
                PadStoryLayer(pad: pad, reading: reading, shown: shown, fading: fading, keyScroll: keyScroll,
                              appeared: { appeared() },
                              close: { close(fade: false) },
                              readOn: { readOn() },
                              openGallery: { k, caption in openGallery(reading.story, photo: k, caption: caption) })
                    .id(reading.story.id)
                    .transition(storyTransition)
                    .allowsHitTesting(gallery == nil)
                PadInfoStack(pad: pad, reading: reading, flown: flown, fading: fading, turnMotion: turnMotion,
                             closing: closing, turnable: !closing && !turning,
                             turn: { step in turn(step) },
                             detour: { s in detour(to: s) })
                    .allowsHitTesting(gallery == nil)
                    .zIndex(2)
                if let gallery {
                    PadGalleryLayer(pad: pad, safeTop: safeTop, open: gallery, close: { closeGallery() })
                        .transition(.opacity)
                        .zIndex(10)
                }
            }
            // Today's weather, on the left where the details card goes (the owner, Dec. 16, 2026). Over the
            // story's backdrop, which covers the screen as soon as a story opens, and under the details card, so
            // it's the card that covers it as it lands. Once it has, the weather is left out (VoiceOver and the UI
            // test still found it under the card), and it's back as the card starts for the deck.
            if reading == nil || !landed {
                PadWeatherCard(pad: pad)
                    .padding(.leading, pad.infoCard.x)
                    .padding(.bottom, pad.screen.height - pad.infoCard.maxY)
                    .frame(width: screen.width, height: screen.height, alignment: .bottomLeading)
                    // At once, for a turn before the card has landed: the card leaving uncovers its bottom first.
                    .opacity(turning ? 0 : 1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(reading != nil)
                    .transition(.identity)
                    .zIndex(1)
            }
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .simultaneousGesture(deckDrag(pad), including: reading == nil ? GestureMask.all : GestureMask.subviews)
        // In a story, a swipe sideways anywhere goes back to the edition (feedback #121), with two fingers on a
        // trackpad too.
        .simultaneousGesture(storySwipe(pad), including: reading != nil ? GestureMask.all : GestureMask.subviews)
        .gesture(PadTrackpadSideways(enabled: reading != nil && gallery == nil,
                                     swiped: { t, v in swipedSideways(t, velocity: v, start: nil, pad: pad) }))
        // Two fingers on a trackpad move the deck as a finger does (the owner, Dec. 14, 2026: "many people use
        // trackpads ... swiping up on the pad moves upwards in edition mode"). In a story, its scroll views
        // take them.
        .gesture(PadTrackpadScroll(enabled: reading == nil && !store.onboardingOpen,
                                   moved: { t in deckMoved(t) },
                                   ended: { t, v in deckLetGo(t, velocity: v, pad: pad) },
                                   cancelled: { settleDeck() }))
        // And the arrow keys on a keyboard.
        .background {
            if !store.onboardingOpen && !store.settingsOpen && !motion.noteOpen {
                PadKeys(reading: reading != nil,
                        next: { go(to: store.page + 1, keyed: true) },
                        previous: { go(to: store.page - 1, keyed: true) },
                        open: { open(store.page, tapped: false) },
                        scroll: { way in
                            // In gallery mode the story stays where it is.
                            if gallery == nil { keyScroll = PadKeyScroll(presses: keyScroll.presses + 1, way: way) }
                        },
                        // Escape (or →) closes gallery mode first, then the story.
                        close: { if gallery != nil { closeGallery() } else { close(fade: false) } })
            }
        }
        .onChange(of: touching) { _, now in
            // A drag the system cancelled never ends: the deck settles back (after onEnded, had it come).
            if !now {
                DispatchQueue.main.async { settleDeck() }
            }
        }
        .onChange(of: store.edition) {
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                show(nil)
                gallery = nil
                turnMotion = nil
                landed = false
                flown = false
                shown = false
                dragY = 0
            }
        }
        // Picking up in a story where the reader was, on their other device or before the app closed
        // (docs/device-sync.md): once the deck has settled at its card, the story opens and scrolls there.
        .onChange(of: store.resume, initial: true) { _, r in
            guard let r else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                guard store.resume == r else { return }
                store.resumed()
                guard reading == nil, store.stories.indices.contains(store.page),
                      store.stories[store.page].id == r.story else { return }
                open(store.page, tapped: false, top: r.top > 0.01 ? min(r.top, 0.95) : nil)
            }
        }
    }

    /// The story open, or none: the one place it's set, so the story's layers and a feedback note know which it is
    /// at once (`EditionMotion.padStoryID`, `padReading`), even while the one before slides away.
    private func show(_ r: PadReading?) {
        reading = r
        motion.padStoryID = r?.story.id
        if let r {
            if motion.padReading?.story.id != r.story.id {
                motion.padReading = EditionMotion.PadOpen(story: r.story, photo: 0)
            }
        } else {
            motion.padReading = nil
            motion.padVideoPlaying = false
        }
    }

    /// In a story: a swipe sideways, either way, anywhere on the screen (feedback #121).
    private func storySwipe(_ pad: PadLayout) -> some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                swipedSideways(value.translation, velocity: value.velocity, start: value.startLocation, pad: pad)
            }
    }

    /// Swiped sideways in a story (a finger, or two on a trackpad): back to the edition, the details card flying
    /// back into the deck. Not in gallery mode, nor across a video playing in the window (its controls'), nor
    /// while the story is changing or closing.
    private func swipedSideways(_ t: CGSize, velocity v: CGSize, start: CGPoint?, pad: PadLayout) {
        guard reading != nil, gallery == nil, !closing, !turning, flown else { return }
        if motion.padVideoPlaying, let p = start {
            let w: PadRect = pad.window
            if Double(p.x) >= w.x && Double(p.x) <= w.x + w.width && Double(p.y) >= w.y
                && Double(p.y) <= w.y + w.height { return }
        }
        guard pad.swipesBack(dx: Double(t.width), dy: Double(t.height), vx: Double(v.width)) else { return }
        close(fade: false)
    }

    /// The card in front is the one flying while its story is open: hidden in the deck until it lands back.
    private var heldCard: Int? {
        guard let reading, let i = reading.index, !fading else { return nil }
        return i
    }

    // MARK: The deck

    private func deckDrag(_ pad: PadLayout) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($touching) { _, state, _ in
                state = true
            }
            .onChanged { value in
                deckMoved(value.translation)
            }
            .onEnded { value in
                deckLetGo(value.translation, velocity: value.velocity, pad: pad)
            }
    }

    /// A finger, or two on a trackpad, has moved the deck this far.
    private func deckMoved(_ t: CGSize) {
        guard reading == nil else { return }
        dragging = true
        let dy = Double(t.height)
        let dx = Double(t.width)
        // Sideways (a swipe left opens the card in front): the deck holds still.
        if abs(dx) > abs(dy) * 1.2 {
            dragY = 0
            return
        }
        dragY = PadLayout.rubberBand(dy, atStart: store.page == 0, atEnd: store.page >= store.stories.count)
    }

    /// Let go: on to the card the drag or flick reached, or, swiped left, the story in front opens.
    private func deckLetGo(_ t: CGSize, velocity v: CGSize, pad: PadLayout) {
        guard reading == nil else { return }
        dragging = false
        let dy = Double(t.height)
        let dx = Double(t.width)
        if dx < -90 * pad.k && abs(dx) > abs(dy) * 1.2 {
            dragY = 0
            open(store.page, tapped: false)
            lastDrag = Date()
            return
        }
        lastDrag = Date()
        let step = pad.step(drag: dy, velocity: Double(v.height))
        let to = min(store.stories.count, max(0, store.page + step))
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
            if to != store.page { store.turn(to: to) }
            dragY = 0
        }
    }

    /// A drag that won't end (the system took it): the deck settles back.
    private func settleDeck() {
        guard dragging else { return }
        dragging = false
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { dragY = 0 }
    }

    /// A tap on a card above or below the one in front, or (`keyed`) the down or up arrow key.
    private func go(to i: Int, keyed: Bool = false) {
        guard reading == nil, !dragging else { return }
        guard keyed || Date().timeIntervalSince(lastDrag) > 0.35 else { return }
        let to: Int = min(store.stories.count, max(0, i))
        guard to != store.page else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
            store.turn(to: to)
        }
    }

    // MARK: Opening and closing

    /// Opens the story `i` in the edition: a tap on the card in front (not one ending a drag), or a swipe left.
    /// `top`: picking up in it where the reader was, this far into its text.
    private func open(_ i: Int, tapped: Bool = true, top: Double? = nil) {
        guard reading == nil, !dragging, store.stories.indices.contains(i) else { return }
        if tapped && Date().timeIntervalSince(lastDrag) < 0.35 { return }
        flown = false
        shown = false
        fading = false
        closing = false
        landed = false
        show(PadReading(story: store.stories[i], index: i, top: top))
    }

    /// The story's layer is on screen, its details card where the card in front is: it flies to the left as the
    /// story card rises on the right.
    private func appeared() {
        // Even, so folding and unfolding each take half the flight (`PadFlightFold`).
        withAnimation(.easeInOut(duration: 0.75)) {
            flown = true
        } completion: {
            if reading != nil && !closing { landed = true }
        }
        withAnimation(.easeOut(duration: 0.5).delay(0.2)) {
            shown = true
        }
    }

    /// Back to the edition: the details card flies back into the deck (or, with `fade`, or for a story from
    /// The Rabbit Hole, everything fades), then `then`.
    private func close(fade: Bool, then: (() -> Void)? = nil) {
        guard let r = reading, !closing else { return }
        closing = true
        gallery = nil
        turnMotion = nil
        // The weather back under the details card, for it to uncover as it flies back.
        landed = false
        store.leaveStory()
        let back: Bool = !fade && r.index == store.page
        // Flying back into the deck (flat: once it has unfolded it stays unfolded, the owner, Dec. 16, 2026), its
        // details becoming the edition card as it shrinks: a little longer than fading out.
        let time: Double = back ? 0.6 : 0.42
        withAnimation(.easeInOut(duration: time)) {
            shown = false
            if back {
                flown = false
            } else {
                fading = true
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + time + 0.03) {
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                show(nil)
                flown = false
                fading = false
                closing = false
            }
            then?()
        }
    }

    /// Past the story's end: right into the next story in the edition, the one read sliding up and away as the
    /// next comes up from below, as if scrolled on (the owner, Dec. 14, 2026: "it should smoothly go right into
    /// the next story"). Past the last, back to the edition at its end card.
    private func readOn() {
        guard let r = reading, let i = r.index else { return }
        if store.stories.indices.contains(i + 1) {
            turn(1)
            return
        }
        close(fade: true) {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
                store.turn(to: min(store.stories.count, store.page + 1))
            }
        }
    }

    /// The story `step` before or after this one in the edition: swiped on the details card, a tap on the card
    /// above or below it, or read on past the end. The details card flows off the screen (up for the next, down
    /// for the one before) as the story on the right slides away and that one slides in after it; a moment
    /// later that story's details card unfolds in its place (`PadTurn`). The edition turns to it, so it's that
    /// card that flies back into the deck.
    private func turn(_ step: Int) {
        guard let r = reading, let i = r.index, flown, !closing, !turning else { return }
        let j: Int = i + step
        guard store.stories.indices.contains(j) else { return }
        store.leaveStory()
        turning = true
        // The way first, drawn on its own: the story leaving goes with the transition it was last drawn with.
        turnWay = step > 0 ? 1 : -1
        // And the details card's picture over it, where it is, ready to go (not with Reduce Motion: the next
        // story's card grows into its place from behind).
        let moves: Bool = !reduceMotion
        if moves {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                turnMotion = PadTurn(from: r.story, to: store.stories[j], way: turnWay, t: 0)
            }
        }
        DispatchQueue.main.async {
            guard reading?.story.id == r.story.id, !closing else {
                turning = false
                turnWay = 0
                turnMotion = nil
                return
            }
            // No bounce: the two stories slide together, with nothing showing between them.
            withAnimation(.spring(response: 0.55, dampingFraction: 1)) {
                show(PadReading(story: store.stories[j], index: j))
                store.turn(to: j)
            }
            // The details card flows up off the screen (down, for the story before); after a moment the next
            // one's unfolds in its place. Each part eases on its own (`PadLayout.turnPose`).
            if moves {
                withAnimation(.linear(duration: PadTurn.seconds)) {
                    turnMotion?.t = 1
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + (moves ? PadTurn.seconds + 0.02 : 0.75)) {
                turning = false
                turnWay = 0
                // The details card itself in place of its picture, at once, unfolded; the one that left comes
                // out behind it, in the stack.
                withAnimation(.easeOut(duration: 0.25)) {
                    turnMotion = nil
                }
            }
        }
    }

    /// How the story on the right comes and goes: it fades as it opens from the edition, and slides as it
    /// changes to the next story or the one before.
    private var storyTransition: AnyTransition {
        if turnWay == 0 { return .opacity }
        let next: Bool = turnWay > 0
        return .asymmetric(insertion: .move(edge: next ? .bottom : .top),
                           removal: .move(edge: next ? .top : .bottom))
    }

    /// A tap on a photo's break: the photo in gallery mode, over the story (feedback #113), its caption staying
    /// where it was on the screen (feedback #139).
    private func openGallery(_ story: Story, photo k: Int, caption: CGRect? = nil) {
        guard gallery == nil, !closing, !turning, reading?.story.id == story.id,
              story.imgs.indices.contains(k) else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            gallery = PadGalleryOpen(story: story, photo: k, caption: caption)
        }
    }

    /// A tap on the photo, its X or Escape: back to the story, where it was.
    private func closeGallery() {
        guard gallery != nil else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            gallery = nil
        }
    }

    /// A story from Down the Rabbit Hole, read in place of the one open.
    private func detour(to story: Story) {
        guard reading != nil, !closing else { return }
        store.leaveStory()
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            show(PadReading(story: story, index: nil))
            flown = true
            shown = true
            landed = true
        }
    }
}

/// The story open on the iPad: its place in the edition, or nil for one from Down the Rabbit Hole.
struct PadReading: Equatable {
    var story: Story
    var index: Int?
    /// Picking up in the story where the reader was: how far into its text to scroll (docs/device-sync.md).
    var top: Double? = nil
}

/// The story changing on the iPad (the owner, Dec. 16, 2026: "when you swipe up on the sidecar, it should flow
/// up off the screen and there should be a little gap before the next card appears. It should unfold, and then
/// stay unfolded. Once something is unfolded it stays unfolded."): the details card of the story `from` flows
/// off the screen, flat, up for the next story and down for the one before; for a moment no card is there; then
/// the details of `to` unfold in its place from a folded square, and stay flat. `t` goes from 0 to 1
/// (`PadLayout.turnPose`). Before (feedback #114) the card folded away as the next unfolded.
struct PadTurn: Equatable {
    var from: Story
    var to: Story
    /// 1 to the next story, -1 to the one before.
    var way: Int
    var t: Double

    static var seconds: Double { PadLayout.turnSeconds }
}

// MARK: - The edition

/// The edition's photo behind the deck, and while the deck is dragged, the next story's fading in over it.
/// `position`: the story in front, and how far the deck has been dragged toward the next.
private struct PadEditionPhotos: View {
    @Environment(EditionStore.self) private var store
    let pad: PadLayout
    let position: Double

    var body: some View {
        let base = Int(position.rounded(.down))
        let frac: Double = position - Double(base)
        ZStack(alignment: .topLeading) {
            Color(hex: 0x0B0B0B)
            ForEach([base, base + 1], id: \.self) { i in
                PadPhoto(photo: photo(i), box: pad.screen, open: pad.editionOpen, front: frac == 0 ? photo(base) : nil)
                    .opacity(i == base ? 1 : frac)
                    .transition(.opacity)
            }
        }
        .frame(width: pad.screen.width, height: pad.screen.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    private func photo(_ i: Int) -> Photo? {
        let stories = store.stories
        if stories.indices.contains(i) { return stories[i].imgs.first }
        if i == stories.count { return store.padEndPhoto(on: pad.screen) }
        return nil
    }
}

/// Darker under the masthead, as on the phone.
private struct PadShades: View {
    let screen: ScreenSize
    let safeTop: Double

    var body: some View {
        LinearGradient(colors: [.black.opacity(0.6), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
            .frame(width: screen.width, height: safeTop + 170)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The deck: the card in front full size, two above and two below it, smaller and fainter, then the end card
/// (and a third each way, coming in as the deck is dragged). The phone's cards, drawn at `PadLayout.cardScale`.
private struct PadDeck: View {
    @Environment(EditionStore.self) private var store
    let pad: PadLayout
    let dragY: Double
    let dragging: Bool
    let held: Int?
    let open: (Int) -> Void
    let go: (Int) -> Void

    var body: some View {
        let idx: Int = store.page
        let n: Int = store.stories.count
        let lo: Int = max(0, idx - 3)
        let hi: Int = max(lo, min(n, idx + 3))
        ZStack(alignment: .topLeading) {
            ForEach(lo...hi, id: \.self) { i in
                slot(i, idx: idx, n: n)
            }
        }
        .frame(width: pad.screen.width, height: pad.screen.height, alignment: .topLeading)
    }

    @ViewBuilder
    private func slot(_ i: Int, idx: Int, n: Int) -> some View {
        let rel: Double = Double(i - idx) + dragY / pad.deckStep
        let pose = pad.cardPose(rel)
        let front: Bool = i == idx
        let live: Bool = front && !dragging && held == nil
        face(i, n: n, live: live)
            .scaleEffect(pad.cardScale * pose.scale)
            .opacity(held == i ? 0 : pose.opacity)
            .position(x: pad.deckX, y: pose.y)
            .zIndex(pose.z)
    }

    @ViewBuilder
    private func face(_ i: Int, n: Int, live: Bool) -> some View {
        let side: Int = i - store.page
        if side == 0 {
            if i < n {
                EditionCardFace(story: store.stories[i], index: i, live: live)
                    .contentShape(Rectangle())
                    .onTapGesture { open(i) }
                    .accessibilityAction(named: "Read the story") { open(i) }
            } else {
                EndCardFace(live: live)
            }
        } else {
            Group {
                if i < n {
                    EditionCardFace(story: store.stories[i], index: i)
                } else {
                    EndCardFace()
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if abs(side) <= 2 { go(i) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label(i, side: side, n: n))
            .accessibilityAddTraits(.isButton)
            .accessibilityHidden(abs(side) > 2 || store.onboardingOpen)
        }
    }

    private func label(_ i: Int, side: Int, n: Int) -> String {
        let way: String = side > 0 ? "Next" : "Previous"
        if i < n { return "\(way) story: \(store.stories[i].title)" }
        return "The end of the edition"
    }
}

// MARK: - The story

/// The story open: its photo blurred behind everything and framed in the window, and the story card scrolling
/// on the right. The details card on the left is `PadInfoStack`'s.
private struct PadStoryLayer: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    let pad: PadLayout
    let reading: PadReading
    let shown: Bool
    /// Closing with a fade, not flying back into the deck.
    let fading: Bool
    let keyScroll: PadKeyScroll
    let appeared: () -> Void
    let close: () -> Void
    let readOn: () -> Void
    /// A tap on photo `k`'s break: gallery mode, its caption where it was on the screen (if it showed).
    let openGallery: (Int, CGRect?) -> Void

    @State private var photo = 0
    @State private var gaps = PadGaps()
    @State private var done = false
    /// Where the story's first card starts, once the column says, and whether the lead photo is still in the open
    /// space above it (until the column scrolls, it is, unless the story picks up further down).
    @State private var start: Double?
    @State private var atStart: Bool?

    var body: some View {
        let story: Story = reading.story
        ZStack(alignment: .topLeading) {
            PadBackdrop(pad: pad, story: story, photo: photo, opening: opening, shown: shown,
                        onEdition: !fading && reading.index != nil && reading.index == store.page, close: close)
            // A story from Down the Rabbit Hole ends back on the edition.
            PadColumn(story: story, pad: pad, nextTitle: nextTitle, readOn: reading.index == nil ? close : readOn,
                      resumeTop: reading.top, keyScroll: keyScroll, shown: photo,
                      starts: { y in start = y },
                      report: { k, mid in report(k, mid) },
                      scrolled: { s in scrolled(s, story: story) },
                      openGallery: openGallery)
                .frame(width: pad.columnWidth, height: pad.screen.height, alignment: .topLeading)
                .offset(x: pad.columnX, y: shown ? 0 : 80 * pad.k)
                .opacity(shown ? 1 : 0)
        }
        .frame(width: pad.screen.width, height: pad.screen.height, alignment: .topLeading)
        .onAppear { appeared() }
        .onChange(of: photo, initial: true) { _, k in
            // Not as it slides away while the story changes: the next one is the story open now.
            guard motion.padStoryID == story.id else { return }
            if story.imgs.indices.contains(k) {
                store.photoShown(story.imgs[k], story: story.id, place: "pad story")
            }
            // For a feedback note: the story open and the photo in the window.
            motion.padReading = EditionMotion.PadOpen(story: story, photo: k, opening: opening)
        }
        .onChange(of: opening) { _, now in
            guard motion.padStoryID == story.id else { return }
            motion.padReading?.opening = now
        }
    }

    /// The open space above the story card, while the lead photo is there: as the story opens, until the card has
    /// covered it (feedback #166). Then the photo is in its break's window.
    private var opening: PadRect? {
        guard atStart ?? (reading.top == nil) else { return nil }
        return pad.opening(start: start ?? pad.storyStart(cardTop: nil))
    }

    /// The headline of the story after this one in the edition, for the card at the end.
    private var nextTitle: String {
        let stories = store.stories
        guard let i = reading.index else { return "Back to the edition" }
        guard stories.indices.contains(i + 1) else { return "You’re caught up" }
        return stories[i + 1].title
    }

    /// A photo's break has moved on the screen: the photo behind the story is the last one whose break is up, or about to be.
    private func report(_ k: Int, _ mid: Double) {
        gaps.mids[k] = mid
        let keys: [Int] = gaps.mids.keys.sorted()
        let mids: [Double] = keys.map { gaps.mids[$0] ?? 0 }
        let i: Int = pad.photoIndex(gapMids: mids)
        let now: Int = keys.indices.contains(i) ? keys[i] : 0
        // For a feedback note, here too: when the photo picked changes twice in one frame, `onChange` can miss the
        // second change, and a note about the lead photo named the next one (feedback #158).
        if motion.padStoryID == reading.story.id {
            motion.padReading?.photo = now
        }
        if now != photo {
            withAnimation(.easeInOut(duration: 0.6)) { photo = now }
        }
    }

    private func scrolled(_ s: PadScroll, story: Story) {
        // Sliding away as the story changes, its column still scrolls: it doesn't count as reading it again.
        guard !done, motion.padStoryID == story.id else { return }
        let above: Bool = pad.showsOpening(cardTop: s.textTop - s.offset, breakMid: gaps.mids[0])
        if above != atStart { atStart = above }
        // As fractions of the text (from its first card to the end of its last), as on the phone, so a place in
        // it means the same on both (docs/device-sync.md).
        let length: Double = max(1, s.textEnd - s.textTop)
        store.look(story, top: (s.offset - s.textTop) / length, bottom: (s.offset + s.visible - s.textTop) / length)
        if s.offset < -pad.pullToClose {
            done = true
            close()
        } else if s.content > s.visible && s.offset + s.visible - s.content > pad.pushToNext && reading.index != nil {
            done = true
            readOn()
        }
    }

}

/// Where the photos' breaks are on the screen, by photo. Not watched: only the photo it picks is.
private final class PadGaps {
    var mids: [Int: Double] = [:]
}

/// How far the story is scrolled, as last seen, for the arrow keys. Not watched, so the column doesn't redraw
/// as it scrolls.
private final class PadScrolled {
    var now = PadScroll(offset: 0, content: 0, visible: 0)
}

/// How far the story is scrolled, how long it is and how much of it shows.
private struct PadScroll: Equatable {
    var offset: Double
    var content: Double
    var visible: Double
    /// Where the story's text starts and ends in the column (its first card's top, its last card's bottom).
    var textTop: Double = 0
    var textEnd: Double = 0
}

/// The story's photo behind everything, covering the screen, its subject in the middle of the window, the empty
/// space where its break comes, as on the phone (feedback #120, Dec. 16, 2026). It starts where the edition had
/// it, left of the deck, and moves there as the story opens, and back as it closes; a tap on it goes back to the
/// edition.
private struct PadBackdrop: View {
    let pad: PadLayout
    let story: Story
    let photo: Int
    /// Where the lead photo's subject goes while the story is opening: above its card. Nil: the window.
    let opening: PadRect?
    let shown: Bool
    /// Opening from the edition, or flying back into it: its lead photo is the edition's, so it's there from the
    /// start, over the same photo framed the same way, and stays as it moves.
    let onEdition: Bool
    let close: () -> Void

    var body: some View {
        let imgs: [Photo] = story.imgs
        let near: [Int] = imgs.indices.filter { abs($0 - photo) <= 1 }
        ZStack(alignment: .topLeading) {
            Color.black
            ForEach(near, id: \.self) { k in
                PadPhoto(photo: imgs[k], box: pad.screen, open: shown ? place(k) : pad.editionOpen, inStory: shown,
                         front: imgs.indices.contains(photo) ? imgs[photo] : nil)
                    .opacity(k == photo ? 1 : 0)
            }
        }
        .frame(width: pad.screen.width, height: pad.screen.height, alignment: .topLeading)
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture { close() }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Back to the edition")
        .opacity(shown || (onEdition && photo == 0) ? 1 : 0)
    }

    /// The open space photo `k`'s subject goes in: its break's window, or, for the lead photo as the story opens, the
    /// space above the story card.
    private func place(_ k: Int) -> PadRect { k == 0 ? opening ?? pad.window : pad.window }
}

/// The story card and the rest of the story on the right: its photos' breaks, each with its caption, and at the
/// end a card for the next story in the edition. It opens with the first card low, only its section and subhead
/// showing above the bottom of the screen, under the lead photo; scrolled, the card rises over the photo
/// (feedback #123).
private struct PadColumn: View {
    @Environment(EditionStore.self) private var store
    let story: Story
    let pad: PadLayout
    let nextTitle: String
    let readOn: () -> Void
    /// Picking up in the story where the reader was: how far into its text to scroll, once it's laid out.
    let resumeTop: Double?
    let keyScroll: PadKeyScroll
    /// The photo behind the story now.
    let shown: Int
    /// Where the first card starts, as measured.
    let starts: (Double) -> Void
    let report: (Int, Double) -> Void
    let scrolled: (PadScroll) -> Void
    let openGallery: (Int, CGRect?) -> Void

    /// Where the arrow keys scroll it to, and how far it's scrolled (not watched: only the keys read it).
    @State private var position = ScrollPosition(edge: .top)
    @State private var at = PadScrolled()
    /// The bottom of the story's last text card in the column, and whether it has scrolled to `resumeTop`.
    @State private var textEnd: Double?
    @State private var resumed = false
    private static let space = "pad-column"
    /// The first card's heading and the story's first paragraphs, measured out of sight at the card's width.
    @State private var sizes = PadCardSizes()
    /// How many paragraphs are measured: far more than cover the screen.
    private static let measured = 24

    var body: some View {
        // The first card takes paragraphs until it covers the screen, then the lead photo's break (feedback
        // #116, #118, #122); until they're measured, the feed's breaks, with the card covering the screen.
        let width: Double = pad.storyCardWidth
        let measuring: Bool = sizes.story == story.id && abs(sizes.width - width) < 0.5
        let fresh: Bool = measuring && sizes.head != nil
        let heights: [Double] = fresh ? Self.run(of: sizes.heights) : []
        let ready: Bool = fresh && !heights.isEmpty
        let cuts: [Int] = ready
            ? PadLayout.cardBreaks(story.breaks, paragraphs: story.paras.count, head: sizes.head ?? 0,
                                   heights: heights, gap: Double(Theme.paragraphGap), cover: pad.firstCardMinHeight)
            : story.breaks
        let passages: [[[Run]]] = StoryColumn.passages(story.paras, breaks: cuts)
        let video: Video? = (store.videos[story.id] ?? []).first { $0.url != nil }
        // A story with a video has the lead photo's break after its first card, where the video plays, even if
        // its text has no other.
        let breaks: Int = max(passages.count - 1, video == nil ? 0 : 1)
        // A stock image has no break: the text goes straight on in one card.
        let cards: [TextCard] = TextCard.cards(passages) { k in
            !(k == 0 && video != nil) && StoryColumn.stock(story, k)
        }
        // It opens with the first card low, only its section and subhead showing, the lead photo filling the
        // screen above it (feedback #123); a story without a photo starts at the top.
        let start: Double = story.imgs.isEmpty ? pad.columnTop : pad.storyStart(cardTop: measuring ? sizes.top : nil)
        ScrollView(.vertical) {
            VStack(spacing: 0) {
                startSpace(start)
                ForEach(cards.indices, id: \.self) { c in
                    let k: Int = cards[c].passages.upperBound
                    PadTextCard(story: c == 0 ? story : nil, paragraphs: cards[c].paragraphs, pad: pad,
                                minHeight: c == 0 && !ready ? pad.firstCardMinHeight : 0,
                                ends: c == cards.count - 1 ? story : nil)
                        .zIndex(1)
                    if k < breaks {
                        gap(k, video: k == 0 ? video : nil)
                    }
                }
                // The end of the text.
                Color.clear
                    .frame(height: 0)
                    .onGeometryChange(for: Double.self) { g in Double(g.frame(in: .named(Self.space)).minY) } action: { y in
                        textEnd = y
                    }
                nextCard
                    .padding(.top, 24 * pad.k)
                Color.clear.frame(height: 440 * pad.k)
            }
            .frame(width: pad.storyCardWidth)
            .frame(maxWidth: .infinity, alignment: .leading)
            .coordinateSpace(.named(Self.space))
            .environment(\.livePosts, true)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        .background(alignment: .topLeading) {
            measure
                .id("\(story.id) \(Int(width))")
        }
        .ignoresSafeArea()
        .onScrollGeometryChange(for: PadScroll.self) { g in
            PadScroll(offset: Double(g.contentOffset.y + g.contentInsets.top),
                      content: Double(g.contentSize.height),
                      visible: Double(g.containerSize.height))
        } action: { _, now in
            var s = now
            s.textTop = start
            s.textEnd = textEnd ?? now.content
            at.now = s
            scrolled(s)
            resume(ready: ready)
        }
        .onChange(of: keyScroll) { _, keys in
            keyed(keys.way)
        }
        .onChange(of: start, initial: true) { _, y in starts(y) }
        .onChange(of: textEnd) { resume(ready: ready) }
        .onChange(of: ready) { resume(ready: ready) }
        .task(id: story.id) { await store.fetchLinks(of: story) }
        .task(id: story.id) { await store.fetchVideos([story]) }
    }

    /// Out of sight: the first card with its heading and no paragraphs, and the story's first paragraphs, each at
    /// the card's width, as they're drawn (`PadLayout.cardBreaks`).
    private var measure: some View {
        let id: String = story.id
        let width: Double = pad.storyCardWidth
        return VStack(alignment: .leading, spacing: 0) {
            PadTextCard(story: story, paragraphs: [], pad: pad, minHeight: 0,
                        top: { y in note(id, width) { $0.top = y } }, measuring: true)
                .onGeometryChange(for: Double.self) { g in Double(g.size.height) } action: { h in
                    note(id, width) { $0.head = h }
                }
            ForEach(0..<min(story.paras.count, Self.measured), id: \.self) { i in
                Passage(paragraphs: [story.paras[i]])
                    .frame(width: max(0, width - 88), alignment: .leading)
                    .onGeometryChange(for: Double.self) { g in Double(g.size.height) } action: { h in
                        note(id, width) { $0.heights[i] = h }
                    }
            }
        }
        .frame(width: width, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityHidden(true)
    }

    private func note(_ id: String, _ width: Double, _ change: (inout PadCardSizes) -> Void) {
        if sizes.story != id || abs(sizes.width - width) >= 0.5 {
            sizes = PadCardSizes(story: id, width: width)
        }
        change(&sizes)
    }

    /// The paragraphs' heights from the first, as far as they've all been measured.
    private static func run(of heights: [Int: Double]) -> [Double] {
        var out: [Double] = []
        while let h = heights[out.count] { out.append(h) }
        return out
    }

    /// Picking up where the reader was: once the first card's paragraphs are measured and the column laid out,
    /// it scrolls to `resumeTop` of the text, once.
    private func resume(ready: Bool) {
        guard let t = resumeTop, !resumed, ready, let end = textEnd else { return }
        let s: PadScroll = at.now
        guard s.content > s.visible else { return }
        resumed = true
        let y: Double = s.textTop + t * max(1, end - s.textTop)
        position.scrollTo(y: CGFloat(min(max(0, y), s.content - s.visible)))
    }

    /// The down or up arrow key: the story scrolls on or back by about half a screen, and down at its end
    /// goes on into the next story, as scrolling on past it does.
    private func keyed(_ way: Int) {
        let s: PadScroll = at.now
        let end: Double = max(0, s.content - s.visible)
        if way > 0 && s.offset >= end - 4 {
            readOn()
            return
        }
        let y: Double = min(end, max(0, s.offset + Double(way) * s.visible * 0.45))
        withAnimation(.easeInOut(duration: 0.3)) {
            position.scrollTo(y: CGFloat(y))
        }
    }

    /// Above the first card as the story opens: the lead photo shows through, and a tap on it opens it in
    /// gallery mode, as a tap on a photo's break does.
    @ViewBuilder
    private func startSpace(_ height: Double) -> some View {
        if story.imgs.isEmpty {
            Color.clear.frame(height: height)
        } else {
            Color.clear
                .frame(height: height)
                .contentShape(Rectangle())
                .onTapGesture { openGallery(0, nil) }
                .accessibilityElement()
                .accessibilityLabel("Open the lead photo")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { openGallery(0, nil) }
        }
    }

    @ViewBuilder
    private func gap(_ k: Int, video: Video?) -> some View {
        let photo: Photo? = story.imgs.indices.contains(k) ? story.imgs[k] : nil
        // A tap on a photo's break opens the photo that shows in it in gallery mode (with a short card between two
        // breaks, the next one's shows in both, feedback #174); the video's plays it.
        PadGap(index: k, photo: photo, pad: pad, current: k == shown, report: report, video: video,
               played: { v in store.videoPlayed(v, story: story) },
               open: video == nil && photo != nil ? { (caption: CGRect?) -> Void in
                   openGallery(story.imgs.indices.contains(shown) ? shown : k, caption)
               } : nil)
    }

    private var nextCard: some View {
        Button(action: readOn) {
            VStack(alignment: .leading, spacing: 4) {
                Text("NEXT IN YOUR EDITION · KEEP SCROLLING")
                    .font(TextStyle.label.font)
                    .tracking(0.7)
                    .foregroundStyle(Theme.gray)
                Text(nextTitle)
                    .font(.custom("PTSerif-Bold", fixedSize: 22))
                    .foregroundStyle(Theme.black)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 22)
            .padding(.horizontal, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("pad-next-story")
    }
}

/// The first card's heading, where its subhead ends, and the first paragraphs' heights, for one story at one card
/// width.
private struct PadCardSizes: Equatable {
    var story = ""
    var width: Double = 0
    var head: Double?
    var top: Double?
    var heights: [Int: Double] = [:]
}

/// A card of the story's text. The first also has the subhead, and covers the screen below its top. The headline
/// is on the details card beside it, on its own there: the subhead starts the story, in bold, short of the
/// headline's size, to set it apart (the owner, Dec. 15, 2026, feedback #112). Before, this card had the headline
/// and subhead too (the owner, Dec. 13: "Let's keep the head and subhead here as well"). The section, the byline,
/// when it was published, the reading time and the photo count are on the details card alone (feedback #134,
/// #135).
private struct PadTextCard: View {
    let story: Story?
    let paragraphs: [[Run]]
    let pad: PadLayout
    let minHeight: Double
    /// Measuring, out of sight: how far below the card's top its subhead ends, for where the card starts as the
    /// story opens (`PadLayout.storyStart`; without a subhead, its standard share of the card shows).
    var top: ((Double) -> Void)? = nil
    /// The story's last card: it ends with Save and Clip, icons only, as on the phone (`StoryEndActions`).
    var ends: Story? = nil
    /// The copy measured out of sight: nothing in it is named for VoiceOver or the UI test, which found its
    /// subhead as well as the card's (CI, Dec. 16, 2026).
    var measuring = false

    private static let space = "pad-text-card"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // A real subhead only: a story without one starts with its opening.
            if let story, !story.dek.isEmpty {
                Text(story.dek)
                    .font(.custom("PTSerif-Bold", fixedSize: 26))
                    .lineSpacing(5)
                    .foregroundStyle(Theme.black)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(measuring ? "" : "pad-story-dek")
                    .onGeometryChange(for: Double.self) { g in
                        Double(g.frame(in: .named(Self.space)).maxY)
                    } action: { y in
                        top?(y)
                    }
                    .padding(.bottom, 24)
            }
            Passage(paragraphs: paragraphs)
            if let ends {
                StoryEndActions(story: ends)
                    .padding(.top, 18)
            }
        }
        .padding(EdgeInsets(top: story == nil ? 34 : 40, leading: 44, bottom: 22, trailing: 44))
        .coordinateSpace(.named(Self.space))
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
        .background {
            // The shadow on the card alone: on the whole view, SwiftUI shades each line of text (a halo on the
            // paper, in the first iPad screenshots, Dec. 13, 2026).
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.paper)
                .shadow(color: .black.opacity(0.4), radius: 17, y: 14)
        }
    }
}

/// A photo's break: the photo shows through it, its subject in the window. Its caption rises with the card above
/// it, `captionFollow` behind it, then stops just under the window and holds there while the story scrolls on,
/// until the next card comes up over it (as on the phone; `PhotoGap`).
private struct PadGap: View {
    let index: Int
    let photo: Photo?
    let pad: PadLayout
    /// Its photo is the one behind the story. If not, its caption doesn't show: it fades with its photo.
    let current: Bool
    let report: (Int, Double) -> Void
    /// The story's video, in the lead photo's break: it plays in the window, seen through the break as the
    /// photo is (`PadWindowVideo`).
    var video: Video? = nil
    var played: (Video) -> Void = { _ in }
    /// A tap on the break: its photo in gallery mode (feedback #113), with where its caption is on the screen
    /// while it shows, for gallery mode to keep it there (feedback #139).
    var open: ((CGRect?) -> Void)? = nil
    @State private var top: Double = 10_000
    @State private var captionFrame: CGRect?

    var body: some View {
        let height: Double = pad.gapHeight
        let offset: Double = min(height, max(pad.captionFollow, pad.captionStop - top))
        // Gone once the next card has come up over it, so it doesn't show again below that card.
        let covered: Double = top + height - (top + offset)
        let opacity: Double = current ? min(1, max(0, (covered - 10) / 40)) : 0
        let label: String = open == nil ? "" : "Open the photo"
        Color.clear
            .frame(height: height)
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(open == nil ? AccessibilityTraits() : AccessibilityTraits.isButton)
            .accessibilityAction { open?(nil) }
            .accessibilityHidden(open == nil)
            .onGeometryChange(for: Double.self) { proxy in
                Double(proxy.frame(in: .global).minY)
            } action: { y in
                top = y
                report(index, y + height / 2)
            }
            .overlay(alignment: .top) {
                if let video {
                    windowVideo(video, height: height)
                }
            }
            .overlay(alignment: .top) {
                // On the phone's dark glass: the photo behind it now fills the screen (feedback #120).
                if let photo, !photo.captionLine.isEmpty {
                    CaptionCard(text: photo.captionLine)
                        .offset(y: offset)
                        .opacity(opacity)
                        .onGeometryChange(for: CGRect.self) { g in g.frame(in: .global) } action: { f in
                            captionFrame = f
                        }
                }
            }
            // Over the caption too. The video's own taps come first.
            .onTapGesture { open?(opacity > 0.5 ? captionFrame : nil) }
    }

    /// The video's play symbol, then the video, where the window is on the screen: seen through the break, as
    /// the photo is, and under the cards as they scroll over it.
    private func windowVideo(_ video: Video, height: Double) -> some View {
        let w: PadRect = pad.window
        // How much of the window the break leaves uncovered.
        let open: Double = max(0, min(top + height, w.maxY) - max(top, w.y)) / max(1, w.height)
        return PadWindowVideo(video: video, size: CGSize(width: w.width, height: w.height), corner: 12 * pad.k,
                              k: pad.k, covered: open < 0.25, played: { played(video) })
            .offset(y: w.y - top)
            .frame(width: w.width, height: height, alignment: .top)
            .clipped()
            .contentShape(Rectangle())
    }
}

/// The stack on the left while a story is open: its details card, with the edition cards of the stories before
/// and after it standing behind (the owner, Dec. 14, 2026: "swiping up or down on the sidebar card (on the left)
/// takes you to the next or previous story. Maybe the sidebar card also has the story cards from those stories
/// behind it, like they are in the edition view"). Pull the details down past their top, or up past their end,
/// and let go (`PadPull`): the story before or after opens, its card rising into the details card's place and
/// growing into its details, as this one's shrinks back into its edition card and goes behind. A tap on the card
/// showing above or below does the same. A story from Down the Rabbit Hole has no cards behind it.
private struct PadInfoStack: View {
    @Environment(EditionStore.self) private var store
    @Environment(\.openURL) private var openURL
    let pad: PadLayout
    let reading: PadReading
    let flown: Bool
    let fading: Bool
    /// The details card leaving as the story changes, and the next one's unfolding after it (`PadTurn`).
    let turnMotion: PadTurn?
    /// Going back to the edition: the details card flies back flat.
    let closing: Bool
    let turnable: Bool
    let turn: (Int) -> Void
    let detour: (Story) -> Void

    /// How far the details card is scrolled, for its picture as it leaves.
    @State private var at = PadDetailsAt()

    var body: some View {
        let stories: [Story] = store.stories
        let cards: [PadStackItem] = items(stories)
        let r: PadRect = pad.infoCard
        ZStack(alignment: .topLeading) {
            ForEach(cards) { c in
                // The two cards changing places are pictures until it's done.
                let moving: Bool = turnMotion.map { c.story.id == $0.from.id || c.story.id == $0.to.id } ?? false
                PadStackCard(pad: pad, story: c.story, index: c.index, rel: c.rel, flown: flown, closing: closing,
                             before: c.rel == 0 ? title(stories, c.index.map { $0 - 1 }) : nil,
                             after: c.rel == 0 ? title(stories, c.index.map { $0 + 1 }) : nil,
                             hidden: moving, at: at,
                             open: { item in openRelated(item) },
                             turn: { step in if turnable { turn(step) } })
            }
            if let f = turnMotion {
                PadTurnView(t: f.t, way: f.way, pad: pad,
                            from: { PadDetailsPicture(story: f.from, pad: pad, offset: at.offset) },
                            to: { PadDetailsPicture(story: f.to, pad: pad, offset: 0) })
                    .position(x: r.midX, y: r.midY)
                    .zIndex(200)
                    .transition(.identity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: pad.screen.width, height: pad.screen.height, alignment: .topLeading)
        .opacity(fading ? 0 : 1)
    }

    /// The open story's card and, for a story in the edition, the two before it and the two after.
    private func items(_ stories: [Story]) -> [PadStackItem] {
        guard let i = reading.index, stories.indices.contains(i) else {
            return [PadStackItem(story: reading.story, index: reading.index, rel: 0)]
        }
        let lo: Int = max(0, i - 2)
        let hi: Int = min(stories.count - 1, i + 2)
        return (lo...hi).map { j in PadStackItem(story: stories[j], index: j, rel: j - i) }
    }

    private func title(_ stories: [Story], _ j: Int?) -> String? {
        guard let j, stories.indices.contains(j) else { return nil }
        return stories[j].title
    }

    /// A story from Down the Rabbit Hole: read here if the phone has it, otherwise on adn.com.
    private func openRelated(_ item: Related.Item) {
        var found: Story? = item.id.isEmpty ? nil : store.story(item.id)
        let url: URL? = URL(string: item.href)
        if found == nil, let url { found = store.story(at: url) }
        if let found {
            detour(found)
        } else if let url {
            store.linkOpened(url, inApp: false)
            openURL(url)
        }
    }
}

/// A card in the stack: the story, its place in the edition (nil from Down the Rabbit Hole), and how many cards
/// it is from the open story's.
private struct PadStackItem: Identifiable {
    let story: Story
    let index: Int?
    let rel: Int
    var id: String { story.id }
}

/// Where the details are pulled to, as they scroll. Not watched: `PadStackCard.pull` is.
private final class PadPullTracker {
    var pull = PadPull()
}

/// How far the open story's details are scrolled (negative pulled down past their top). Not watched: only the
/// picture of them leaving reads it.
private final class PadDetailsAt {
    var offset: Double = 0
}

/// A card in the stack. The open story's is its details card: flown from the deck, folding and unfolding into
/// the details as it grows, and flying back flat, the details fading into the edition card as it shrinks. The
/// others are the stories' edition cards, smaller, behind it (`PadLayout.stackPose`).
private struct PadStackCard: View {
    let pad: PadLayout
    let story: Story
    let index: Int?
    let rel: Int
    let flown: Bool
    /// On its way back to the edition: it flies back flat (once it has unfolded it stays unfolded).
    let closing: Bool
    /// The stories before and after the open one (nil at either end of the edition, from Down the Rabbit Hole,
    /// and for the cards behind).
    let before: String?
    let after: String?
    /// While its picture leaves, or unfolds in its place (`PadTurnView`).
    let hidden: Bool
    let at: PadDetailsAt
    let open: (Related.Item) -> Void
    let turn: (Int) -> Void

    /// How far the details are pulled past an end (`PadPull.amount`): changes only while they are, so only this
    /// card is drawn again as they're pulled.
    @State private var pull: Double = 0
    @State private var tracker = PadPullTracker()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let details: AnyTransition = .asymmetric(
        insertion: AnyTransition.opacity.animation(.easeInOut(duration: 0.3).delay(0.22)),
        removal: AnyTransition.opacity.animation(.easeOut(duration: 0.12)))

    var body: some View {
        let r: PadRect = pad.infoCard
        let grown: Bool = rel == 0 && flown
        let place: PadStackPlace = self.place
        let w: Double = grown ? r.width : pad.cardWidth
        let h: Double = grown ? r.height : pad.cardHeight
        // The cards behind sit closer to it than it does to the photo.
        let shade: Double = rel == 0 ? 0.45 : 0.3
        let blur: Double = rel == 0 ? 20 : 12
        let drop: Double = rel == 0 ? 16 : 8
        ZStack(alignment: .topLeading) {
            Theme.paper
            EditionCardFace(story: story, index: index ?? 0, icons: false)
                .scaleEffect(pad.cardScale, anchor: .topLeading)
                .frame(width: pad.cardWidth, height: pad.cardHeight, alignment: .topLeading)
                .opacity(grown ? 0 : 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            if rel == 0 {
                PadDetails(story: story, pad: pad, open: open, scrolled: { s in scrolled(s) },
                           released: { released() })
                    .frame(width: r.width, height: r.height, alignment: .topLeading)
                    .opacity(grown ? 1 : 0)
                    .animation(.easeInOut(duration: 0.3).delay(grown ? 0.28 : 0), value: grown)
                    .transition(Self.details)
            }
        }
        .frame(width: w, height: h, alignment: .topLeading)
        .overlay { if grown { hints } }
        // Folding and unfolding as it flies to the left (and its corners and shadow).
        .modifier(PadFlightFold(grow: grown ? 1 : 0, flight: flight,
                                small: CGSize(width: pad.cardWidth, height: pad.cardHeight),
                                big: CGSize(width: r.width, height: r.height),
                                shade: shade, blur: blur, drop: drop,
                                front: { front }, back: { back }))
        .onChange(of: rel) {
            tracker.pull = PadPull()
            pull = 0
        }
        // Before it's placed: placed, it takes the whole screen, and would catch every tap.
        .modifier(PadStackCardRole(rel: rel, title: story.title, flown: flown, before: before, after: after,
                                   turn: turn))
        .scaleEffect(place.scale)
        // The cards behind come out once the details card has landed, and go first as it flies back. (Only
        // their opacity: the details card's own fly follows the open's and the close's animations.)
        .animation(.easeInOut(duration: 0.3).delay(flown ? 0.55 : 0)) { $0.opacity(place.opacity) }
        // After a fold, the details card shows at once where its picture ends, flat; the one folded away fades
        // in behind it.
        .opacity(hidden ? 0 : 1)
        .animation(rel == 0 ? Animation?.none : Animation.easeOut(duration: 0.25), value: hidden)
        .position(x: place.x, y: place.y)
        .zIndex(place.z)
    }

    /// How far it has flown, for its fold: 0 in the deck, 1 landed on the left. The cards behind, and one
    /// turned to from behind them, don't fold; nor any with Reduce Motion on; nor one flying back to the deck
    /// (the owner, Dec. 16, 2026: "Once something is unfolded it stays unfolded").
    private var flight: Double {
        if rel != 0 || reduceMotion || closing { return 1 }
        return flown ? 1 : 0
    }

    /// The edition card's face, folding as it leaves the deck.
    private var front: some View {
        ZStack(alignment: .topLeading) {
            Theme.paper
            EditionCardFace(story: story, index: index ?? 0, icons: false)
                .scaleEffect(pad.cardScale, anchor: .topLeading)
                .frame(width: pad.cardWidth, height: pad.cardHeight, alignment: .topLeading)
        }
    }

    /// The details, unfolding as it lands (a picture of them: nothing in it scrolls or opens).
    private var back: some View {
        PadDetailsPicture(story: story, pad: pad, offset: 0)
    }

    /// The details scrolled. Only a pull past either end changes what's watched.
    private func scrolled(_ s: PadScroll) {
        if rel == 0 { at.offset = s.offset }
        tracker.pull.scrolled(offset: s.offset, content: s.content, visible: s.visible,
                              at: Date().timeIntervalSinceReferenceDate)
        let now: Double = before == nil && after == nil ? 0 : tracker.pull.amount
        if now != pull { pull = now }
    }

    /// The finger has left the details: far enough (or fast enough) past an end, the story before or after.
    private func released() {
        let step: Int = tracker.pull.turn(pad, at: Date().timeIntervalSinceReferenceDate)
        if (step < 0 && before != nil) || (step > 0 && after != nil) { turn(step) }
    }

    /// Where it is: the open story's on the left (or, before it has flown or once it's on its way back, in front
    /// in the deck); the others behind it.
    private var place: PadStackPlace {
        let r: PadRect = pad.infoCard
        if rel == 0 {
            return flown ? PadStackPlace(x: r.midX, y: r.midY, scale: 1, opacity: 1, z: 100)
                : PadStackPlace(x: pad.deckX, y: pad.deckY, scale: 1, opacity: 1, z: 100)
        }
        let pose = pad.stackPose(rel)
        return PadStackPlace(x: r.midX, y: pose.y, scale: pose.scale, opacity: flown ? pose.opacity : 0, z: pose.z)
    }

    /// While the details are pulled past their top (or end): the story that letting go opens, in the space the
    /// pull opens above them (or below), clearer the further it goes.
    @ViewBuilder
    private var hints: some View {
        if pull > 0, let before {
            PadTurnHint(way: "PREVIOUS", title: before, ready: pull >= pad.turnPull)
                .frame(width: pad.infoCard.width, height: pull, alignment: .bottom)
                .clipped()
                .opacity(min(1, pull / pad.turnPull))
                .frame(maxHeight: .infinity, alignment: .top)
                .allowsHitTesting(false)
        } else if pull < 0, let after {
            PadTurnHint(way: "NEXT", title: after, ready: -pull >= pad.turnPull)
                .frame(width: pad.infoCard.width, height: -pull, alignment: .top)
                .clipped()
                .opacity(min(1, -pull / pad.turnPull))
                .frame(maxHeight: .infinity, alignment: .bottom)
                .allowsHitTesting(false)
        }
    }
}

/// The card folding as it flies (the owner, Dec. 15, 2026: "When you tap a card and it flys over to the left to
/// become the sidecar, can you add a folding animation to that (simmilar to the rabbit hole on the iPhone
/// version). So as it's moving it folds then unfolds to reveal the sidecar. It should land unfolded."): over the
/// first half of the way the edition card folds as The Rabbit Hole does on the phone, its bottom half up and then
/// its right half over (`PaperFold`), and over the second it unfolds as the details card, flat as it lands. Flying
/// back, the same the other way. `grow` and `flight` follow the open's (or the close's) animation: the card's
/// size, from the deck card's (0) to the details card's (1), and how far it has flown (`PadLayout.flightFold`).
/// While it folds, the card itself is hidden under the folding picture of it.
private struct PadFlightFold<Front: View, Back: View>: ViewModifier, Animatable {
    var grow: Double
    var flight: Double
    let small: CGSize
    let big: CGSize
    let shade: Double
    let blur: Double
    let drop: Double
    let front: () -> Front
    let back: () -> Back

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(grow, flight) }
        set {
            grow = newValue.first
            flight = newValue.second
        }
    }

    func body(content: Content) -> some View {
        let g: Double = min(1, max(0, grow))
        let w: Double = Double(small.width) + Double(big.width - small.width) * g
        let h: Double = Double(small.height) + Double(big.height - small.height) * g
        let fold: Motion.Fold? = PadLayout.flightFold(flight, height: h)
        content
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(shade), radius: blur, y: drop)
            .opacity(fold == nil ? 1 : 0)
            .overlay(alignment: .topLeading) {
                if let fold {
                    PaperFold(fold: fold, width: w, height: h) {
                        face(width: w, height: h)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
    }

    /// The edition card until it's folded halfway, the details after.
    private func face(width w: Double, height h: Double) -> some View {
        ZStack(alignment: .topLeading) {
            if flight < 0.5 {
                front()
            } else {
                back()
            }
        }
        .frame(width: w, height: h, alignment: .topLeading)
        .clipped()
    }
}

/// The details card leaving as the story changes, and the next story's unfolding in its place (`PadTurn`): a
/// picture of the first flowing off the screen, flat; then nothing for a moment; then a picture of the second,
/// a folded square opening out where the card is, flat at the end, where it's the card exactly, with its corners
/// and shadow (`PadLayout.turnPose`).
private struct PadTurnView<From: View, To: View>: View, Animatable {
    var t: Double
    let way: Int
    let pad: PadLayout
    let from: () -> From
    let to: () -> To

    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    var body: some View {
        let r: PadRect = pad.infoCard
        let pose: PadTurnPose = pad.turnPose(t, way: way)
        ZStack(alignment: .topLeading) {
            if let y = pose.leaving {
                card(from())
                    .offset(y: y)
            }
            if pose.arriving {
                ZStack(alignment: .topLeading) {
                    if let fold = pose.fold {
                        PaperFold(fold: fold, width: r.width, height: r.height) {
                            face(to())
                        }
                    } else {
                        card(to())
                    }
                }
                .opacity(pose.opacity)
            }
        }
        .frame(width: r.width, height: r.height, alignment: .topLeading)
    }

    /// The card flat, as it is on the left.
    private func card<V: View>(_ v: V) -> some View {
        face(v)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.45), radius: 20, y: 16)
    }

    private func face<V: View>(_ v: V) -> some View {
        v
            .frame(width: pad.infoCard.width, height: pad.infoCard.height, alignment: .topLeading)
            .clipped()
    }
}

private struct PadStackPlace {
    var x: Double
    var y: Double
    var scale: Double
    var opacity: Double
    var z: Double
}

/// The open story's card says it can be swiped for the stories before and after (VoiceOver's actions); the
/// card above or below is a button for its story, the rest are out of reach. The same modifiers whatever the
/// card's place, so a card moving in the stack is moved, not made again.
private struct PadStackCardRole: ViewModifier {
    let rel: Int
    let title: String
    let flown: Bool
    let before: String?
    let after: String?
    let turn: (Int) -> Void

    func body(content: Content) -> some View {
        let side: Bool = abs(rel) == 1
        let mask: GestureMask = side ? .all : .subviews
        let way: String = rel < 0 ? "Previous story: " : "Next story: "
        let label: String = rel == 0 ? "" : way + title
        let traits: AccessibilityTraits = side ? AccessibilityTraits.isButton : AccessibilityTraits()
        content
            .contentShape(Rectangle())
            .gesture(TapGesture().onEnded { turn(rel) }, including: mask)
            .allowsHitTesting(rel == 0 || (flown && side))
            .accessibilityElement(children: rel == 0 ? .contain : .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(traits)
            .accessibilityHidden(rel != 0 && (!flown || !side))
            .accessibilityActions {
                if rel == 0, before != nil {
                    Button("Previous story") { turn(-1) }
                }
                if rel == 0, after != nil {
                    Button("Next story") { turn(1) }
                }
            }
    }
}

/// The story a pull on the details card opens when let go.
private struct PadTurnHint: View {
    let way: String
    let title: String
    let ready: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(way + " IN YOUR EDITION · " + (ready ? "LET GO" : "KEEP PULLING"))
                .font(TextStyle.label.font)
                .tracking(0.7)
                .foregroundStyle(Theme.gray)
            Text(title)
                .font(.custom("PTSerif-Bold", fixedSize: 18))
                .foregroundStyle(Theme.black)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What there is to know about the story: its heading (section, headline, byline, when it was published,
/// reading time, Save and Clip; the subhead is on the story card), who wrote it, and Down the Rabbit Hole.
private struct PadDetails: View {
    @Environment(EditionStore.self) private var store
    let story: Story
    let pad: PadLayout
    let open: (Related.Item) -> Void
    /// How far they're scrolled, and when the finger has left them: a pull past either end turns the story.
    let scrolled: (PadScroll) -> Void
    let released: () -> Void

    var body: some View {
        ScrollView(.vertical) {
            PadDetailsContent(story: story, open: open)
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: PadScroll.self) { g in
            PadScroll(offset: Double(g.contentOffset.y + g.contentInsets.top),
                      content: Double(g.contentSize.height),
                      visible: Double(g.containerSize.height))
        } action: { _, now in
            scrolled(now)
        }
        .onScrollPhaseChange { old, now in
            if old == .interacting && now != .interacting { released() }
        }
        .task(id: story.id) { Authors.shared.learn(story) }
    }
}

/// A picture of a story's details, scrolled `offset` down: on the card folding as it flies or as the story
/// changes. Nothing in it scrolls or opens.
private struct PadDetailsPicture: View {
    let story: Story
    let pad: PadLayout
    let offset: Double

    var body: some View {
        let r: PadRect = pad.infoCard
        ZStack(alignment: .topLeading) {
            Theme.paper
            PadDetailsContent(story: story, open: { _ in }, identifier: "")
                .frame(width: r.width, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
                .offset(y: -offset)
        }
        .frame(width: r.width, height: r.height, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The story's details, top to bottom: its heading, its author and Down the Rabbit Hole.
private struct PadDetailsContent: View {
    @Environment(EditionStore.self) private var store
    let story: Story
    let open: (Related.Item) -> Void
    var identifier: String = "pad-story-heading"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Its first video plays in the photo's window, not from a button here (the owner, Dec. 14, 2026).
            // The headline on its own, without the subhead: that starts the story card (feedback #112).
            StoryHeading(story: story, videosFrom: 1, showsDek: false, identifier: identifier)
            if let card = Authors.shared.card(for: story), !card.people.isEmpty {
                AuthorCardView(card: card)
                    .padding(.horizontal, -22)
                    .padding(.top, 6)
            }
            rabbitHole
                .padding(.top, 18)
        }
        .padding(24)
    }

    @ViewBuilder
    private var rabbitHole: some View {
        let related: Related = store.related(story)
        let items: [Related.Item] = Array(related.items.prefix(6))
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                // The phone's heading, and why these stories (the owner, Dec. 13, 2026: "'Keep reading' should be
                // Rabbit Hole").
                Text("The Rabbit Hole")
                    .textStyle(.boxHeading, color: Theme.black)
                    .accessibilityAddTraits(.isHeader)
                Text(related.reason)
                    .textStyle(.byline, color: Theme.gray)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(items.indices, id: \.self) { k in
                    item(items[k])
                }
            }
            .padding(.top, 14)
            .overlay(alignment: .top) { Rectangle().fill(Theme.rule).frame(height: 1) }
        }
    }

    private func item(_ item: Related.Item) -> some View {
        Button {
            open(item)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .textStyle(.listItem, color: Theme.link)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if !item.meta.isEmpty {
                    Text(item.meta)
                        .textStyle(.byline, color: Theme.gray)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Photos

/// A photo framed for the iPad (`PadFraming`) on the screen, behind the edition or behind a story. When it
/// doesn't cover the screen, a blurred, darkened copy of it fills the rest, as on the phone.
struct PadPhoto: View {
    let photo: Photo?
    let box: ScreenSize
    var open: PadRect? = nil
    /// In a story: covering the whole screen, its subject in the middle of the window (`open`).
    var inStory: Bool = false
    /// Off while reframing by hand: the photo follows the finger.
    var animates: Bool = true
    /// The photo showing, when this one may be faded out behind it: that one is fetched first.
    var front: Photo? = nil

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black
            if let photo {
                let p: Photo = PhotoLab.shared.photo(photo)
                let f: PhotoFrame = PadFraming.frame(p, box: box, open: open, inStory: inStory)
                if !f.fillsScreen && !f.whole {
                    let cover: Double = max(box.width / max(1, f.width), box.height / max(1, f.height))
                    CroppedPicture(photo: photo, crop: f.crop, width: f.width * cover, height: f.height * cover)
                        .frame(width: box.width, height: box.height)
                        .clipped()
                        .blur(radius: 28, opaque: true)
                        .overlay { Color.black.opacity(0.35) }
                }
                CroppedPicture(photo: photo, crop: f.crop, width: f.width, height: f.height)
                    .mask {
                        // The fade is a plain rectangle once the photo fills the box: the same view either way, so
                        // a photo going from the edition's framing to the story's doesn't change its mask at once.
                        if f.whole {
                            Rectangle()
                        } else {
                            PadEdgeFade(frame: f, box: box)
                        }
                    }
                    .offset(x: f.x, y: f.y)
                    .animation(animates ? .easeInOut(duration: 0.6) : nil, value: f)
            }
        }
        .frame(width: box.width, height: box.height, alignment: .topLeading)
        .clipped()
        .fetching(photo, behind: front)
        .accessibilityHidden(true)
    }
}

/// The edges of a photo that end inside its box faded into the blurred copy behind it: behind the edition, the
/// right edge of a photo that ends under the deck.
struct PadEdgeFade: View {
    let frame: PhotoFrame
    let box: ScreenSize

    var body: some View {
        let fx: Double = min(0.3, EdgeFade.fade / max(1, frame.width))
        let fy: Double = min(0.3, EdgeFade.fade / max(1, frame.height))
        let left: Bool = frame.x > 0.5
        let right: Bool = frame.x + frame.width < box.width - 0.5
        let top: Bool = frame.y > 0.5
        let bottom: Bool = frame.y + frame.height < box.height - 0.5
        Self.ramp(fx, start: left, end: right, startPoint: .leading, endPoint: .trailing)
            .mask { Self.ramp(fy, start: top, end: bottom, startPoint: .top, endPoint: .bottom) }
    }

    private static func ramp(_ f: Double, start: Bool, end: Bool, startPoint: UnitPoint,
                             endPoint: UnitPoint) -> LinearGradient {
        LinearGradient(stops: [.init(color: start ? .clear : .black, location: 0),
                               .init(color: .black, location: f),
                               .init(color: .black, location: 1 - f),
                               .init(color: end ? .clear : .black, location: 1)],
                       startPoint: startPoint, endPoint: endPoint)
    }
}
