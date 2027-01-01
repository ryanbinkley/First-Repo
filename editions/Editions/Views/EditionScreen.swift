import EditionsCore
import SwiftUI

/// The app's one screen, as in the mockup: the edition (a story's photo, its card in the middle with the
/// stories either side waiting at the screen's edges, the masthead and the progress line), and over it the
/// story being read. A finger moving sideways on the edition drags the cards along their arc; moving up, it
/// pulls the story in front open. EditionMotion holds where everything is and plays the moves.
struct EditionScreen: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    /// Still willing to wait for new stories before showing the edition the phone has.
    @State private var patient = true
    /// An iPad in landscape: its own layout (`PadScreen`).
    @State private var pad = false

    var body: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            let screen = ScreenSize(width: Double(outer.size.width + insets.leading + insets.trailing),
                                    height: Double(outer.size.height + insets.top + insets.bottom))
            let place = ScreenPlace(screen: screen, top: Double(insets.top), bottom: Double(insets.bottom))
            ZStack(alignment: .topLeading) {
                if PadLayout.fits(screen) {
                    PadScreen(screen: screen, safeTop: place.top)
                } else {
                    EditionLayer(screen: screen, safeTop: place.top)
                    StoryLayer(screen: screen, safeTop: place.top, safeBottom: place.bottom)
                    BlackCover()
                }
                // The first launch, or an edition about to be made again from new stories (for up to 8 seconds:
                // after that, the one the phone has).
                if store.loading && (store.source == .demo || (store.editionWaiting && patient)) {
                    Loading()
                        .transition(.opacity)
                }
                #if DEBUG
                MotionState()
                // For the UI test: the app's fonts didn't load (a missing file or a wrong name).
                if !TextStyle.missingFonts.isEmpty {
                    Text("Missing fonts: " + TextStyle.missingFonts.joined(separator: ", "))
                        .foregroundStyle(.white)
                        .padding(8)
                        .background(Color.red)
                        .padding(.top, 200)
                        .accessibilityIdentifier("missing-fonts")
                }
                #endif
                // For testing: a note with a screenshot (Editions/Feedback).
                if Feedback.enabled {
                    FeedbackButton(screen: screen)
                }
            }
            .frame(width: screen.width, height: screen.height, alignment: .topLeading)
            .animation(.easeOut(duration: 0.3), value: store.loading)
            .ignoresSafeArea()
            .onChange(of: place, initial: true) { _, now in
                motion.setScreen(now.screen, safeTop: now.top)
                let wide: Bool = PadLayout.fits(now.screen)
                // Turned to the iPad's layout: the phone's story, if one was open, closes.
                if wide && !pad && motion.story != nil { motion.reset() }
                pad = wide
            }
        }
        .background(Color.black)
        // A new reader's first launch: stories to rate, then their editions (`OnboardingScreen`).
        .overlay {
            if store.onboardingOpen {
                OnboardingScreen()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.45), value: store.onboardingOpen)
        // The first-run tutorial, over everything, onboarding too (`TourOverlay`). It shows the phone's
        // gestures: not on the iPad's layout.
        .overlayPreferenceValue(TourTargets.self) { targets in
            if !pad {
                TourOverlay(targets: targets)
            }
        }
        .onChange(of: store.edition) {
            motion.reset()
        }
        // Picking up in a story where the reader was, on their other device or before the app closed
        // (docs/device-sync.md): once the edition has settled at its card, it opens there. The iPad's layout
        // opens it its own way (`PadScreen`).
        .onChange(of: store.resume, initial: true) { _, r in
            guard let r, !pad else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                guard store.resume == r, !pad else { return }
                store.resumed()
                motion.resume(r.story, top: r.top)
            }
        }
        .sheet(isPresented: Binding(get: { store.settingsOpen }, set: { store.settingsOpen = $0 })) {
            EditionSettings(store: store, intro: store.settingsIntro, tutorial: !pad)
        }
        // Each time the app comes on screen: an edition made ready too long ago is made again then.
        .task(id: store.fronts) {
            patient = true
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            if !Task.isCancelled { patient = false }
        }
        .task {
            // Once, after the first edition has shown: the reader's editions and their reminders.
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            store.introduceEditions()
        }
    }
}

