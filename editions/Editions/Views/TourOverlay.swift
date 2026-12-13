import EditionsCore
import SwiftUI

// The first-run tutorial (EditionsCore's `Tour`; the owner's mockups, Dec. 11–13, 2026): one step or tip at a
// time, the rest of the screen dimmed, a spotlight on the part it's about, and a card saying what to do. A touch
// in the spotlight goes through to what's under it (the reader can try it); anywhere else in the dim, nothing.

/// The parts of the screen the tutorial points at, each marked where it's drawn (`tourTarget`).
enum TourTarget: Hashable {
    case rateButtons, counter, editionName, card, pills, rabbitHoleBack
    case photo(Int)
}

struct TourTargets: PreferenceKey {
    static let defaultValue: [TourTarget: Anchor<CGRect>] = [:]

    static func reduce(value: inout [TourTarget: Anchor<CGRect>], nextValue: () -> [TourTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    /// Marks this view as a part of the screen the tutorial can point at.
    func tourTarget(_ target: TourTarget) -> some View {
        anchorPreference(key: TourTargets.self, value: .bounds) { [target: $0] }
    }

    @ViewBuilder
    func tourTarget(_ target: TourTarget, if on: Bool) -> some View {
        if on {
            tourTarget(target)
        } else {
            self
        }
    }
}

private struct InStoryColumnKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Inside the story's column (not the card stretching open over it): its Save and Clip are the tip's.
    var inStoryColumn: Bool {
        get { self[InStoryColumnKey.self] }
        set { self[InStoryColumnKey.self] = newValue }
    }
}

/// Over everything (onboarding too): the step or tip on screen, if any.
struct TourOverlay: View {
    @Environment(EditionStore.self) private var store
    let targets: [TourTarget: Anchor<CGRect>]

    var body: some View {
        // Once there's nothing more to show, nothing to work out as the reader scrolls.
        if store.tour.isOver && store.tipShowing == nil {
            Color.clear
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        } else {
            layer
        }
    }

    private var layer: some View {
        GeometryReader { outer in
            let insets: EdgeInsets = outer.safeAreaInsets
            GeometryReader { proxy in
                TourLayer(rects: Self.resolve(targets, in: proxy), size: proxy.size, top: insets.top,
                          bottom: insets.bottom)
            }
            .ignoresSafeArea()
        }
    }

    private static func resolve(_ targets: [TourTarget: Anchor<CGRect>], in proxy: GeometryProxy) -> [TourTarget: CGRect] {
        var out: [TourTarget: CGRect] = [:]
        for (k, a) in targets { out[k] = proxy[a] }
        return out
    }
}

/// What's on screen: a step of the tour, or a tip.
private enum Showing: Equatable {
    case step(Tour.Step)
    case tip(Tour.Tip)
}

/// A tip waiting to show, and where its part of the screen is (so it waits for the page to stop).
private struct TipWait: Equatable {
    let tip: Tour.Tip
    let y: Int
}

private struct TourLayer: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    let rects: [TourTarget: CGRect]
    let size: CGSize
    let top: CGFloat
    let bottom: CGFloat
    /// The step or tip that has stayed wanted for a moment (so nothing flashes up mid-swipe).
    @State private var settled: Showing?
    @State private var recorded: Tour.Step?
    @State private var cardHeight: CGFloat = 250

