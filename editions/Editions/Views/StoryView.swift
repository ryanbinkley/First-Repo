import EditionsCore
import SwiftUI

/// A story: its photos stay behind while the text scrolls over them in paper cards. Between passages, a gap the
/// height of the screen (less `nextAt`) lets the next photo show. At the end, the author card, then The Rabbit
/// Hole. Pulling down past the top goes back to the edition, as in the mockup (no close button).
///
/// The type is adn.com's (see `TextStyle`). Still to come: the mockup's lead from the edition card, the photo's
/// zoom-out in the gaps and the rest at The Rabbit Hole.
struct StoryView: View {
    @Environment(EditionStore.self) private var store
    @State private var story: Story
    @State private var photoIndex = 0
    @State private var gapTops: [Int: Double] = [:]
    @State private var closing = false
    let onClose: () -> Void

    init(story: Story, onClose: @escaping () -> Void) {
        _story = State(initialValue: story)
        self.onClose = onClose
    }

    var body: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            let screen = ScreenSize(width: outer.size.width + insets.leading + insets.trailing,
                                    height: outer.size.height + insets.top + insets.bottom)
            ZStack {
                PhotoView(photo: photo(photoIndex), screen: screen)
                    .id(photoIndex)
                    .transition(.opacity)
                ScrollView {
                    StoryColumn(story: story, screen: screen, gapMoved: { k, top in
                        gapTops[k] = top
                        updatePhoto(screenHeight: screen.height)
                    }, openStory: openStory)
                }
                .id(story.id)
                .scrollIndicators(.hidden)
                .onScrollGeometryChange(for: Double.self) { geo in
                    Double(geo.contentOffset.y + geo.contentInsets.top)
                } action: { _, pulled in
                    if pulled < -90 { close() }
                }
                .onScrollGeometryChange(for: Double.self) { geo in
                    Double((geo.contentOffset.y + geo.containerSize.height / 2) / max(1, geo.contentSize.height))
                } action: { _, progress in
                    store.readProgress(story, progress)
                }
                // The top of the screen darkens, so text passing under the status bar fades out rather than
                // running into it.
                VStack(spacing: 0) {
                    LinearGradient(stops: [.init(color: .black.opacity(0.85), location: 0),
                                           .init(color: .black.opacity(0.55), location: 0.45),
                                           .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: insets.top + 56)
                    Spacer(minLength: 0)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .animation(.easeInOut(duration: 0.45), value: photoIndex)
            .ignoresSafeArea()
        }
        .background(Color.black)
        .accessibilityAction(.escape) { close() }
    }

    private func photo(_ k: Int) -> Photo? {
        story.imgs.indices.contains(k) ? story.imgs[k] : story.imgs.first
    }

    /// The photo behind is the one whose gap has come a quarter of the way up the screen.
    private func updatePhoto(screenHeight: Double) {
        let shown = gapTops.filter { $0.value < screenHeight * 0.75 }.map(\.key).max() ?? 0
        if shown != photoIndex { photoIndex = shown }
    }

    private func openStory(_ next: Story) {
        gapTops = [:]
        photoIndex = 0
        story = next
    }

    private func close() {
        guard !closing else { return }
        closing = true
        onClose()
    }
}

/// The scrolling column: the story card (heading and opening paragraphs), the text in passages with gaps for
/// the photos and their captions, the author card and The Rabbit Hole.
private struct StoryColumn: View {
    let story: Story
    let screen: ScreenSize
    let gapMoved: (Int, Double) -> Void
    let openStory: (Story) -> Void