#if DEBUG
/// For the UI tests: where the motion is, as an invisible label their failure messages read. A view of its
/// own, so that only it redraws as the story scrolls.
private struct MotionState: View {
    @Environment(EditionMotion.self) private var motion

    var body: some View {
        Text(motion.debugState)
            .font(.system(size: 1))
            .foregroundStyle(.clear)
            .frame(width: 1, height: 1)
            .allowsHitTesting(false)
            .accessibilityIdentifier("motion-state")
    }
}
#endif

/// The screen's size and the room the clock and the home indicator take.
private struct ScreenPlace: Equatable {
    var screen: ScreenSize
    var top: Double
    var bottom: Double
}

/// The edition: photos, the cards, the masthead and the progress line, with the finger's drag. As a story
/// opens, the masthead blurs away and the cards and progress line fade.
private struct EditionLayer: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize
    let safeTop: Double
    @GestureState private var touching = false

    var body: some View {
        let reading = motion.story != nil
        let fade: Double = reading ? Motion.cardsAlpha(motion.op) : 1
        let blur: Double = reading ? Motion.mastheadFade(motion.op) : 0
        ZStack(alignment: .topLeading) {
            EditionPhotos(screen: screen)
            Shades(screen: screen, safeTop: safeTop)
            EditionCards(screen: screen)
                .opacity(fade)
                .id(store.edition)
            Masthead(screen: screen, safeTop: safeTop)
                .blur(radius: 10 * blur)
                .opacity(1 - blur)
                .allowsHitTesting(blur < 0.01)
            ProgressLine(screen: screen)
                .opacity(fade)
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .simultaneousGesture(drag)
        .onChange(of: touching) { _, now in
            // A drag the system cancelled never ends: finish it (after onEnded, had it come).
            if !now {
                DispatchQueue.main.async { motion.editionDragCancelled() }
            }
        }
    }

    /// One gesture for the edition (as the mockup's): sideways moves between stories, upward opens the one in
    /// front. Buttons on the card still work; a tap just after a drag is ignored.
    private var drag: some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($touching) { _, state, _ in
                state = true
            }
            .onChanged { value in
                motion.editionDragChanged(value.translation)
            }
            .onEnded { value in
                motion.editionDragEnded(value.translation, velocity: value.velocity)
            }
    }
}

/// The photo of the story in the middle, drifting slowly and moving on to the story's next photo every 8
/// seconds (crossfading over 1.6), and over it, while the cards are dragged, the next story's photo fading in.
/// Behind the end card, the day's scenery (`EditionStore.endPhoto`): morning for the Early Edition, evening for
/// the Late.
private struct EditionPhotos: View {
    @Environment(EditionMotion.self) private var motion
    @Environment(EditionStore.self) private var store
    let screen: ScreenSize

    var body: some View {
        let stories = motion.stories
        let idx = motion.idx
        let end: Photo? = store.endPhoto
        ZStack {
            Color(hex: 0x0B0B0B)
            if stories.indices.contains(idx) {
                CurrentPhotos(story: stories[idx], screen: screen)
                    .id(stories[idx].id)
            } else if idx == stories.count, let end {
                PhotoView(photo: end, screen: screen)
                    .id("end-" + end.src)
            }
            if let to = motion.to {
                Group {
                    if stories.indices.contains(to) {
                        PhotoView(photo: stories[to].imgs.first, screen: screen, pose: motion.inPose ?? .still)
                    } else if to == stories.count, let end {
                        PhotoView(photo: end, screen: screen)
                    } else {
                        Color(hex: 0x0B0B0B)
                    }
                }
                .opacity(motion.p)
                .id("incoming-\(to)")
            }
        }
        .frame(width: screen.width, height: screen.height)
        .allowsHitTesting(false)
    }
}

/// A story's photos on the edition: the one showing, in its pose.
private struct CurrentPhotos: View {
    @Environment(EditionMotion.self) private var motion
    let story: Story
    let screen: ScreenSize

