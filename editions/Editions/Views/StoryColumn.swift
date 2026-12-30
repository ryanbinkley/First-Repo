import EditionsCore
import SwiftUI

/// The story's scrolling column: room above the first card (the lead, where the story folds back into its
/// edition card), the story card (heading and opening paragraphs), the text in passages with gaps for the
/// photos and their captions, the author card (and for a new reader, "How interesting is this?"), The Rabbit
/// Hole half a screen further on, and a screen and a bit after it to read on into the next story. Each card
/// reports where it is in the column, for the photo behind, the reading progress and The Rabbit Hole's landing
/// and fold.
///
/// It only changes with the story: what moves as it scrolls (the first card hiding, The Rabbit Hole folding)
/// is in small views of its own.
struct StoryColumn: View, Equatable {
    @Environment(EditionMotion.self) private var motion
    @Environment(EditionStore.self) private var store
    let story: Story
    let screen: ScreenSize
    let leadSpace: Double

    static let space = "story-column"

    static func == (a: StoryColumn, b: StoryColumn) -> Bool {
        a.story.id == b.story.id && a.screen == b.screen && a.leadSpace == b.leadSpace
    }

    var body: some View {
        let geometry = StoryGeometry(screen: screen)
        let cards = Self.cards(story)
        VStack(spacing: 0) {
            Color.clear.frame(height: leadSpace)
                // Down The Rabbit Hole: the small card saying so, with the way back, just above the first card.
                .overlay(alignment: .bottom) {
                    RabbitHoleBack(story: story, place: "top")
                }
            ForEach(cards.indices, id: \.self) { c in
                let card: TextCard = cards[c]
                let k: Int = card.passages.upperBound
                Group {
                    // The last card ends with Save and Clip, icons only, for a reader who wants to keep the story
                    // after reading it (the owner, Dec. 16, 2026).
                    let ends: Story? = c == cards.count - 1 ? story : nil
                    if c == 0 {
                        FirstCard(story: story, paragraphs: card.paragraphs, ends: ends)
                    } else {
                        StoryCard(story: nil, paragraphs: card.paragraphs, ends: ends)
                    }
                }
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named(StoryColumn.space))
                } action: { frame in
                    // By passage: the photo behind goes by them (`EditionMotion.storyPhoto`).
                    for p in card.passages { motion.report(.card(p), frame) }
                }
                .zIndex(1)
                if c < cards.count - 1 {
                    // Each photo has its gap: the lead photo's comes after the opening, so it shows again
                    // there, whole.
                    PhotoGap(index: k, photo: story.imgs.indices.contains(k) ? story.imgs[k] : nil, screen: screen,
                             height: geometry.gapTotal)
                }
            }
            StoryAuthor(story: story)
            RabbitHoleBack(story: story, place: "bottom")
            StoryRating(story: story)
            Color.clear.frame(height: geometry.endGap)
            RabbitHoleSlot(story: story, screen: screen)
            Color.clear.frame(height: screen.height + 40)
        }
        .padding(.horizontal, Theme.sideMargin)
        .coordinateSpace(.named(StoryColumn.space))
        .environment(\.inStoryColumn, true)
        .environment(\.livePosts, true)
        // The stories it links to that the phone doesn't have, from the story service while the reader reads.
        .task(id: story.id) { await store.fetchLinks(of: story) }
        // Its videos, when it didn't come in an edition (down The Rabbit Hole).
        .task(id: story.id) { await store.fetchVideos([story]) }
    }

    /// The story's text cards: its paragraphs split at its photo breaks, but not at a stock image's, where the text
    /// goes straight on in one card (the owner, Dec. 5, 2026, feedback #15).
    static func cards(_ story: Story) -> [TextCard] {
        TextCard.cards(passages(story)) { stock(story, $0) }
    }

    /// Whether the story's photo `k` is a stock image, with no break of its own.
    static func stock(_ story: Story, _ k: Int) -> Bool {
        story.imgs.indices.contains(k) && PhotoLab.shared.photoNow(story.imgs[k]).abstract
    }

    /// The story's paragraphs split at its photo breaks.
    static func passages(_ story: Story) -> [[[Run]]] {
        passages(story.paras, breaks: story.breaks)
    }

    /// The paragraphs between the breaks given (the iPad places the lead photo's break its own way:
    /// `PadLayout.cardBreaks`).
    static func passages(_ paras: [[Run]], breaks: [Int]) -> [[[Run]]] {
        var out: [[[Run]]] = []
        var start = 0
        for b in breaks where b > start && b < paras.count {
            out.append(Array(paras[start..<b]))
            start = b
        }
        out.append(Array(paras[min(start, paras.count)...]))
        return out.filter { !$0.isEmpty }
    }
}