    var body: some View {
        let geometry = StoryGeometry(screen: screen)
        let passages = Self.passages(story)
        VStack(spacing: 0) {
            Color.clear.frame(height: FrameLayout.story(screen).cardTop)
            ForEach(passages.indices, id: \.self) { k in
                StoryCard(story: k == 0 ? story : nil, paragraphs: passages[k])
                    .zIndex(1)
                if k < passages.count - 1 {
                    PhotoGap(photo: story.imgs.indices.contains(k) ? story.imgs[k] : nil, screen: screen,
                             height: geometry.gapTotal) { top in
                        // Each photo has its gap: the lead photo's comes after the opening, so it shows
                        // again there, whole.
                        gapMoved(k, top)
                    }
                }
            }
            if let author = story.author, !author.people.isEmpty {
                AuthorCardView(card: author)
                    .padding(.top, 16)
                    .zIndex(1)
            }
            Color.clear.frame(height: geometry.endGap)
            RabbitHoleCard(related: story.related, openStory: openStory)
            Color.clear.frame(height: screen.height * 0.45)
        }
        .padding(.horizontal, Theme.sideMargin)
    }

    /// The story's paragraphs split at its photo breaks.
    static func passages(_ story: Story) -> [[[Run]]] {
        var out: [[[Run]]] = []
        var start = 0
        for b in story.breaks where b > start && b < story.paras.count {
            out.append(Array(story.paras[start..<b]))
            start = b
        }
        out.append(Array(story.paras[min(start, story.paras.count)...]))
        return out.filter { !$0.isEmpty }
    }
}

/// A card of the story's text. The first also carries the heading, as one piece (the mockup's story card):
/// section, headline, summary, then between rules the byline and reading time with Save and Clip.
private struct StoryCard: View {
    let story: Story?
    let paragraphs: [[Run]]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let story {
                StoryHeading(story: story)
                    .padding(.bottom, 20)
            }
            Passage(paragraphs: paragraphs)
        }
        .paperCard()
    }
}

private struct StoryHeading: View {
    let story: Story

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(text: story.kicker)
            StyledLabel(text: story.title, style: .headline, color: Theme.black, identifier: "story-heading",
                        isHeader: true)
                .padding(.top, 10)
            if !story.dek.isEmpty {
                Text(story.dek)
                    .textStyle(.dek, color: Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
            }
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    if !byline.isEmpty {
                        Text(byline)
                            .textStyle(.byline, color: Theme.gray)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(meta)
                        .textStyle(.byline, color: Theme.gray)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                StoryPills(story: story)
            }
            .padding(.vertical, 10)
            .overlay(alignment: .top) { Rectangle().fill(Theme.rule).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.rule).frame(height: 1) }
            .padding(.top, 16)
        }
    }

    /// "By Pat Example", as adn.com writes it; a byline that is only the paper stays as it is.
    private var byline: String {
        let by = story.byline
        if by.isEmpty || by == "Anchorage Daily News" || by.lowercased().hasPrefix("by ") { return by }
        return "By " + by
    }

    private var meta: String { readingMeta(story) }
}

/// Save and Clip on the story's heading: round pills, as in the mockup.
private struct StoryPills: View {
    @Environment(EditionStore.self) private var store
    let story: Story