    var body: some View {
        let shown = motion.photo
        let drifting = !motion.snapPhotos
        let fade: Animation? = motion.blackSnap ? nil : .easeInOut(duration: Motion.photoFadeSeconds)
        ZStack {
            ForEach(story.imgs.indices, id: \.self) { k in
                PhotoView(photo: story.imgs[k], screen: screen, pose: motion.poses[k] ?? .still, drifting: drifting,
                          front: story.imgs.indices.contains(shown) ? story.imgs[shown] : nil)
                    .opacity(k == shown ? 1 : 0)
                    .animation(fade, value: shown)
            }
        }
    }
}

/// The mockup's shading: darker at the top under the masthead and at the bottom under the cards.
private struct Shades: View {
    let screen: ScreenSize
    let safeTop: Double

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [.black.opacity(0.62), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(width: screen.width, height: safeTop + 150)
            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.5)], startPoint: .top, endPoint: .bottom)
                .frame(width: screen.width, height: 220)
                .offset(y: screen.height - 220)
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The edition's cards: the story in the middle, 40 points above the bottom of the screen, and up to two
/// either side along the arc (the ones next to it waiting small at the screen's edges), then the edition's
/// end card. Dragging moves them all by the finger's distance along the arc.
private struct EditionCards: View {
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize

    var body: some View {
        let idx = motion.idx
        let lo = max(0, idx - 2)
        let hi = max(lo, min(motion.count, idx + 2))
        ZStack(alignment: .topLeading) {
            ForEach(lo...hi, id: \.self) { i in
                EditionSlot(index: i, screen: screen)
            }
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
    }
}

/// One card on the edition, where the arc puts it. The one in the middle is live: tapping it opens the story,
/// its buttons work. Tapping a card at the side moves to it.
private struct EditionSlot: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    let index: Int
    let screen: ScreenSize

    var body: some View {
        let rel: Double = Double(index - motion.idx) + motion.dx / screen.width
        let pose = Motion.cardPose(rel, on: screen)
        card
            .scaleEffect(pose.scale)
            .opacity(pose.opacity)
            .position(x: pose.x, y: pose.y)
            .zIndex(pose.z)
    }