/// The story's first card, hidden while the reader is in the lead above it, where it's drawn as the card
/// stretching between the edition and the story.
struct FirstCard: View {
    @Environment(EditionMotion.self) private var motion
    let story: Story
    let paragraphs: [[Run]]
    var ends: Story? = nil

    var body: some View {
        StoryCard(story: story, paragraphs: paragraphs, ends: ends)
            .opacity(motion.hideHead ? 0 : 1)
    }
}

/// A card of the story's text. The first also carries the heading, as one piece (the mockup's story card):
/// section, headline, summary, then between rules the byline and reading time with Save and Clip.
/// `ends`: the story's last card, which ends with Save and Clip again, icons only (`StoryEndActions`).
struct StoryCard: View, Equatable {
    let story: Story?
    let paragraphs: [[Run]]
    var ends: Story? = nil

    static func == (a: StoryCard, b: StoryCard) -> Bool {
        a.story?.id == b.story?.id && a.paragraphs == b.paragraphs && a.ends?.id == b.ends?.id
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let story {
                StoryHeading(story: story)
                    .padding(.bottom, 20)
            }
            Passage(paragraphs: paragraphs)
            if let ends {
                StoryEndActions(story: ends)
                    .padding(.top, 18)
            }
        }
        .paperCard()
    }
}

/// Save for later and Clip at the end of the story's text, icons only (the owner, Dec. 16, 2026: "you might want
/// to clip it after reading it"): round buttons at the card's right, colored as the heading's pills are when on.
struct StoryEndActions: View {
    @Environment(EditionStore.self) private var store
    let story: Story

