import EditionsCore
import SwiftUI

/// An edition: one story per page, swiped sideways, each over its photo, with the masthead on top. Tapping a
/// story's card opens the story. (Swiping up into the story, as in the mockup, comes with its scroll into the
/// story: a drag gesture over the whole page can block the sideways swipe on iOS 18.) After the last story,
/// the edition's end.
struct EditionView: View {
    @Environment(EditionStore.self) private var store
    @State private var page = 0
    @State private var open: Story?

    var body: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            let screen = ScreenSize(width: outer.size.width + insets.leading + insets.trailing,
                                    height: outer.size.height + insets.top + insets.bottom)
            ZStack(alignment: .top) {
                TabView(selection: $page) {
                    ForEach(Array(store.stories.enumerated()), id: \.element.id) { index, story in
                        EditionPage(story: story, index: index, screen: screen) { open = story }
                            .tag(index)
                    }
                    EditionEnd(screen: screen)
                        .tag(store.stories.count)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                Masthead(edition: store.title, top: insets.top)
                if store.loading && store.source == .demo {
                    Loading()
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.3), value: store.loading)
            .ignoresSafeArea()
        }
        .background(Color.black)
        .fullScreenCover(item: $open) { story in
            StoryView(story: story) { open = nil }
                .environment(store)
                .preferredColorScheme(.dark)
        }
        .onChange(of: store.stories.map(\.id)) {
            page = 0
        }
    }
}

/// The first launch, while adn.com's feed comes in.
struct Loading: View {
    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
                .tint(.white)
            Text("Getting today’s stories…")
                .font(.system(.subheadline))
                .foregroundStyle(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .accessibilityElement(children: .combine)
    }
}

/// "Anchorage Daily News Editions" over the photo, with the edition's name under it.
struct Masthead: View {
    let edition: String
    let top: CGFloat

    var body: some View {
        VStack(spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Anchorage Daily News")
                    .font(.system(size: 23, weight: .semibold, design: .serif))
                Text("Editions")
                    .font(.system(size: 19))
            }
            Kicker(text: edition, color: .white.opacity(0.85))
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.4), radius: 6)
        .padding(.top, top + 4)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity)
        .background(LinearGradient(colors: [.black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom))
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// One story on the edition: its photo, and its card 40 points above the bottom of the screen.
struct EditionPage: View {
    let story: Story
    let index: Int
    let screen: ScreenSize
    let open: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            PhotoView(photo: story.imgs.first, screen: screen)
            EditionCard(story: story, index: index, open: open)
                .padding(.horizontal, Theme.sideMargin)
                .padding(.bottom, 40)
        }
        .frame(width: screen.width, height: screen.height)
    }
}

/// The edition card: section, headline, summary, byline, and the Save and Clip buttons.
struct EditionCard: View {
    let story: Story
    let index: Int
    let open: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Kicker(text: story.kicker)
                Spacer()
                SaveClipButtons(story: story)
            }
            Text(story.title)
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("story-title-\(index)")
                .accessibilityAction(named: "Read the story", open)
            if !story.dek.isEmpty {
                Text(story.dek)
                    .font(.system(.subheadline))
                    .foregroundStyle(Theme.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Text(byline)
                .font(.system(.caption))
                .foregroundStyle(Theme.muted)
        }
        // 300 points with its padding, as in the mockup, or taller for large text; never more than it needs
        // (without fixedSize, the Spacer stretches the card up the whole screen).
        .frame(minHeight: 300 - 50, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
        .paperCard()
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
    }

    private var byline: String {
        [story.byline, story.mins > 0 ? "\(story.mins) min read" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// Save (to the Saved Edition) and Clip (to the Clippings Edition).
struct SaveClipButtons: View {
    @Environment(EditionStore.self) private var store
    let story: Story

    var body: some View {
        let saved = store.isSaved(story), clipped = store.isClipped(story)
        HStack(spacing: 14) {
            Button { store.toggleSave(story) } label: {
                Image(systemName: saved ? "bookmark.fill" : "bookmark")
            }
            .accessibilityLabel(saved ? "Saved. Take it out of your Saved Edition" : "Save to your Saved Edition")
            Button { store.toggleClip(story) } label: {
                Image(systemName: clipped ? "scissors.circle.fill" : "scissors")
            }
            .accessibilityLabel(clipped ? "Clipped. Take it out of your Clippings Edition" : "Clip to your Clippings Edition")
        }
        .font(.system(.body))
        .foregroundStyle(Theme.link)
        .buttonStyle(.plain)
    }
}

/// The end of an edition: where to go next.
struct EditionEnd: View {
    @Environment(EditionStore.self) private var store
    let screen: ScreenSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Kicker(text: store.title)
            Text(store.stories.isEmpty ? "Nothing here yet." : "That’s the \(store.title).")
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("Swipe back to look again, or go on:")
                .font(.system(.subheadline))
                .foregroundStyle(Theme.body)
            if store.kind != .moreOfToday {
                endButton("More of today") { store.showMoreOfToday() }
            }
            if store.kind != .saved {
                endButton("Your Saved Edition (\(store.savedCount))") { store.showSaved() }
            }
            if store.kind != .clippings {
                endButton("Your Clippings Edition (\(store.clippingsCount))") { store.showClippings() }
            }
            if store.kind != .morning {
                endButton("Back to the Morning Edition") { store.startMorning() }
            }
            Text(sourceNote)
                .font(.system(.footnote))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
        .paperCard()
        .padding(.horizontal, Theme.sideMargin)
        .padding(.bottom, 40)
        .frame(width: screen.width, height: screen.height, alignment: .bottom)
        .background(Color.black)
    }

    /// Where the stories came from.
    private var sourceNote: String {
        switch store.source {
        case .demo where store.offline:
            return "These are made-up demo stories: the app couldn’t reach adn.com. It will try again when you come back to it."
        case .demo:
            return "These are made-up demo stories."
        case .live(let date):
            return "Stories from adn.com, updated \(Self.stamp(date))."
        case .saved(let date):
            return "Stories from adn.com, updated \(Self.stamp(date)). The app can’t reach adn.com right now."
        }
    }

    /// "at 6:42 AM" today, "Dec 3 at 6:42 AM" before.
    private static func stamp(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        if Calendar.current.isDateInToday(date) { return "at \(time)" }
        return date.formatted(.dateTime.month(.abbreviated).day()) + " at " + time
    }

    private func endButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "chevron.right")
                    .accessibilityHidden(true)
            }
            .font(.system(.body, weight: .semibold))
            .foregroundStyle(Theme.link)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