    var body: some View {
        let want: Showing? = wanted
        let show: Showing? = settled == want ? want : nil
        let waiting: TipWait? = tipWaiting
        ZStack(alignment: .topLeading) {
            if let show {
                TourScene(showing: show, rects: rects, size: size, top: top, bottom: bottom, cardHeight: $cardHeight)
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .animation(.easeInOut(duration: 0.25), value: show)
        .task(id: want) {
            if want == nil {
                settled = nil
                return
            }
            if settled != nil {
                settled = want
                return
            }
            try? await Task.sleep(nanoseconds: 350_000_000)
            if !Task.isCancelled { settled = want }
        }
        .task(id: waiting) {
            // A tip shows once the page has been still for a moment with its part of the screen in view.
            guard let w = waiting else { return }
            try? await Task.sleep(nanoseconds: 700_000_000)
            if !Task.isCancelled { store.showTip(w.tip) }
        }
        .onChange(of: show) { _, now in
            if case .step(let s) = now, s != recorded {
                recorded = s
                store.tourShown(s)
            }
        }
        .onChange(of: tipHolds) { _, holds in
            guard !holds, let tip = store.tipShowing else { return }
            // Tapping the photo, or going back from The Rabbit Hole, is doing what the tip says.
            let did: Bool = (tip == .photos && motion.gallery != nil) || (tip == .rabbitHoleBack && !motion.inRabbitHole)
            store.closeTip(did ? "did" : "gone")
        }
        // Doing what the step shows: swiping to the next story, opening one.
        .onChange(of: motion.idx) { old, new in
            if old != new, !store.onboardingOpen, store.tour.step == .swipe { store.tourDid(.swiped) }
        }
        .onChange(of: motion.story?.id) { _, id in
            if id != nil, store.tour.step == .swipeUp { store.tourDid(.opened) }
        }
    }

    // MARK: - What to show

    private var wanted: Showing? {
        if let tip = store.tipShowing { return tipHolds ? .tip(tip) : nil }
        if let s = stepWanted { return .step(s) }
        return nil
    }

    /// The tour's step, where it can show now.
    private var stepWanted: Tour.Step? {
        if store.settingsOpen || (store.loading && (store.source == .demo || store.editionWaiting)) { return nil }
        if store.onboardingOpen {
            guard store.ratingCardsShown, let s = store.tour.showing(at: .onboarding) else { return nil }
            if s == .rate && rects[.rateButtons] == nil { return nil }
            return s
        }
        guard let s = store.tour.showing(at: .edition), store.kind.isMain, motion.isIdle, motion.count > 0,
              motion.idx < motion.count else { return nil }
        switch s {
        case .welcome: return s
        case .rate: return nil
        case .chosen: return rects[.counter] == nil ? nil : s
        case .swipe, .swipeUp: return rects[.card] == nil ? nil : s
        case .settings: return rects[.editionName] == nil ? nil : s
        }
    }

    /// In a story, at rest: the tip it's time for, if any.
    private var tipWaiting: TipWait? {
        guard store.tipShowing == nil, stepWanted == nil, storyOpen else { return nil }
        let tour: Tour = store.tour
        if motion.inRabbitHole, tour.wants(.rabbitHoleBack), let r = rects[.rabbitHoleBack], inView(r) {
            return TipWait(tip: .rabbitHoleBack, y: Int(r.minY / 6))
        }
        if tour.wants(.saveClip), let r = rects[.pills], r.minY > top + 30, r.maxY < size.height - bottom - 20 {
            return TipWait(tip: .saveClip, y: Int(r.minY / 6))
        }
        if tour.wants(.photos), let r = TourScene.photoRect(rects, size: size, top: top, bottom: bottom),
           r.height >= 280 {
            return TipWait(tip: .photos, y: Int(r.minY / 6))
        }
        return nil
    }

    /// The tip on screen still has its place: the story open, its part of the screen in view.
    private var tipHolds: Bool {
        guard let tip = store.tipShowing, storyOpen else { return false }
        switch tip {
        case .rabbitHoleBack:
            guard motion.inRabbitHole, let r = rects[.rabbitHoleBack] else { return false }
            return inView(r)
        case .saveClip:
            guard let r = rects[.pills] else { return false }
            return inView(r)
        case .photos:
            guard let r = TourScene.photoRect(rects, size: size, top: top, bottom: bottom) else { return false }
            return r.height >= 160
        }
    }

    private var storyOpen: Bool {
        motion.story != nil && motion.phase == .open && motion.gallery == nil && !motion.swiping
            && !store.onboardingOpen && !store.settingsOpen
    }

    private func inView(_ r: CGRect) -> Bool {
        r.minY > top && r.maxY < size.height - bottom
    }
}

/// The dim with its spotlight, the gesture shown in it, and the card.
private struct TourScene: View {
    @Environment(EditionStore.self) private var store
    let showing: Showing
    let rects: [TourTarget: CGRect]
    let size: CGSize
    let top: CGFloat
    let bottom: CGFloat
    @Binding var cardHeight: CGFloat

    var body: some View {
        let hole: CGRect? = spotlight
        let radius: CGFloat = holeRadius
        let corner: CGRect? = Feedback.enabled
            ? CGRect(x: size.width - 46, y: size.height - 62, width: 44, height: 44) : nil
        let shape = DimShape(hole: hole, radius: radius, corner: corner)
        ZStack(alignment: .topLeading) {
            shape
                .fill(Color(hex: 0x080A0E).opacity(0.74), style: FillStyle(eoFill: true))
                .contentShape(shape, eoFill: true)
                .onTapGesture {}
                .accessibilityHidden(true)
            if let hole {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.9), lineWidth: 2)
                    .frame(width: hole.width, height: hole.height)
                    .offset(x: hole.minX, y: hole.minY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                hint(in: hole)
            }
            placedCard(hole: hole)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    // MARK: - The spotlight

    private var spotlight: CGRect? {
        switch showing {
        case .step(.welcome): return nil
        case .step(.rate): return pad(rects[.rateButtons], 6)
        case .step(.chosen): return pad(rects[.counter], 7)
        case .step(.swipe), .step(.swipeUp): return pad(rects[.card], 4)
        case .step(.settings): return pad(rects[.editionName], 6)
        case .tip(.saveClip): return pad(rects[.pills], 8)
        case .tip(.rabbitHoleBack): return pad(rects[.rabbitHoleBack], 4)
        case .tip(.photos):
            guard let r = Self.photoRect(rects, size: size, top: top, bottom: bottom) else { return nil }
            // Room for the card above it.
            let minTop: CGFloat = top + 8 + cardHeight + 18
            let y: CGFloat = max(r.minY, minTop)
            return CGRect(x: r.minX + 2, y: y, width: r.width - 4, height: max(80, r.maxY - y - 8))
        }
    }

    private var holeRadius: CGFloat {
        switch showing {
        case .step(.rate): return 30
        case .step(.chosen), .step(.settings): return 13
        case .tip(.saveClip): return 24
        case .tip(.photos): return 20
        default: return Theme.cardRadius + 4
        }
    }

    private func pad(_ r: CGRect?, _ by: CGFloat) -> CGRect? {
        r?.insetBy(dx: -by, dy: -by)
    }

    /// The part of the photo with the most room on screen, if any.
    static func photoRect(_ rects: [TourTarget: CGRect], size: CGSize, top: CGFloat, bottom: CGFloat) -> CGRect? {
        var best: CGRect?
        for (k, r) in rects {
            guard case .photo(_) = k else { continue }
            let y0: CGFloat = max(r.minY, top)
            let y1: CGFloat = min(r.maxY, size.height - bottom)
            guard y1 > y0 else { continue }
            let seen = CGRect(x: r.minX, y: y0, width: r.width, height: y1 - y0)
            if seen.height > (best?.height ?? 0) { best = seen }
        }
        return best
    }

    // MARK: - The gesture

    @ViewBuilder
    private func hint(in r: CGRect) -> some View {
        switch showing {
        case .step(.swipe):
            TouchHint(from: CGPoint(x: r.maxX - 56, y: r.midY), to: CGPoint(x: r.minX + 56, y: r.midY))
        case .step(.swipeUp):
            TouchHint(from: CGPoint(x: r.midX, y: r.maxY - 50), to: CGPoint(x: r.midX, y: r.minY + 50))
        case .tip(.photos):
            TapHint(at: CGPoint(x: r.midX, y: r.midY))
        default:
            EmptyView()
        }
    }

    // MARK: - The card

    @ViewBuilder
    private func placedCard(hole: CGRect?) -> some View {
        let width: CGFloat = min(350, size.width - 40)
        let x0: CGFloat = (size.width - width) / 2
        let card = CoachCard(showing: showing, caret: caret(hole: hole, x0: x0, width: width))
            .frame(width: width)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in cardHeight = h }
        if let hole {
            if above(hole) {
                card
                    .frame(width: size.width, height: max(0, hole.minY - 14), alignment: .bottom)
            } else {
                card
                    .frame(width: size.width, alignment: .top)
                    .offset(y: hole.maxY + 14)
            }
        } else {
            card
                .frame(width: size.width, height: size.height, alignment: .center)
        }
    }

    private func above(_ hole: CGRect) -> Bool {
        if case .tip(.photos) = showing { return true }
        return hole.midY > size.height * 0.5
    }

    private func caret(hole: CGRect?, x0: CGFloat, width: CGFloat) -> Caret? {
        guard let hole else { return nil }
        let x: CGFloat = min(width - 26, max(26, hole.midX - x0))
        return Caret(x: x, down: above(hole))
    }
}

/// The screen dimmed, with holes for the spotlight and the feedback button.
private struct DimShape: Shape {
    var hole: CGRect?
    var radius: CGFloat
    var corner: CGRect?

    func path(in rect: CGRect) -> Path {
        var p = Path(rect)
        if let hole {
            p.addRoundedRect(in: hole, cornerSize: CGSize(width: radius, height: radius), style: .continuous)
        }
        if let corner { p.addEllipse(in: corner) }
        return p
    }
}

/// The small point on the card's edge, toward the spotlight.
private struct Caret: Equatable {
    let x: CGFloat
    let down: Bool
}

// MARK: - The card

/// The mockup's coach card: a kicker, a heading, what to know, and its buttons (with the tour's dots).
private struct CoachCard: View {
    @Environment(EditionStore.self) private var store
    let showing: Showing
    let caret: Caret?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(kicker.uppercased())
                .font(.custom("Lato-Bold", fixedSize: 11))
                .tracking(0.8)
                .foregroundStyle(Theme.gray)
            Text(title)
                .font(.custom("PTSerif-Bold", fixedSize: 23))
                .foregroundStyle(Theme.black)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("tour-title")
            TourContent(showing: showing)
            buttons
                .padding(.top, 4)
        }
        .padding(EdgeInsets(top: 18, leading: 18, bottom: 14, trailing: 18))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: caret?.down == true ? .bottomLeading : .topLeading) {
            ZStack(alignment: caret?.down == true ? .bottomLeading : .topLeading) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.paper)
                if let caret {
                    Rectangle()
                        .fill(Theme.paper)
                        .frame(width: 16, height: 16)
                        .rotationEffect(.degrees(45))
                        .offset(x: caret.x - 8, y: caret.down ? 7 : -7)
                }
            }
            .shadow(color: .black.opacity(0.4), radius: 17, y: 14)
        }
        .accessibilityElement(children: .contain)
    }

    private var buttons: some View {
        HStack(spacing: 12) {
            if let second = secondary {
                Button(second.label, action: second.action)
                    .buttonStyle(.plain)
                    .font(.custom("Lato-Bold", fixedSize: 14))
                    .foregroundStyle(Theme.gray)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("tour-secondary")
            }
            Spacer(minLength: 0)
            if let dots {
                Dots(at: dots.at, of: dots.of)
            }
            Spacer(minLength: 0)
            Button(action: primary.action) {
                Text(primary.label)
                    .font(.custom("Lato-Bold", fixedSize: 15))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .frame(minWidth: 96, minHeight: 44)
                    .background(Theme.readFill, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("tour-primary")
        }
    }

    private var kicker: String {
        switch showing {
        case .step(.welcome): return "Welcome to Editions"
        case .step: return "Quick tour"
        case .tip: return "Tip"
        }
    }

    private var title: String {
        switch showing {
        case .step(.welcome): return "Today’s news, in two short editions"
        case .step(.rate): return "What interests you?"
        case .step(.chosen): return "How stories are picked"
        case .step(.swipe): return "Swipe for the next story"
        case .step(.swipeUp): return "Swipe up to read"
        case .step(.settings): return "Change when editions come"
        case .tip(.photos): return "A closer look at photos"
        case .tip(.saveClip): return "Save it, or clip it"
        case .tip(.rabbitHoleBack): return "Find your way back"
        }
    }

    private struct Action {
        let label: String
        let action: () -> Void
    }

    private var primary: Action {
        switch showing {
        case .step(.welcome): return Action(label: "Show me") { store.tourNext() }
        case .step(let s): return Action(label: store.tour.isLast(s) ? "Start reading" : "Next") { store.tourNext() }
        case .tip: return Action(label: "Got it") { store.closeTip("got_it") }
        }
    }

    private var secondary: Action? {
        switch showing {
        case .step(.welcome): return Action(label: "Skip the tour") { store.tourSkip() }
        case .step: return Action(label: "Skip tour") { store.tourSkip() }
        case .tip: return Action(label: "No more tips") { store.noMoreTips() }
        }
    }

    private var dots: (at: Int, of: Int)? {
        guard case .step(let s) = showing else { return nil }
        return store.tour.dots(for: s)
    }
}

private struct Dots: View {
    let at: Int
    let of: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...max(1, of), id: \.self) { j in
                Circle()
                    .fill(j == at ? Color(hex: 0x141414) : Theme.buttonBorder)
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(at) of \(of)")
    }
}