    var body: some View {
        let saved = store.isSaved(story), clipped = store.isClipped(story)
        HStack(spacing: 10) {
            Button { store.toggleSave(story) } label: {
                Image(systemName: saved ? "bookmark.fill" : "bookmark")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PillStyle(fill: saved ? Theme.savedFill : .white,
                                   border: saved ? Theme.savedBorder : Theme.buttonBorder,
                                   ink: saved ? Theme.savedInk : Theme.buttonInk))
            .accessibilityLabel(saved ? "Saved for later" : "Save for later")
            .accessibilityHint(saved ? "Takes it out of your Saved Edition" : "Puts it in your Saved Edition")
            .accessibilityIdentifier("story-end-save")
            Button { store.toggleClip(story) } label: {
                Image(systemName: "paperclip")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PillStyle(fill: clipped ? Theme.clipFill : .white,
                                   border: clipped ? Theme.clipInk : Theme.buttonBorder,
                                   ink: clipped ? Theme.clipInk : Theme.buttonInk))
            .accessibilityLabel(clipped ? "Clipped. Take it out of your Clippings Edition" : "Clip to your Clippings Edition")
            .accessibilityIdentifier("story-end-clip")
            StoryShareLink(story: story, identifier: "story-end-share") {
                Image(systemName: "square.and.arrow.up")
                    .offset(y: -1)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PillStyle(fill: .white, border: Theme.buttonBorder, ink: Theme.buttonInk))
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

/// Share: the share sheet with a link to the story on adn.com (the owner, Dec. 18, 2026: "a third button along
/// save and clip ... It should send a link to the web adress of the article"; "without taking up any new screen
/// realestate, tuck it in an existing white space"). Nothing shows for a story without a web address.
struct StoryShareLink<Label: View>: View {
    @Environment(EditionStore.self) private var store
    let story: Story
    var identifier: String = ""
    @ViewBuilder let label: () -> Label

    var body: some View {
        if let url = story.webAddress {
            ShareLink(item: url, subject: Text(story.title)) {
                label()
            }
            .simultaneousGesture(TapGesture().onEnded { store.shareOpened(story) })
            .accessibilityLabel("Share")
            .accessibilityHint("Sends a link to the story on adn.com")
            .accessibilityIdentifier(identifier)
        }
    }
}

extension Story {
    /// The story's page on the web, for sharing: its link, if it's a web address.
    var webAddress: URL? {
        guard let url = URL(string: link.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http", url.host != nil
        else { return nil }
        return url
    }
}

struct StoryHeading: View {
    @Environment(\.dynamicTypeSize) private var dynamicType
    let story: Story
    /// The videos whose buttons are left out: on the iPad, the first plays in the photo's window.
    var videosFrom: Int = 0
    /// Off on the iPad's details card, where the headline stands on its own: the subhead starts the story card
    /// beside it (the owner, Dec. 15, 2026, feedback #112).
    var showsDek: Bool = true
    var identifier: String = "story-heading"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Share sits at the end of the section's line, in the room the short label leaves (no new space).
            let shares = !story.kicker.isEmpty && story.webAddress != nil
            Kicker(text: story.kicker)
                .padding(.trailing, shares ? 44 : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .trailing) {
                    if shares {
                        // A 32-point circle with a 44-point square to tap.
                        StoryShareLink(story: story, identifier: identifier + "-share") {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.buttonInk)
                                .offset(y: -1)
                                .frame(width: 32, height: 32)
                                .background(.white, in: Circle())
                                .overlay(Circle().strokeBorder(Theme.buttonBorder, lineWidth: 1))
                                .frame(width: 44, height: 44, alignment: .trailing)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            StyledLabel(text: story.title, style: .headline, color: Theme.black, identifier: identifier,
                        isHeader: true)
                .padding(.top, 10)
            if showsDek && !story.dek.isEmpty {
                Text(story.dek)
                    .textStyle(.dek, color: Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
            }
            // The byline, date and reading time, with Save for later and Clip across from them on the right, one
            // over the other (the owner, Dec. 11, 2026: "move save for later and clip back to the right side, in
            // the empty space across from author name/publish time"; side by side there, they left the byline too
            // narrow for a name on one line). With the largest text sizes, they go under it.
            let layout: AnyLayout = dynamicType.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            layout {
                VStack(alignment: .leading, spacing: 0) {
                    if !byline.isEmpty {
                        Text(byline)
                            .textStyle(.byline, color: Theme.gray)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // When it was published, as on its edition card (the owner, Dec. 7, 2026, feedback #51).
                    if let published = story.publishedLine() {
                        Text(published)
                            .textStyle(.byline, color: Theme.gray)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("story-heading-published")
                    }
                    Text(meta)
                        .textStyle(.byline, color: Theme.gray)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                StoryPills(story: story, stacked: !dynamicType.isAccessibilitySize)
            }
            .padding(.vertical, 10)
            .overlay(alignment: .top) { Rectangle().fill(Theme.rule).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.rule).frame(height: 1) }
            .padding(.top, 16)
            // Its videos, each a button that opens the player over the app (feedback #94).
            StoryVideos(story: story, from: videosFrom)
        }
    }

    /// "By Pat Example", as adn.com writes it; a byline that is only the paper stays as it is.
    private var byline: String {
        let by = Authors.shared.byline(for: story)
        if by.isEmpty || by == "Anchorage Daily News" || by.lowercased().hasPrefix("by ") { return by }
        return "By " + by
    }

    private var meta: String { readingMeta(story) }
}

/// Save for later and Clip on the story's heading: round pills, as in the mockup, each with its words beside its
/// icon (the owner, Dec. 6, 2026, feedback #45: the paperclip alone didn't say what it does; Dec. 10: "Save for
/// later", not "Save"). `stacked`: one over the other, the same width, across from the byline.
private struct StoryPills: View {
    @Environment(EditionStore.self) private var store
    @Environment(\.inStoryColumn) private var inColumn
    let story: Story
    var stacked = false

    var body: some View {
        let layout: AnyLayout = stacked
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 6))
        layout {
            pills
        }
        .fixedSize()
        .tourTarget(.pills, if: inColumn)
    }

    @ViewBuilder private var pills: some View {
        let saved = store.isSaved(story), clipped = store.isClipped(story)
        Group {
            Button { store.toggleSave(story) } label: {
                HStack(spacing: 5) {
                    Image(systemName: saved ? "bookmark.fill" : "bookmark")
                    Text(saved ? "Saved for later" : "Save for later")
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: stacked ? .infinity : nil)
                .frame(height: 40)
            }
            .buttonStyle(PillStyle(fill: saved ? Theme.savedFill : .white,
                                   border: saved ? Theme.savedBorder : Theme.buttonBorder,
                                   ink: saved ? Theme.savedInk : Theme.buttonInk))
            .accessibilityLabel(saved ? "Saved for later" : "Save for later")
            .accessibilityHint(saved ? "Takes it out of your Saved Edition" : "Puts it in your Saved Edition")
            Button { store.toggleClip(story) } label: {
                HStack(spacing: 5) {
                    Image(systemName: "paperclip")
                    Text(clipped ? "Clipped" : "Clip")
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: stacked ? .infinity : nil)
                .frame(height: 40)
            }
            .buttonStyle(PillStyle(fill: clipped ? Theme.clipFill : .white,
                                   border: clipped ? Theme.clipInk : Theme.buttonBorder,
                                   ink: clipped ? Theme.clipInk : Theme.buttonInk))
            .accessibilityLabel(clipped ? "Clipped. Take it out of your Clippings Edition" : "Clip to your Clippings Edition")
        }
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
struct Passage: View {
    let paragraphs: [[Run]]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.paragraphGap) {
            ForEach(paragraphs.indices, id: \.self) { k in
                let parts: [ParagraphPart] = ParagraphPart.parts(paragraphs[k])
                ForEach(parts.indices, id: \.self) { i in
                    switch parts[i] {
                    case .words(let runs): words(runs)
                    // The paragraph's posts from X and Instagram, after it, where adn.com has them.
                    case .post(let post): PostCard(post: post).id(post.address)
                    }
                }
            }
        }
        .tint(Theme.link)
    }

    @ViewBuilder private func words(_ runs: [Run]) -> some View {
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
/// above, `Motion.captionFollow` points behind it, then stops with its bottom `Motion.captionStopAbove` points
/// above the bottom of the screen. It starts to fade as the next card's top comes within `fadeFrom` points of
/// it, and is gone once that card covers two-thirds of it (rounds 20 and 27). The story scrolls on while the
/// caption holds (feedback #33, #34); a tap on the photo opens gallery mode (the owner, Dec. 5, 2026).
private struct PhotoGap: View {
    @Environment(EditionMotion.self) private var motion
    let index: Int
    let photo: Photo?
    let screen: ScreenSize
    let height: Double
    @State private var top: Double = 10_000
    @State private var captionHeight: Double = 80

    static let fadeFrom: Double = Motion.captionFadeFrom

    var body: some View {
        let offset = captionOffset
        let opacity = captionOpacity(offset: offset)
        Color.clear
            .frame(height: height)
            .tourTarget(.photo(index))
            .onGeometryChange(for: Double.self) { proxy in
                Double(proxy.frame(in: .global).minY)
            } action: { y in
                top = y
            }
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .named(StoryColumn.space))
            } action: { frame in
                motion.report(.gap(index), frame)
            }
            .overlay(alignment: .top) {
                if let photo, !photo.captionLine.isEmpty {
                    CaptionCard(text: photo.captionLine)
                        .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { h in
                            captionHeight = h
                            motion.reportCaption(index, height: h)
                        }
                        .offset(y: offset)
                        .opacity(opacity)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                motion.openGallery(index, wholeWidth: true)
            }
            .accessibilityElement(children: .contain)
            .accessibilityAction(named: "Open the photo") {
                motion.openGallery(index, wholeWidth: true)
            }
    }

    /// Where the caption sits, from the top of the gap: `captionFollow` behind the card above, or stopped.
    private var captionOffset: Double {
        let stopped: Double = screen.height - Motion.captionStopAbove - captionHeight - top
        return max(Motion.captionFollow, stopped)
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
}

extension Photo {
    /// The caption with its credit in parentheses, as adn.com runs it.
    var captionLine: String {
        let cap = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        let by = credit.trimmingCharacters(in: .whitespacesAndNewlines)
        if by.isEmpty { return cap }
        if cap.isEmpty { return by }
        return "\(cap) (\(by))"
    }
}

/// A caption on dark glass (the owner's choice, round 12), in adn.com's caption type.
struct CaptionCard: View {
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

/// The story's author card, with the bios and headshots the phone has learned from adn.com (`Authors`): a writer
/// it doesn't know yet is looked up as the story opens, and the card fills in when the page has been read, well
/// before the reader gets to it. A view of its own, so only the card changes then, not the whole column.
private struct StoryAuthor: View {
    let story: Story

    var body: some View {
        Group {
            if let card = Authors.shared.card(for: story), !card.people.isEmpty {
                AuthorCardView(card: card)
                    .padding(.top, 16)
                    .zIndex(1)
            }
        }
        .task(id: story.id) { Authors.shared.learn(story) }
    }
}

/// Who wrote the story, after its last card: adn.com's author block (the name in PT Serif bold in its link
/// color, the bio in PT Serif), with a staff writer's headshot in a circle beside their name, as in the mockup.
struct AuthorCardView: View {
    @Environment(\.openURL) private var openURL
    let card: AuthorCard

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(text: card.label)
            ForEach(card.people.indices, id: \.self) { k in
                let person = card.people[k]
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        if let img = URL(string: person.img), !person.img.isEmpty {
                            Headshot(url: img)
                        }
                        Text(person.name)
                            .textStyle(.authorName, color: Theme.link)
                    }
                    .padding(.bottom, person.img.isEmpty ? 0 : 4)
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
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, k == 0 ? 12 : 16)
                .overlay(alignment: .top) {
                    // The rule between two people, the card's width, in the middle of the space between them
                    // (feedback #84 and #88: it was over the last line of the one before, like a line through
                    // their name).
                    if k > 0 { Rectangle().fill(Theme.rule).frame(height: 1).offset(y: 8) }
                }
            }
        }
        .paperCard(padding: EdgeInsets(top: 20, leading: 22, bottom: 22, trailing: 22))
    }
}

/// A writer's headshot: a 52-point circle, light grey until the picture arrives.
private struct Headshot: View {
    let url: URL
    /// The picture fetched, with its address: a card kept on screen as the story changes never shows the last
    /// writer's face (as `RemotePicture`).
    @State private var fetched: PhotoMemory.Fetched?

    private var image: UIImage? { PhotoMemory.picture(url, fetched) }

    var body: some View {
        ZStack {
            Theme.rule
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            }
        }
        .frame(width: 52, height: 52)
        .clipShape(Circle())
        .animation(.easeOut(duration: 0.25), value: image != nil)
        .accessibilityHidden(true)
        .task(id: url) {
            guard image == nil else { return }
            let picture = await ImageLoader.shared.image(url)
            guard !Task.isCancelled, let picture else { return }
            fetched = PhotoMemory.Fetched(url: url, image: picture)
        }
    }
}

/// On a story down The Rabbit Hole, above its first card and again under the author's card: a small card
/// saying so, with the way back to the reader's edition at the next story after the one they went down from (the
/// owner, Dec. 10, 2026: "there needs to be a header somewhere that lets folks know they're in a rabbit hole, and
/// a link to go back to their current edition"). Nothing on a story of the edition.
struct RabbitHoleBack: View {
    @Environment(EditionMotion.self) private var motion
    @Environment(EditionStore.self) private var store
    let story: Story
    let place: String

    var body: some View {
        if motion.inRabbitHole, motion.story?.id == story.id {
            let title: String = store.title
            let back: String = store.kind.isMain ? "Back to your \(title)" : "Back to \(title)"
            Button {
                store.leftRabbitHole(story, place: place)
                motion.leaveRabbitHole()
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text("DOWN THE RABBIT HOLE")
                        .textStyle(.label, color: Theme.gray)
                    Text(back + " →")
                        .textStyle(.button, color: Theme.link)
                }
                .frame(maxWidth: .infinity, minHeight: EditionMotion.rabbitHoleCard, alignment: .leading)
                .padding(.horizontal, 20)
                .background(Theme.paper)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .tourTarget(.rabbitHoleBack, if: place == "top")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Down The Rabbit Hole. \(back)")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("rabbit-hole-back-\(place)")
            // Only on the open story: not while its card stretches open or back to the edition.
            .opacity(place == "top" && motion.hideHead ? 0 : 1)
            .animation(.easeOut(duration: 0.25), value: motion.hideHead)
            .frame(height: place == "top" ? EditionMotion.rabbitHoleCard : nil)
            // Above the first card, in the room the story starts under; below the author's card.
            .padding(.bottom, place == "top" ? EditionMotion.rabbitHoleRoom - EditionMotion.rabbitHoleCard : 0)
            .padding(.top, place == "top" ? 0 : 16)
        }
    }
}

/// The Rabbit Hole: stories to read next, set as adn.com sets its lists (a PT Serif bold heading, stories in
/// PT Serif). One the app has opens in place of this story; others open in the browser inside the app. Without `open` it's a
/// picture of itself (the copies The Rabbit Hole folds). The heading is a Text, not a StyledLabel, so the
/// copies drawn in the fold (3D effects and UIKit views don't mix well) are exactly the same.
struct RabbitHoleFace: View {
    @Environment(EditionStore.self) private var store
    @Environment(\.openURL) private var openURL
    let related: Related
    var open: ((Story) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("The Rabbit Hole")
                .font(TextStyle.listHeading.font)
                .foregroundStyle(Theme.black)
                .accessibilityAddTraits(.isHeader)
            Text(related.reason)
                .textStyle(.byline, color: Theme.gray)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
                .padding(.bottom, 10)
            ForEach(related.items.prefix(3).indices, id: \.self) { k in
                let item = related.items[k]
                Button {
                    if let next = store.story(item.id) {
                        open?(next)
                    } else if open != nil, let url = URL(string: item.href) {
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
        .allowsHitTesting(open != nil)
    }
}

/// The Rabbit Hole in the column. The one thing in the app that folds (the owner, round 26): coming up from
/// the bottom of the screen it arrives as a folded square and opens, left to right and then top to bottom,
/// all open as it lands in the middle of the screen; read on, and it folds
/// away at the top as the screen goes dark.
struct RabbitHoleSlot: View {
    @Environment(EditionMotion.self) private var motion
    @Environment(EditionStore.self) private var store
    let story: Story
    let screen: ScreenSize

    var body: some View {
        let fold = currentFold
        // As the feed last made it: with the section feeds' stories once they've come.
        let related: Related = store.related(story)
        RabbitHoleFace(related: related, open: { next in motion.openRelated(next) })
            .opacity(fold == nil ? 1 : 0)
            .allowsHitTesting(fold == nil)
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .named(StoryColumn.space))
            } action: { frame in
                motion.report(.end, frame)
            }
            .overlay(alignment: .topLeading) {
                if let fold, let end = motion.layout.end {
                    PaperFold(fold: fold, width: Double(end.width), height: Double(end.height)) {
                        RabbitHoleFace(related: related)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
    }

    /// The fold for where The Rabbit Hole is on screen, or nil while it's flat.
    private var currentFold: Motion.Fold? {
        guard let end = motion.layout.end else { return nil }
        let top: Double = Double(end.minY) - motion.sy
        return Motion.rabbitHoleFold(top: top, height: Double(end.height), on: screen, storyTop: motion.storyTop)
    }
}
