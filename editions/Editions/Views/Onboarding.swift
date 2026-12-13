import EditionsCore
import SwiftUI

/// The first launch (onboarding; the owner, Dec. 10, 2026): 8 of adn.com's recent stories, one kind of story
/// each (`OnboardingSample`), as their edition cards over their photos, asking "How interesting is this?" with
/// three answers: Very, Somewhat, Not really. An answer goes on to the next story; a swipe to the right, or
/// Back, goes back one. Then the reader's editions and reminders, and their first edition, ranked by what they
/// said (EditionsCore's `Interests`).
struct OnboardingScreen: View {
    @Environment(EditionStore.self) private var store
    /// The story on screen.
    @State private var step = 0
    /// The last step: the reader's editions and reminders.
    @State private var choosing = false

    /// The question (the owner's words).
    static let question = "How interesting is this?"

    var body: some View {
        ZStack {
            if choosing {
                EditionSettings(store: store, intro: false, onDone: { store.finishOnboarding() })
                    .transition(.move(edge: .trailing))
            } else {
                GeometryReader { outer in
                    let insets = outer.safeAreaInsets
                    let screen = ScreenSize(width: Double(outer.size.width + insets.leading + insets.trailing),
                                            height: Double(outer.size.height + insets.top + insets.bottom))
                    ZStack(alignment: .topLeading) {
                        Color.black
                        if store.sample.isEmpty {
                            waiting
                        } else {
                            cards(screen, top: Double(insets.top), bottom: Double(insets.bottom))
                        }
                    }
                    .frame(width: screen.width, height: screen.height, alignment: .topLeading)
                    .ignoresSafeArea()
                }
                .transition(.opacity)
            }
        }
        .background(Color.black)
        .animation(.easeInOut(duration: 0.35), value: choosing)
        .task { await store.prepareOnboarding() }
        .onChange(of: store.sample.count, initial: true) { _, n in
            // Too few stories to tell much (a quiet news day): straight on to the reader's editions.
            if n > 0 && n < 3 { choosing = true }
            noteShown()
        }
        .onChange(of: step) { noteShown() }
        // For the tutorial: its first steps are on the rating cards.
        .onChange(of: !choosing && !store.sample.isEmpty, initial: true) { _, shown in
            store.ratingCardsShown = shown
        }
        .onDisappear { store.ratingCardsShown = false }
    }

    /// Until adn.com's stories are in: getting them, or, without a connection, a way on to the edition.
    @ViewBuilder
    private var waiting: some View {
        if store.offline && !store.loading {
            VStack(spacing: 18) {
                Text("Editions needs a connection to get today’s stories.")
                    .textStyle(.byline, color: .white.opacity(0.85))
                    .multilineTextAlignment(.center)
                Button("Try again") {
                    Task {
                        await store.loadLive()
                        await store.prepareOnboarding()
                    }
                }
                .font(TextStyle.button.font)
                .foregroundStyle(.white)
                Button("Not now") { store.postponeOnboarding() }
                    .font(TextStyle.button.font)
                    .foregroundStyle(.white.opacity(0.7))
            }
            .padding(.horizontal, 40)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Loading()
        }
    }