// MARK: - What each card says

private struct TourContent: View {
    @Environment(EditionStore.self) private var store
    let showing: Showing

    var body: some View {
        switch showing {
        case .step(.welcome):
            Para("Each morning and afternoon, Editions picks stories from the Daily News for you. Here’s a one-minute look at how it works.")
            WelcomeEditions()
        case .step(.rate):
            Para(rateLine)
            VStack(alignment: .leading, spacing: 6) {
                LegendRow(icon: RatingButtons.icon(.down), bold: "Not really", rest: " · fewer like this")
                LegendRow(icon: RatingButtons.icon(.meh), bold: "Somewhat", rest: " · about the same")
                LegendRow(icon: RatingButtons.icon(.up), bold: "Very", rest: " · more like this")
            }
        case .step(.chosen):
            Slots()
            VStack(alignment: .leading, spacing: 6) {
                SwatchRow(fill: Theme.ink, border: Theme.ink, bold: "First,",
                          rest: " the top three stories on adn.com’s homepage that you haven’t read.")
                SwatchRow(fill: Theme.savedFill, border: Theme.savedBorder, bold: "Then",
                          rest: " any story you saved for later.")
                SwatchRow(fill: .white, border: Theme.ink, bold: "The rest",
                          rest: " are picked for you, from your ratings and reading and our editors’ order.")
            }
            Note("Only stories from the last three days. A story you’ve read never comes back.")
        case .step(.swipe):
            Para("Swipe left for the next story in your edition, and right to go back one. Try it now.")
        case .step(.swipeUp):
            Para("Or just tap the card. The story opens over its photo.")
        case .step(.settings):
            Para("Tap \(store.title) at the top to open Your editions.")
            SettingsPanel(schedule: store.schedule)
            Para("Get two editions a day, or one Daily Edition. Set the times and reminders, or rate a new set of stories.")
        case .tip(.photos):
            VStack(alignment: .leading, spacing: 8) {
                NumberedRow(n: 1, bold: "Tap", rest: " a photo to see all of it.")
                NumberedRow(n: 2, bold: "Pinch", rest: " to zoom in and look around.")
                NumberedRow(n: 3, bold: "Tap", rest: " again to go back to the story.")
            }
        case .tip(.saveClip):
            VStack(alignment: .leading, spacing: 8) {
                PillRow(icon: "bookmark", fill: Theme.savedFill, border: Theme.savedBorder, ink: Theme.savedInk,
                        bold: "Save for later",
                        rest: " brings it back once in your next edition, and keeps it in your Saved Edition until you’ve read it.")
                PillRow(icon: "paperclip", fill: Theme.clipFill, border: Theme.clipInk, ink: Theme.clipInk,
                        bold: "Clip", rest: " keeps it in your Clippings Edition for good.")
            }
            Note("Both work without a connection.")
        case .tip(.rabbitHoleBack):
            Para("This story isn’t in your edition. Tap \(backLabel), or read to the end, and you’ll go on to the next story in your edition.")
        }
    }