    var body: some View {
        let saved = store.isSaved(story), clipped = store.isClipped(story)
        HStack(spacing: 6) {
            Button { store.toggleSave(story) } label: {
                HStack(spacing: 5) {
                    Image(systemName: saved ? "bookmark.fill" : "bookmark")
                    Text(saved ? "Saved" : "Save")
                }
                .padding(.horizontal, 14)
                .frame(height: 40)
            }
            .buttonStyle(PillStyle(fill: saved ? Theme.savedFill : .white,
                                   border: saved ? Theme.savedBorder : Theme.buttonBorder,
                                   ink: saved ? Theme.savedInk : Theme.buttonInk))
            .accessibilityLabel(saved ? "Saved. Take it out of your Saved Edition" : "Save to your Saved Edition")
            Button { store.toggleClip(story) } label: {
                Image(systemName: "paperclip")
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(PillStyle(fill: clipped ? Theme.clipFill : .white,
                                   border: clipped ? Theme.clipInk : Theme.buttonBorder,
                                   ink: clipped ? Theme.clipInk : Theme.buttonInk))
            .accessibilityLabel(clipped ? "Clipped. Take it out of your Clippings Edition" : "Clip to your Clippings Edition")
        }
        .fixedSize()
    }
}

private struct PillStyle: ButtonStyle {
    let fill: Color
    let border: Color
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(TextStyle.label.font)
            .foregroundStyle(ink)
            .background(fill, in: Capsule())
            .overlay(Capsule().strokeBorder(border, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Story text in adn.com's styles: paragraphs in Lato 20/32, subheads in PT Serif bold 28/36.4, 24 points
/// after each, links in adn.com's link color, underlined.
private struct Passage: View {
    let paragraphs: [[Run]]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.paragraphGap) {
            ForEach(paragraphs.indices, id: \.self) { k in
                let runs = paragraphs[k]
                if runs.first?.subhead == true {
                    StyledLabel(text: runs.map(\.text).joined(), style: .subhead, color: Theme.black, isHeader: true)
                } else {
                    Text(Self.attributed(runs, style: .body))
                        .lineSpacing(TextStyle.body.lineSpacing)
                        .foregroundStyle(Theme.black)
                        // The space a browser puts above the first line and below the last (half the
                        // leading), so paragraphs sit 24 points apart as on adn.com.
                        .padding(.vertical, TextStyle.body.lineSpacing / 2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(Theme.link)
    }

    /// The runs in the style's fonts: bold and italic runs in Lato's bold and italic faces, links underlined.
    static func attributed(_ runs: [Run], style: TextStyle) -> AttributedString {
        var out = AttributedString()
        for run in runs {
            var piece = AttributedString(run.text)
            piece.font = style.variant(bold: run.bold, italic: run.italic).font
            if !run.link.isEmpty, let url = URL(string: run.link) {
                piece.link = url
                piece.foregroundColor = Theme.link
                piece.underlineStyle = Text.LineStyle.single
            }
            out += piece
        }
        return out
    }
}

/// A photo's gap: the photo shows on its own, its caption on a dark glass card. The caption rises with the card
/// above, `follow` points behind it, then stops with its bottom `stopAbove` points above the bottom of the
/// screen. It starts to fade as the next card's top comes within `fadeFrom` points of it, and is gone once that
/// card covers two-thirds of it (rounds 20 and 27).
private struct PhotoGap: View {
    let photo: Photo?
    let screen: ScreenSize
    let height: Double
    let moved: (Double) -> Void
    @State private var top: Double = 10_000
    @State private var captionHeight: Double = 80

    static let follow: Double = 480
    static let stopAbove: Double = 110
    static let fadeFrom: Double = 22

    var body: some View {
        let offset = captionOffset
        let opacity = captionOpacity(offset: offset)
        Color.clear
            .frame(height: height)
            .onGeometryChange(for: Double.self) { proxy in
                Double(proxy.frame(in: .global).minY)
            } action: { y in
                top = y
                moved(y)
            }
            .overlay(alignment: .top) {
                if let photo, !caption(photo).isEmpty {
                    CaptionCard(text: caption(photo))
                        .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { captionHeight = $0 }
                        .offset(y: offset)
                        .opacity(opacity)
                }
            }
    }

    /// Where the caption sits, from the top of the gap: `follow` behind the card above, or stopped.
    private var captionOffset: Double {
        let stopped: Double = screen.height - Self.stopAbove - captionHeight - top
        return max(Self.follow, stopped)
    }

    /// 1 until the next card's top comes within `fadeFrom` of the caption's bottom, 0 once it covers two-thirds.
    private func captionOpacity(offset: Double) -> Double {
        let nextTop: Double = top + height
        let bottom: Double = top + offset + captionHeight
        let d: Double = nextTop - bottom
        let gone: Double = captionHeight * -2 / 3
        let t: Double = (d - gone) / (Self.fadeFrom - gone)
        return min(1, max(0, t))
    }

    /// The caption with its credit in parentheses, as adn.com runs it.
    private func caption(_ photo: Photo) -> String {
        let cap = photo.caption.trimmingCharacters(in: .whitespacesAndNewlines)
        let credit = photo.credit.trimmingCharacters(in: .whitespacesAndNewlines)
        if credit.isEmpty { return cap }
        if cap.isEmpty { return credit }
        return "\(cap) (\(credit))"
    }
}

/// A caption on dark glass (the owner's choice, round 12), in adn.com's caption type.
private struct CaptionCard: View {
    let text: String

    var body: some View {
        Text(text)
            .textStyle(.caption, color: Theme.captionInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(EdgeInsets(top: 14, leading: 17, bottom: 15, trailing: 17))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: Theme.captionRadius, style: .continuous)
                shape.fill(.ultraThinMaterial)
                    .overlay { shape.fill(Color(hex: 0x101010).opacity(0.58)) }
                    .overlay { shape.strokeBorder(Color.white.opacity(0.14), lineWidth: 1) }
                    .shadow(color: .black.opacity(0.3), radius: 14, y: 10)
            }
            .environment(\.colorScheme, .dark)
            .accessibilityLabel("Photo: \(text)")
    }
}

/// Who wrote the story, after its last card: adn.com's author block (the name in PT Serif bold in its link
/// color, the bio in PT Serif).
private struct AuthorCardView: View {
    @Environment(\.openURL) private var openURL
    let card: AuthorCard

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(text: card.label)
            ForEach(card.people.indices, id: \.self) { k in
                let person = card.people[k]
                VStack(alignment: .leading, spacing: 6) {
                    Text(person.name)
                        .textStyle(.authorName, color: Theme.link)
                    if !person.bio.isEmpty {
                        Text(person.bio)
                            .textStyle(.authorBio, color: Theme.black)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if !person.org.isEmpty {
                        Text(person.org)
                            .textStyle(.authorBio, color: Theme.gray)
                    }
                    if let page = URL(string: person.page), !person.page.isEmpty {
                        Button("More by \(person.name) →") { openURL(page) }
                            .font(TextStyle.button.font)
                            .foregroundStyle(Theme.link)
                            .buttonStyle(.plain)
                            .padding(.top, 4)
                    }
                }
                .padding(.top, k == 0 ? 12 : 16)
                .overlay(alignment: .top) {
                    if k > 0 { Rectangle().fill(Theme.rule).frame(height: 1).offset(y: -8) }
                }
            }
        }
        .paperCard(padding: EdgeInsets(top: 20, leading: 22, bottom: 22, trailing: 22))
    }
}

/// The Rabbit Hole: stories to read next, set as adn.com sets its lists (a PT Serif bold heading, stories in
/// PT Serif). One the app has opens here; others open on adn.com.
private struct RabbitHoleCard: View {
    @Environment(EditionStore.self) private var store
    @Environment(\.openURL) private var openURL
    let related: Related
    let openStory: (Story) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StyledLabel(text: "The Rabbit Hole", style: .listHeading, color: Theme.black, isHeader: true)
            Text(subhead)
                .textStyle(.byline, color: Theme.gray)
                .padding(.top, 4)
                .padding(.bottom, 10)
            ForEach(related.items.prefix(3).indices, id: \.self) { k in
                let item = related.items[k]
                Button {
                    if let next = store.story(item.id) {
                        openStory(next)
                    } else if let url = URL(string: item.href) {
                        openURL(url)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .textStyle(.listItem, color: Theme.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        if !item.meta.isEmpty {
                            Text(item.meta)
                                .textStyle(.byline, color: Theme.gray)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
                    .overlay(alignment: .top) { Rectangle().fill(Theme.rule).frame(height: 1) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .paperCard(padding: EdgeInsets(top: 18, leading: 20, bottom: 8, trailing: 20))
    }

    /// Why these stories, as in the mockup.
    private var subhead: String {
        let why = Set(related.items.map(\.why))
        if why.contains("link") && why.contains("topic") { return "From this story’s links, and more on the topic" }
        if why.contains("link") { return "Earlier coverage linked in this story" }
        if why.contains("topic") { return "More on this topic today" }
        if !related.sub.isEmpty { return related.sub }
        return related.head.isEmpty ? "Also on adn.com today" : related.head
    }
}