    private func cards(_ screen: ScreenSize, top: Double, bottom: Double) -> some View {
        let sample: [SampleCard] = store.sample
        let k: Int = min(step, sample.count - 1)
        let card: SampleCard = sample[k]
        let place = OnboardingPlace(screen: screen, bottom: bottom)
        return ZStack(alignment: .topLeading) {
            PhotoView(photo: card.story.imgs.first, screen: screen)
                .id("photo-" + card.id)
                .transition(.opacity)
                .allowsHitTesting(false)
            OnboardingShades(screen: screen, top: top, cardTop: place.cardTop)
            header(screen, top: top, k: k, n: sample.count)
            VStack(spacing: 8) {
                Text("Tell us what you like, and your editions will bring more of it.")
                    .textStyle(.byline, color: .white.opacity(0.88))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(Self.question)
                    .font(.custom("PTSerif-Bold", fixedSize: 26))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("onboarding-question")
            }
            .shadow(color: .black.opacity(0.6), radius: 8, y: 1)
            .frame(width: Motion.cardWidth, height: place.questionHeight, alignment: .bottom)
            .position(x: screen.width / 2, y: place.cardTop - 14 - place.questionHeight / 2)
            EditionCardFace(story: card.story, index: k, icons: false)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("onboarding-card")
                .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
                .id("card-" + card.id)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                        removal: .opacity))
                .position(x: screen.width / 2, y: place.cardTop + Motion.cardHeight / 2)
            RatingButtons(chosen: store.rating(card.story), id: "rate") { r in
                store.rate(card.story, r, source: "onboarding", slot: card.slot, position: k)
                next()
            }
            .frame(width: Motion.cardWidth)
            .tourTarget(.rateButtons)
            .shadow(color: .black.opacity(0.3), radius: 10, y: 4)
            .position(x: screen.width / 2, y: place.buttonsTop + RatingButtons.height / 2)
            // For testing: a note with a screenshot (Editions/Feedback).
            if Feedback.enabled {
                FeedbackButton(screen: screen)
            }
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .animation(.easeInOut(duration: 0.35), value: k)
        .gesture(
            DragGesture(minimumDistance: 20)
                .onEnded { v in
                    let w: Double = Double(v.translation.width), h: Double = Double(v.translation.height)
                    if w > 70 && abs(w) > abs(h) { back() }
                }
        )
    }

    /// adn.com's logo and "Editions", as on the masthead; on the right, where the reader is in the 8, Back and
    /// Skip.
    private func header(_ screen: ScreenSize, top: Double, k: Int, n: Int) -> some View {
        HStack(alignment: .top, spacing: 8) {
            HStack(alignment: .lastTextBaseline, spacing: 7) {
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
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 3) {
                Text("\(k + 1) of \(n)")
                    .font(TextStyle.label.font)
                    .accessibilityLabel("Story \(k + 1) of \(n)")
                    .accessibilityIdentifier("onboarding-count")
                if k > 0 {
                    link("Back", icon: "arrow.left", id: "onboarding-back") { back() }
                }
                link("Skip", icon: "forward", id: "onboarding-skip") { choosing = true }
            }
            .fixedSize()
            .padding(.top, 1)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
        .padding(.leading, 20)
        .padding(.trailing, 16)
        .padding(.top, top + 4)
        .frame(width: screen.width, alignment: .topLeading)
    }

    private func link(_ label: String, icon: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                Text(label)
                    .font(.custom("Lato-Bold", fixedSize: 11.5))
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func next() {
        if step + 1 < store.sample.count {
            step += 1
        } else {
            choosing = true
        }
    }

    private func back() {
        if step > 0 { step -= 1 }
    }

    /// The card on screen, for feedback notes.
    private func noteShown() {
        let sample: [SampleCard] = store.sample
        store.sampleShown = sample.isEmpty ? nil : sample[min(step, sample.count - 1)]
    }
}

/// Where onboarding's question, card and answers go: the answers near the bottom of the screen, the card just
/// above them (as high as the edition's card, less the answers' room), the question above the card.
private struct OnboardingPlace {
    let buttonsTop: Double
    let cardTop: Double
    let questionHeight: Double = 76

    init(screen: ScreenSize, bottom: Double) {
        // Clear of the feedback button in the corner.
        buttonsTop = screen.height - max(bottom, 12) - 30 - RatingButtons.height
        cardTop = buttonsTop - 16 - Motion.cardHeight
    }
}

/// Darker at the top under the logo, and behind the question, card and answers.
private struct OnboardingShades: View {
    let screen: ScreenSize
    let top: Double
    let cardTop: Double

    var body: some View {
        let fadeTop: Double = max(0, cardTop - 200)
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [.black.opacity(0.62), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(width: screen.width, height: top + 150)
            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                .frame(width: screen.width, height: screen.height - fadeTop)
                .offset(y: fadeTop)
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The answers to "How interesting is this?": Very, Somewhat, Not really, the reader's own filled in. On
/// onboarding's cards and at the end of a story.
struct RatingButtons: View {
    let chosen: Rating?
    /// The buttons' accessibility identifiers: `id` and the rating ("rate-up").
    let id: String
    /// Other words for the answers ("How was today's edition?": Not great, OK, Great).
    var words: [Rating: String] = [:]
    let action: (Rating) -> Void

    static let height: Double = 48
    /// Not really on the left, Very on the right (the owner, Dec. 10, 2026).
    static let order: [Rating] = [.down, .meh, .up]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Self.order, id: \.self) { r in
                button(r)
            }
        }
    }

    private func button(_ r: Rating) -> some View {
        let on: Bool = chosen == r
        let ink: Color = on ? .white : Theme.buttonInk
        let fill: Color = on ? Theme.ink : .white
        let border: Color = on ? Theme.ink : Theme.buttonBorder
        return Button {
            action(r)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: Self.icon(r))
                    .font(.system(size: 13, weight: .semibold))
                Text(words[r] ?? r.label)
                    .font(TextStyle.button.font)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .background(fill, in: Capsule())
            .overlay(Capsule().strokeBorder(border, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(words[r] ?? r.label)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("\(id)-\(r.rawValue)")
    }

    static func icon(_ r: Rating) -> String {
        switch r {
        case .up: return "hand.thumbsup"
        case .meh: return "minus"
        case .down: return "hand.thumbsdown"
        }
    }
}

/// The same question at the end of a story, for two weeks after onboarding, less often as the app learns what
/// the reader likes (`Onboarding.asksAtEnd`). It stays once answered, showing the answer, which can be changed.
struct StoryRating: View {
    @Environment(EditionStore.self) private var store
    let story: Story

    var body: some View {
        if store.asksAtEnd(story) {
            let chosen: Rating? = store.rating(story)
            VStack(alignment: .leading, spacing: 0) {
                Text(OnboardingScreen.question)
                    .textStyle(.boxHeading, color: Theme.black)
                    .accessibilityAddTraits(.isHeader)
                Text(Self.line(chosen))
                    .textStyle(.byline, color: Theme.gray)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                    .padding(.bottom, 14)
                RatingButtons(chosen: chosen, id: "story-rate") { r in
                    store.rate(story, r, source: "story_end")
                }
            }
            .paperCard(padding: EdgeInsets(top: 20, leading: 22, bottom: 22, trailing: 22))
            .padding(.top, 16)
            .zIndex(1)
        }
    }

    static func line(_ r: Rating?) -> String {
        switch r {
        case nil: return "Your answer shapes your editions."
        case .up: return "Thanks. Your editions will bring more like this."
        case .meh: return "Thanks. Noted for your editions."
        case .down: return "Thanks. Your editions will bring fewer like this."
        }
    }
}