    private var rateLine: String {
        let n: Int = store.sample.count
        let some: String = n > 1 ? "Rate \(n) of today’s stories." : "Rate today’s stories."
        return some + " There are no wrong answers: each one tunes what your editions bring."
    }

    /// As on the Rabbit Hole's card: "Back to your Late Edition".
    private var backLabel: String {
        store.kind.isMain ? "Back to your \(store.title)" : "Back to \(store.title)"
    }
}

private struct Para: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.custom("Lato-Regular", fixedSize: 15.5))
            .lineSpacing(4)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct Note: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.custom("Lato-Regular", fixedSize: 13))
            .lineSpacing(3)
            .foregroundStyle(Theme.gray)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Bold words, then the rest, in the card's text.
private func boldThen(_ bold: String, _ rest: String) -> Text {
    var a = AttributedString(bold)
    a.font = Font.custom("Lato-Bold", fixedSize: 14.5)
    var b = AttributedString(rest)
    b.font = Font.custom("Lato-Regular", fixedSize: 14.5)
    let both: AttributedString = a + b
    return Text(both)
}

private struct LegendRow: View {
    let icon: String
    let bold: String
    let rest: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.buttonInk)
                .frame(width: 30, height: 30)
                .background(Color.white, in: Circle())
                .overlay(Circle().strokeBorder(Theme.buttonBorder, lineWidth: 1))
                .accessibilityHidden(true)
            boldThen(bold, rest)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct SwatchRow: View {
    let fill: Color
    let border: Color
    let bold: String
    let rest: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 3)
                .fill(fill)
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(border, lineWidth: 1.5))
                .frame(width: 12, height: 12)
                .padding(.top, 4)
                .accessibilityHidden(true)
            boldThen(bold, rest)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct NumberedRow: View {
    let n: Int
    let bold: String
    let rest: String

    var body: some View {
        HStack(spacing: 10) {
            Text("\(n)")
                .font(.custom("Lato-Bold", fixedSize: 13))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Theme.ink, in: Circle())
                .accessibilityHidden(true)
            boldThen(bold, rest)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct PillRow: View {
    let icon: String
    let fill: Color
    let border: Color
    let ink: Color
    let bold: String
    let rest: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(ink)
                .frame(width: 30, height: 30)
                .background(fill, in: Circle())
                .overlay(Circle().strokeBorder(border, lineWidth: 1))
                .accessibilityHidden(true)
            boldThen(bold, rest)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The two editions, side by side, on the welcome.
private struct WelcomeEditions: View {
    var body: some View {
        HStack(spacing: 8) {
            box("EARLY EDITION", "Mornings", "7 to 11 a.m.")
            box("LATE EDITION", "Afternoons", "3 to 7 p.m.")
        }
        .accessibilityElement(children: .combine)
    }

    private func box(_ kicker: String, _ when: String, _ hours: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(kicker)
                .font(.custom("Lato-Bold", fixedSize: 11))
                .tracking(0.6)
                .foregroundStyle(Theme.gray)
            Text(when)
                .font(.custom("PTSerif-Bold", fixedSize: 18))
                .foregroundStyle(Theme.black)
            Text(hours)
                .font(.custom("Lato-Regular", fixedSize: 13))
                .foregroundStyle(Theme.gray)
        }
        .padding(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.rule, lineWidth: 1))
    }
}

/// An edition's order, as places: the top three, a saved story, then the rest.
private struct Slots: View {
    var body: some View {
        HStack(spacing: 5) {
            ForEach(1...3, id: \.self) { n in
                Text("\(n)")
                    .font(.custom("Lato-Bold", fixedSize: 13))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(Theme.ink, in: RoundedRectangle(cornerRadius: 6))
            }
            Image(systemName: "bookmark.fill")
                .font(.system(size: 13))
                .foregroundStyle(Theme.savedInk)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(Theme.savedFill, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.savedBorder, lineWidth: 1.5))
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Theme.ink, lineWidth: 1.5)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 6))
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Your editions, small: the reader's own plan, times and reminders.
private struct SettingsPanel: View {
    let schedule: EditionSchedule

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                segment("Two a day", on: schedule.plan == .two)
                segment("One a day", on: schedule.plan == .daily)
            }
            .padding(3)
            .background(Color(hex: 0xEFEFEC), in: RoundedRectangle(cornerRadius: 9))
            ForEach(schedule.editions.map { $0.edition }, id: \.self) { e in
                row(e.title, Self.clock(schedule.time(of: e)))
            }
            HStack {
                Text("Reminders")
                Spacer(minLength: 8)
                Capsule()
                    .fill(schedule.reminders.isEmpty ? Theme.buttonBorder : Theme.ink)
                    .frame(width: 36, height: 22)
                    .overlay(alignment: schedule.reminders.isEmpty ? .leading : .trailing) {
                        Circle().fill(Color.white).frame(width: 18, height: 18).padding(2)
                    }
            }
            .font(.custom("Lato-Regular", fixedSize: 14))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 4)
        }
        .padding(10)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.rule, lineWidth: 1))
        .accessibilityHidden(true)
    }

    private func segment(_ label: String, on: Bool) -> some View {
        Text(label)
            .font(.custom("Lato-Bold", fixedSize: 13))
            .foregroundStyle(on ? Theme.black : Theme.gray)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background {
                if on {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.15), radius: 1.5, y: 1)
                }
            }
    }

    private func row(_ name: String, _ time: String) -> some View {
        HStack {
            Text(name)
            Spacer(minLength: 8)
            Text(time).font(.custom("Lato-Bold", fixedSize: 14))
        }
        .font(.custom("Lato-Regular", fixedSize: 14))
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 4)
    }

    /// Minutes after midnight as "7:00 a.m.".
    static func clock(_ minutes: Int) -> String {
        let h24: Int = minutes / 60
        let m: Int = minutes % 60
        let h: Int = h24 % 12 == 0 ? 12 : h24 % 12
        let mm: String = m < 10 ? "0\(m)" : "\(m)"
        return "\(h):\(mm) " + (h24 < 12 ? "a.m." : "p.m.")
    }
}

