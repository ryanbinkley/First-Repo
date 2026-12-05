import EditionsCore
import SwiftUI

/// An edition: one story per page, swiped sideways, each over its photo, with the masthead on top. Tapping a
/// story's card opens the story. (Swiping up into the story, as in the mockup, comes with its scroll into the
/// story: a drag gesture over the whole page can block the sideways swipe on iOS 18.) After the last story,
/// the edition's end.
struct EditionView: View {
    @Environment(EditionStore.self) private var store
    @State private var open: Story?

    var body: some View {
        @Bindable var store = store
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            let screen = ScreenSize(width: outer.size.width + insets.leading + insets.trailing,
                                    height: outer.size.height + insets.top + insets.bottom)
            ZStack(alignment: .top) {
                TabView(selection: $store.page) {
                    ForEach(Array(store.stories.enumerated()), id: \.element.id) { index, story in
                        EditionPage(story: story, index: index, screen: screen) { open = story }
                            .tag(index)
                    }
                    EditionEnd(screen: screen)
                        .tag(store.stories.count)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .id(store.edition)
                Masthead(edition: store.title, top: insets.top)
                if store.loading && store.source == .demo {
                    Loading()
                        .transition(.opacity)
                }
                #if DEBUG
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

/// adn.com's masthead (its logo) with "Editions" beside it, over the photo, and the edition's name under it.
struct Masthead: View {
    let edition: String
    let top: CGFloat

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                // adn.com's logo is 600 by 44 pixels: 200 points wide, pixel for pixel on a 3x screen.
                Image("ADNLogo")
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 200)
                    .alignmentGuide(.lastTextBaseline) { d in d[.bottom] }
                    .accessibilityLabel("Anchorage Daily News")
                Text("Editions")
                    .font(.custom("Lato-Regular", fixedSize: 19))
            }
            Text(edition.uppercased())
                .font(TextStyle.label.font)
                .tracking(0.6)
                .foregroundStyle(.white.opacity(0.85))
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.4), radius: 6)
        .padding(.top, top + 6)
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
        // The pager lays pages out in the safe area; without this the page sits 16 points low and the card
        // 24 points from the bottom instead of 40.
        .ignoresSafeArea()
    }
}

/// The edition card, as in the mockup, in adn.com's type: section, headline, summary (two lines), a rule,
/// reading time and photos, then Save, Clip and Read. Every card is at least 300 points tall (262 without
/// a summary), so neighbours line up.
struct EditionCard: View {
    let story: Story
    let index: Int
    let open: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(text: story.kicker)
            StyledLabel(text: story.title, style: .cardHeadline, color: Theme.ink,
                        identifier: "story-title-\(index)")
                // Taps go to the card, which opens the story.
                .allowsHitTesting(false)
                .padding(.top, 8)
            if !story.dek.isEmpty {
                Text(story.dek)
                    .textStyle(.dek, color: Theme.ink)
                    .lineLimit(2)
                    .padding(.top, 8)
            }
            Spacer(minLength: 0)
            Rectangle()
                .fill(Theme.rule)
                .frame(height: 1)
                .padding(.top, 12)
            Text(meta)
                .textStyle(.byline, color: Theme.gray)
                .lineLimit(1)
                .padding(.top, 8)
            CardButtons(story: story, open: open)
                .padding(.top, 12)
        }
        .padding(EdgeInsets(top: 18, leading: 18, bottom: 16, trailing: 18))
        // Never taller than it needs (without fixedSize, the Spacer stretches the card up the whole screen).
        .frame(minHeight: story.dek.isEmpty ? 262 : 300, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
    }

    /// As in the mockup: "4 min read · 3 photos".
    private var meta: String {
        let n = story.imgs.count
        return "\(story.mins) min read" + (n > 0 ? " · \(n) " + (n == 1 ? "photo" : "photos") : "")
    }
}

/// The card's buttons, as in the mockup: Save (gold once saved), Clip (a paperclip, blue once clipped) and
/// Read.
struct CardButtons: View {
    @Environment(EditionStore.self) private var store
    let story: Story
    let open: () -> Void

    var body: some View {
        let saved = store.isSaved(story), clipped = store.isClipped(story)
        HStack(spacing: 8) {
            Button { store.toggleSave(story) } label: {
                Label(saved ? "Saved" : "Save", systemImage: saved ? "bookmark.fill" : "bookmark")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(CardButtonStyle(fill: saved ? Theme.savedFill : .white,
                                         border: saved ? Theme.savedBorder : Theme.buttonBorder,
                                         ink: saved ? Theme.savedInk : Theme.buttonInk))
            .accessibilityLabel(saved ? "Saved. Take it out of your Saved Edition" : "Save to your Saved Edition")
            Button { store.toggleClip(story) } label: {
                Image(systemName: "paperclip")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(CardButtonStyle(fill: clipped ? Theme.clipFill : .white,
                                         border: clipped ? Theme.clipInk : Theme.buttonBorder,
                                         ink: clipped ? Theme.clipInk : Theme.buttonInk))
            .accessibilityLabel(clipped ? "Clipped. Take it out of your Clippings Edition" : "Clip to your Clippings Edition")
            Button(action: open) {
                HStack(spacing: 6) {
                    Text("Read")
                    Image(systemName: "arrow.right")
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(CardButtonStyle(fill: Theme.readFill, border: Theme.readFill, ink: .white))
            .accessibilityLabel("Read the story")
        }
        .labelStyle(.titleAndIcon)
    }
}

/// A rounded button on a card: 10-point corners, a hairline border, Lato bold.
struct CardButtonStyle: ButtonStyle {
    let fill: Color
    let border: Color
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(TextStyle.button.font)
            .foregroundStyle(ink)
            .background(fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(border, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The end of an edition: where to go next.
struct EditionEnd: View {
    @Environment(EditionStore.self) private var store
    let screen: ScreenSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Kicker(text: store.title)
            StyledLabel(text: store.stories.isEmpty ? "Nothing here yet." : "That’s the \(store.title).",
                        style: .listHeading, color: Theme.black)
            Text("Swipe back to look again, or go on:")
                .textStyle(.byline, color: Theme.gray)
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
                .textStyle(.byline, color: Theme.gray)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
        .paperCard()
        .padding(.horizontal, Theme.sideMargin)
        .padding(.bottom, 40)
        .frame(width: screen.width, height: screen.height, alignment: .bottom)
        .background(Color.black)
        .ignoresSafeArea()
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
            .font(TextStyle.listItem.variant(bold: true, italic: false).font)
            .foregroundStyle(Theme.link)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