    @ViewBuilder
    private var card: some View {
        let n = motion.count
        let side = index - motion.idx
        if side == 0 {
            if index < n {
                EditionCardFace(story: motion.stories[index], index: index, live: motion.isIdle)
                    .contentShape(Rectangle())
                    .onTapGesture { motion.openStory(index) }
                    .tourTarget(.card)
            } else {
                EndCardFace(live: motion.isIdle)
            }
        } else {
            Group {
                if index < n {
                    EditionCardFace(story: motion.stories[index], index: index)
                } else {
                    EndCardFace()
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if abs(side) == 1 { motion.go(side) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(sideLabel(side))
            .accessibilityAddTraits(.isButton)
            // Two along is off the screen. Under onboarding, the side cards don't answer for the buttons over
            // them (build 182's UI test: Very, on the right, over the next story's card). Hiding the whole
            // edition instead hid gallery mode's X from the UI test.
            .accessibilityHidden(abs(side) > 1 || store.onboardingOpen)
        }
    }

    private func sideLabel(_ side: Int) -> String {
        let way = side > 0 ? "Next" : "Previous"
        if index < motion.count { return "\(way) story: \(motion.stories[index].title)" }
        return "The end of the edition"
    }
}

/// adn.com's logo with "Editions" beside it and the edition's name under it; on the right, where the reader is
/// in the edition and the ways to the Saved and Clippings editions (or back to today's).
struct Masthead: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize
    let safeTop: Double

    private struct MastLink: Identifiable {
        var id: String { label }
        let label: String
        let icon: String
        let action: () -> Void
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .lastTextBaseline, spacing: 7) {
                    // adn.com's logo is 600 by 44 pixels. It gives up width before "Editions" or the links
                    // do: squeezed, "Editions" had wrapped a letter to a line down the screen.
                    Image("ADNLogo")
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: 172)
                        .alignmentGuide(.lastTextBaseline) { d in d[.bottom] }
                        .accessibilityLabel("Anchorage Daily News")
                    Text("Editions")
                        .font(.custom("Lato-Regular", fixedSize: 17))
                        .lineLimit(1)
                        .fixedSize()
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                // The edition's name opens the reader's editions: two a day or one, their times and reminders.
                Button {
                    if motion.canUseEdition { store.openSettings() }
                } label: {
                    HStack(spacing: 5) {
                        Text(label)
                            .font(TextStyle.label.font)
                            .tracking(0.6)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .foregroundStyle(Color(hex: 0xE9E9E9))
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .tourTarget(.editionName)
                .accessibilityIdentifier("edition-settings")
                .accessibilityLabel("\(label.capitalized). Your editions and reminders")
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 3) {
                Text(counter)
                    .font(TextStyle.label.font)
                    .tourTarget(.counter)
                ForEach(links) { link in
                    Button {
                        if motion.canUseEdition { link.action() }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: link.icon)
                                .font(.system(size: 10, weight: .bold))
                            Text(link.label)
                                .font(.custom("Lato-Bold", fixedSize: 11.5))
                        }
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .fixedSize()
            .padding(.top, 1)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
        .padding(.leading, 20)
        .padding(.trailing, 16)
        .padding(.top, safeTop + 4)
        .frame(width: screen.width, alignment: .topLeading)
    }

    /// The edition's name, in capitals; the Saved and Clippings editions with how many stories they have.
    private var label: String {
        let n = store.stories.count
        let count = n == 1 ? "1 story" : "\(n) stories"
        switch store.kind {
        case .saved, .clippings, .posts: return (store.title + " · " + count).uppercased()
        case .main, .moreOfToday: return store.title.uppercased()
        }
    }

    /// "3 of 8", or "Done" on the end card.
    private var counter: String {
        let n = motion.count, i = motion.idx
        if i < n { return "\(i + 1) of \(n)" }
        return n > 0 ? "Done" : ""
    }

    private var links: [MastLink] {
        let saved = MastLink(label: "Saved Edition", icon: "bookmark") { store.showSaved() }
        let clips = MastLink(label: "Clippings Edition", icon: "paperclip") { store.showClippings() }
        let today = MastLink(label: "Today’s edition", icon: "arrow.left") { store.showEdition() }
        switch store.kind {
        case .main, .moreOfToday: return [saved, clips]
        case .saved: return [today, clips]
        case .clippings: return [today, saved]
        case .posts: return [today, saved]
        }
    }
}

/// A short line for each story along the bottom of the screen: the one in the middle bright, saved ones
/// gold, ones gone past dimmer, the rest faint.
private struct ProgressLine: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize

    var body: some View {
        let stories = motion.stories
        HStack(spacing: 3) {
            ForEach(stories.indices, id: \.self) { i in
                Capsule()
                    .fill(color(i, stories[i]))
                    .frame(height: 2)
            }
        }
        .padding(.horizontal, 24)
        .frame(width: screen.width, height: 2)
        .offset(y: screen.height - 16)
        .animation(.easeInOut(duration: 0.6), value: motion.idx)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func color(_ i: Int, _ story: Story) -> Color {
        if i == motion.idx { return .white.opacity(0.85) }
        if store.isSaved(story) { return Color(red: 226 / 255, green: 182 / 255, blue: 91 / 255).opacity(0.75) }
        if i < motion.idx || motion.passed.contains(story.id) { return .white.opacity(0.4) }
        return .white.opacity(0.16)
    }
}

/// Black over everything: after a story, while the edition moves to the next one, lifting as it comes in.
private struct BlackCover: View {
    @Environment(EditionMotion.self) private var motion

    var body: some View {
        let fade: Animation? = motion.blackSnap ? nil : .easeInOut(duration: Motion.blackFadeSeconds)
        Color.black
            .opacity(motion.black)
            .animation(fade, value: motion.black)
            .allowsHitTesting(motion.black > 0)
            .accessibilityHidden(true)
    }
}

/// The first launch, while adn.com's feed comes in.
struct Loading: View {
    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
                .tint(.white)
            Text("Getting today’s stories…")
                .textStyle(.byline, color: .white.opacity(0.85))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .accessibilityElement(children: .combine)
    }
}