// MARK: - The gestures

/// The UI tests' `-still`: the hints hold still, so the app settles between steps.
private let hintsHoldStill: Bool = ProcessInfo.processInfo.arguments.contains("-still")

/// A finger on the glass: a white dot with a ring.
private struct Fingertip: View {
    var body: some View {
        ZStack {
            Circle().fill(Color.white).frame(width: 22, height: 22)
            Circle().strokeBorder(Color.white.opacity(0.6), lineWidth: 2).frame(width: 40, height: 40)
        }
        .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
    }
}

/// A finger moving from one point to another, over and over (still, with Reduce Motion).
private struct TouchHint: View {
    @Environment(\.accessibilityReduceMotion) private var still
    let from: CGPoint
    let to: CGPoint

    var body: some View {
        let frozen: Bool = still || hintsHoldStill
        TimelineView(.animation(minimumInterval: nil, paused: frozen)) { context in
            let t: Double = frozen ? 0.45 : Self.phase(context.date)
            let p: Double = min(1, t / 0.7)
            let e: Double = p * p * (3 - 2 * p)
            let x: CGFloat = from.x + (to.x - from.x) * CGFloat(e)
            let y: CGFloat = from.y + (to.y - from.y) * CGFloat(e)
            Fingertip()
                .position(x: x, y: y)
                .opacity(frozen ? 1 : Self.alpha(t))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func phase(_ date: Date) -> Double {
        date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.8) / 1.8
    }

    static func alpha(_ t: Double) -> Double {
        if t < 0.1 { return t / 0.1 }
        if t > 0.75 { return max(0, 1 - (t - 0.75) / 0.15) }
        return 1
    }
}

/// A tap, over and over: the dot with a ring growing out of it.
private struct TapHint: View {
    @Environment(\.accessibilityReduceMotion) private var still
    let at: CGPoint

    var body: some View {
        let frozen: Bool = still || hintsHoldStill
        TimelineView(.animation(minimumInterval: nil, paused: frozen)) { context in
            let t: Double = frozen ? 0.3 : TouchHint.phase(context.date)
            ZStack {
                Circle()
                    .strokeBorder(Color.white.opacity(0.7 * (1 - t)), lineWidth: 2)
                    .frame(width: 22 + 50 * CGFloat(t), height: 22 + 50 * CGFloat(t))
                Circle().fill(Color.white).frame(width: 22, height: 22)
            }
            .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
            .position(x: at.x, y: at.y)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
