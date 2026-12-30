import EditionsCore
import SwiftUI
import UIKit

/// A story's edition card: the owner's Dec. 5, 2026 design, bigger than the mockup's and cleaned up. The
/// headline and summary in adn.com's type, as one text sized to fill the card (whole unless it's very long),
/// flowing around Save and Clip, two small icons in the top-right corner (gold once saved, blue once
/// clipped). Along the bottom, when the story was published, as adn.com says it ("Published 3 hours ago";
/// the owner, Dec. 8, 2026). No section, reading time or Read button: stories open with a swipe up (or a tap). `live`: the
/// card in the middle of the edition, whose icons work and whose headline the UI tests find; side cards and
/// the copies drawn as a story opens or comes in are pictures.
struct EditionCardFace: View {
    let story: Story
    let index: Int
    var live = false
    /// Save and Clip in the corner (not on onboarding's cards, which ask about the story instead).
    var icons = true

    static let padding: Double = 18
    /// Where the text keeps clear of the icons, from the top-right of the text's box.
    static let iconCorner = CGSize(width: 60, height: 20)
    /// The published line's room at the bottom: its line and the gap above it.
    static let dateRoom: CGFloat = TextStyle.byline.lineHeight + 8

    var body: some View {
        let inner = CGSize(width: Motion.cardWidth - 2 * Self.padding, height: Motion.cardHeight - 2 * Self.padding)
        let published: String? = story.publishedLine()
        let text = CGSize(width: inner.width, height: inner.height - (published == nil ? 0 : Self.dateRoom))
        // Share, across from the published line in the room it leaves (none without that line).
        let shares = icons && published != nil && story.webAddress != nil
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                CardText(title: story.title, dek: story.cardDek, size: text, corner: icons ? Self.iconCorner : .zero)
                    .frame(width: text.width, height: text.height, alignment: .topLeading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(story.title)
                    .accessibilityValue(story.cardDek)
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityIdentifier(live ? "story-title-\(index)" : "")
                Spacer(minLength: 0)
                if let published {
                    Text(published)
                        .textStyle(.byline, color: Theme.gray)
                        .lineLimit(1)
                        .padding(.trailing, shares ? 36 : 0)
                        .accessibilityIdentifier(live ? "story-published-\(index)" : "")
                }
            }
            .frame(width: inner.width, height: inner.height, alignment: .topLeading)
            .padding(Self.padding)
            .allowsHitTesting(false)
            if icons {
                CardIcons(story: story, live: live)
                    .padding(.top, 3)
                    .padding(.trailing, 3)
            }
            if shares {
                // Centered on the published line, under Clip.
                CardShareIcon(story: story, live: live, index: index)
                    .padding(.bottom, CGFloat(Self.padding) + TextStyle.byline.lineHeight / 2 - 18)
                    .padding(.trailing, 3)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(width: Motion.cardWidth, height: Motion.cardHeight, alignment: .topLeading)
        .background(Theme.paper)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .allowsHitTesting(live)
    }
}

/// The card's headline and summary as one UIKit text, which can flow around the icons in the corner (an
/// exclusion path) and cut off with an ellipsis on the last line that fits.
struct CardText: UIViewRepresentable {
    let title: String
    let dek: String
    let size: CGSize
    let corner: CGSize

    final class Coordinator {
        var key = ""
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        // TextKit 1, for its line fragments and line limit.
        let view = UITextView(usingTextLayoutManager: false)
        view.isEditable = false
        view.isSelectable = false
        view.isScrollEnabled = false
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.textContainer.lineBreakMode = .byTruncatingTail
        view.textContainer.widthTracksTextView = false
        view.textContainer.heightTracksTextView = false
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let key = "\(title)|\(dek)|\(size.width)x\(size.height)"
        guard context.coordinator.key != key else { return }
        context.coordinator.key = key
        fit(view)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        size
    }

    /// The text's size on the card, as a share of adn.com's (`cardHeadline`, `dek`): as big as it can be with
    /// the whole headline and summary showing, up to `largest`, so a short summary isn't huge (feedback #1).
    /// Below `smallest`, the summary is cut instead.
    static let largest: CGFloat = 1.4
    static let smallest: CGFloat = 0.9

    /// Finds the biggest text that fits the card; if even the smallest doesn't, limits it to the lines that do.
    private func fit(_ view: UITextView) {
        let container = view.textContainer
        let manager = view.layoutManager
        let cut = CGRect(x: size.width - corner.width, y: 0, width: corner.width, height: corner.height)
        container.exclusionPaths = corner.width > 0 ? [UIBezierPath(rect: cut)] : []
        let limit: CGFloat = size.height + 0.5
        var scale: CGFloat = Self.largest
        if height(view, scale: scale) > limit {
            var lo: CGFloat = Self.smallest, hi: CGFloat = Self.largest
            if height(view, scale: lo) <= limit {
                for _ in 0..<7 {
                    let mid: CGFloat = (lo + hi) / 2
                    if height(view, scale: mid) <= limit { lo = mid } else { hi = mid }
                }
            }
            scale = lo
        }
        view.attributedText = text(scale: scale)
        container.maximumNumberOfLines = 0
        container.size = CGSize(width: size.width, height: 10_000)
        manager.ensureLayout(for: container)
        var lines = 0
        var fitting = 0
        let glyphs = manager.glyphRange(for: container)
        manager.enumerateLineFragments(forGlyphRange: glyphs) { rect, _, _, _, _ in
            lines += 1
            if rect.maxY <= limit { fitting = lines }
        }
        container.maximumNumberOfLines = lines > fitting ? max(1, fitting) : 0
        container.size = CGSize(width: size.width, height: size.height)
        manager.ensureLayout(for: container)
    }

    /// How tall the whole text is at this scale.
    private func height(_ view: UITextView, scale: CGFloat) -> CGFloat {
        let container = view.textContainer
        let manager = view.layoutManager
        view.attributedText = text(scale: scale)
        container.maximumNumberOfLines = 0
        container.size = CGSize(width: size.width, height: 10_000)
        manager.ensureLayout(for: container)
        return manager.usedRect(for: container).maxY
    }

    private func text(scale: CGFloat) -> NSAttributedString {
        let headline = Self.scaled(.cardHeadline, scale)
        let summary = Self.scaled(.dek, scale)
        let out = NSMutableAttributedString(string: title, attributes: Self.attributes(headline, gapBefore: 0))
        if !dek.isEmpty {
            let gap: CGFloat = (8 * scale).rounded()
            out.append(NSAttributedString(string: "\n" + dek, attributes: Self.attributes(summary, gapBefore: gap)))
        }
        return out
    }

    private static func scaled(_ style: TextStyle, _ scale: CGFloat) -> TextStyle {
        TextStyle(fontName: style.fontName, size: (style.size * scale * 2).rounded() / 2,
                  lineHeight: (style.lineHeight * scale).rounded())
    }

    /// A style's font, color and exact line height (as StyledLabel sets them).
    private static func attributes(_ style: TextStyle, gapBefore: CGFloat) -> [NSAttributedString.Key: Any] {
        let font = style.uiFont
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = style.lineHeight
        paragraph.maximumLineHeight = style.lineHeight
        paragraph.paragraphSpacingBefore = gapBefore
        paragraph.lineBreakMode = .byWordWrapping
        let offset: CGFloat = (style.lineHeight - font.lineHeight) / 4
        return [.font: font, .foregroundColor: UIColor(Theme.ink), .paragraphStyle: paragraph, .baselineOffset: offset]
    }
}

/// Save and Clip as small round icons, gold once saved and blue once clipped. Each has a 36-point square to
/// tap. On a card that isn't live they're drawn the same but aren't buttons (so nothing finds them).
struct CardIcons: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    let story: Story
    let live: Bool

    var body: some View {
        let saved: Bool = store.isSaved(story)
        let clipped: Bool = store.isClipped(story)
        let saveLook = CardButtonLook(fill: saved ? Theme.savedFill : .white,
                                      border: saved ? Theme.savedBorder : Theme.buttonBorder,
                                      ink: saved ? Theme.savedInk : Theme.buttonInk)
        let clipLook = CardButtonLook(fill: clipped ? Theme.clipFill : .white,
                                      border: clipped ? Theme.clipInk : Theme.buttonBorder,
                                      ink: clipped ? Theme.clipInk : Theme.buttonInk)
        let saveIcon: String = saved ? "bookmark.fill" : "bookmark"
        let saveLabel: String = saved ? "Saved. Take it out of your Saved Edition" : "Save to your Saved Edition"
        let clipLabel: String = clipped ? "Clipped. Take it out of your Clippings Edition" : "Clip to your Clippings Edition"
        HStack(spacing: 0) {
            icon(saveIcon, look: saveLook, label: saveLabel) {
                store.toggleSave(story)
            }
            icon("paperclip", look: clipLook, label: clipLabel) {
                store.toggleClip(story)
            }
        }
    }

    @ViewBuilder
    private func icon(_ name: String, look: CardButtonLook, label: String,
                      action: @escaping () -> Void) -> some View {
        let circle = Image(systemName: name)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(look.ink)
            .frame(width: 26, height: 26)
            .background(look.fill, in: Circle())
            .overlay(Circle().strokeBorder(look.border, lineWidth: 1))
            .frame(width: 36, height: 36)
            .contentShape(Rectangle())
        if live {
            Button {
                if motion.canUseEdition { action() }
            } label: {
                circle
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
        } else {
            circle
                .accessibilityHidden(true)
        }
    }
}

/// Share on an edition card, drawn as Save and Clip are: a small round icon with a 36-point square to tap, and
/// only a picture on a card that isn't live.
struct CardShareIcon: View {
    let story: Story
    let live: Bool
    let index: Int

    var body: some View {
        let circle = Image(systemName: "square.and.arrow.up")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.buttonInk)
            .offset(y: -1)
            .frame(width: 26, height: 26)
            .background(.white, in: Circle())
            .overlay(Circle().strokeBorder(Theme.buttonBorder, lineWidth: 1))
            .frame(width: 36, height: 36)
            .contentShape(Rectangle())
        if live {
            StoryShareLink(story: story, identifier: "story-share-\(index)") { circle }
                .buttonStyle(.plain)
        } else {
            circle
                .accessibilityHidden(true)
        }
    }
}

/// How a card's button looks: 10-point corners, a hairline border, Lato bold.
struct CardButtonLook: ViewModifier {
    let fill: Color
    let border: Color
    let ink: Color
    var pressed = false

    func body(content: Content) -> some View {
        content
            .font(TextStyle.button.font)
            .foregroundStyle(ink)
            .background(fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(border, lineWidth: 1))
            .opacity(pressed ? 0.7 : 1)
    }
}

/// A rounded button on a card (see CardButtonLook).
struct CardButtonStyle: ButtonStyle {
    let look: CardButtonLook

    init(look: CardButtonLook) {
        self.look = look
    }

    init(fill: Color, border: Color, ink: Color) {
        look = CardButtonLook(fill: fill, border: border, ink: ink)
    }

    func makeBody(configuration: Configuration) -> some View {
        let pressed = CardButtonLook(fill: look.fill, border: look.border, ink: look.ink,
                                     pressed: configuration.isPressed)
        return configuration.label.modifier(pressed)
    }
}

/// What the end of an edition says, and its two ways on (the mockup's endCard, for the app's editions).
struct EndCardContent {
    var kicker: String
    var title: String
    var text: String
    var primary: String
    var primarySub: String = ""
    var doPrimary: () -> Void
    /// None on the main edition's "You're caught up" card: only More (the owner, Dec. 8, 2026).
    var secondary: String?
    var doSecondary: () -> Void = {}
    /// The Saved Edition's and the Clippings Edition's buttons carry their symbols, as in the masthead (the owner,
    /// Dec. 10, 2026, feedback #93).
    var secondaryIcon: String {
        switch secondary {
        case "Saved Edition", "Your Saved Edition": return "bookmark"
        case "Clippings Edition": return "paperclip"
        default: return ""
        }
    }
    /// The day's surprise under the title (`EndSurpriseView`), and a line above the buttons: when the next
    /// edition comes, and the weather (docs/adn-app/end-card.md).
    var surprise = false
    var footer = ""

    static func make(store: EditionStore, motion: EditionMotion) -> EndCardContent {
        let n = store.stories.count
        let restart: () -> Void = { motion.restart() }
        let today: () -> Void = { if motion.canUseEdition { store.showEdition() } }
        let saved: () -> Void = { if motion.canUseEdition { store.showSaved() } }
        let clippings: () -> Void = { if motion.canUseEdition { store.showClippings() } }
        let note = sourceNote(store)
        switch store.kind {
        case .saved where n == 0:
            return EndCardContent(kicker: "Saved Edition", title: "Nothing saved right now.",
                                  text: "Save a story to read it later. It leads your next edition.",
                                  primary: "Back to today’s edition", doPrimary: today,
                                  secondary: "Clippings Edition", doSecondary: clippings)
        case .saved:
            return EndCardContent(kicker: "End of your Saved Edition", title: "That’s everything you saved.",
                                  text: "A saved story leaves this edition once you’ve read two-thirds of it.",
                                  primary: "Back to today’s edition", doPrimary: today,
                                  secondary: "Back to the first story", doSecondary: restart)
        case .clippings where n == 0:
            return EndCardContent(kicker: "Clippings Edition", title: "No clippings yet.",
                                  text: "Clip a story to keep it for good, read or not.",
                                  primary: "Back to today’s edition", doPrimary: today,
                                  secondary: "Saved Edition", doSecondary: saved)
        case .clippings:
            return EndCardContent(kicker: "End of your Clippings Edition", title: "That’s all your clippings.",
                                  text: "Clipped stories stay until you take them out with the clip badge.",
                                  primary: "Back to today’s edition", doPrimary: today,
                                  secondary: "Back to the first story", doSecondary: restart)
        case .posts:
            return EndCardContent(kicker: "", title: "Those are the newest stories with posts.",
                                  text: "X and Instagram posts come mostly with the sports roundups.",
                                  primary: "Back to today’s edition", doPrimary: today,
                                  secondary: "Back to the first story", doSecondary: restart)
        case .main(let edition):
            let more = store.moreOfTodayCount
            let moreOfToday: () -> Void = { if motion.canUseEdition { store.showMoreOfToday() } }
            let all: String = n == 0 ? "You’ve read all of the \(edition.title)."
                : n == 1 ? "That’s the \(edition.title)’s last story." : "That’s all \(n) stories in the \(edition.title)."
            // A new edition came while the reader was in this one.
            if let due = store.newEdition {
                let open: () -> Void = { if motion.canUseEdition { Task { await store.openNewEdition() } } }
                return EndCardContent(kicker: "", title: "Your \(due.title) is ready.",
                                      text: "\(all) \(note)",
                                      primary: "Open the \(due.title)", doPrimary: open,
                                      secondary: more > 0 ? "More" : "Back to the first story",
                                      doSecondary: more > 0 ? moreOfToday : restart)
            }
            if more > 0 {
                // Under it, only the day's surprise, when the next edition comes and the weather, and More (the
                // owner, Dec. 8 and 10, 2026).
                let footer: String = [store.nextLine, store.weatherLine].compactMap { $0 }.joined(separator: " ")
                let tapMore: () -> Void = {
                    store.endTapped("more")
                    moreOfToday()
                }
                return EndCardContent(kicker: "", title: "You’re caught up.", text: "",
                                      primary: "More", doPrimary: tapMore, secondary: nil,
                                      surprise: true, footer: footer)
            }
            return EndCardContent(kicker: "", title: "That’s everything so far.",
                                  text: "You’ve seen today’s stories. \(store.nextLine) \(note)",
                                  primary: "Back to the first story", doPrimary: restart,
                                  secondary: "Your Saved Edition", doSecondary: saved)
        case .moreOfToday:
            if let due = store.newEdition {
                let open: () -> Void = { if motion.canUseEdition { Task { await store.openNewEdition() } } }
                return EndCardContent(kicker: "", title: "Your \(due.title) is ready.",
                                      text: "You’ve seen today’s other stories. \(note)",
                                      primary: "Open the \(due.title)", doPrimary: open,
                                      secondary: "Back to the first story", doSecondary: restart)
            }
            return EndCardContent(kicker: "", title: "That’s everything so far.",
                                  text: "You’ve seen today’s stories. \(store.nextLine) \(note)",
                                  primary: "Back to the first story", doPrimary: restart,
                                  secondary: "Back to the \(store.mainTitle)", doSecondary: today)
        }
    }

    /// Where the stories came from, in a few words.
    private static func sourceNote(_ store: EditionStore) -> String {
        switch store.source {
        case .demo where store.offline:
            return "These are made-up demo stories: the app couldn’t reach adn.com."
        case .demo:
            return "These are made-up demo stories."
        case .live(let date):
            return "From \(feedName(store)), \(stamp(date))."
        case .saved(let date):
            return "From \(feedName(store)), \(stamp(date)); offline now."
        }
    }

    private static func feedName(_ store: EditionStore) -> String {
        store.order == .editors ? "adn.com’s homepage" : "adn.com’s latest stories"
    }

    /// "6:42 AM" today, "Dec 3, 6:42 AM" before.
    private static func stamp(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        if Calendar.current.isDateInToday(date) { return time }
        return date.formatted(.dateTime.month(.abbreviated).day()) + ", " + time
    }
}

/// The end of the edition's card (the mockup's end card): where the reader is, and one or two buttons on. At the
/// end of the day's edition with more stories today, only "You're caught up." and More (the owner, Dec. 8, 2026).
struct EndCardFace: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    var live = false

    var body: some View {
        let end = EndCardContent.make(store: store, motion: motion)
        VStack(alignment: .leading, spacing: 0) {
            if !end.kicker.isEmpty {
                Kicker(text: end.kicker)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.bottom, 10)
            }
            StyledLabel(text: end.title, style: .listHeading, color: Theme.black, isHeader: true, maxLines: 2)
            if !end.text.isEmpty {
                Text(end.text)
                    .textStyle(.byline, color: Theme.gray)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            if end.surprise, let plan = store.endPlan(), plan.surprise != nil {
                EndSurpriseView(plan: plan)
                    .padding(.top, 14)
            }
            if end.footer.isEmpty {
                Spacer(minLength: 0)
            } else {
                // In the middle of the space between the surprise and More (the owner, Dec. 11, 2026, feedback
                // #99).
                Spacer(minLength: 12)
                Text(end.footer)
                    .textStyle(.byline, color: Theme.gray)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("end-footer")
                Spacer(minLength: 12)
            }
            let primary = VStack(spacing: 2) {
                Text(end.primary)
                    .font(TextStyle.button.font)
                if !end.primarySub.isEmpty {
                    Text(end.primarySub)
                        .font(.custom("Lato-Regular", fixedSize: 11))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.readFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            let secondary = HStack(spacing: 6) {
                if !end.secondaryIcon.isEmpty {
                    Image(systemName: end.secondaryIcon)
                        .font(.system(size: 13, weight: .semibold))
                        .accessibilityHidden(true)
                }
                Text(end.secondary ?? "")
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            let secondaryLook = CardButtonLook(fill: .white, border: Theme.buttonBorder, ink: Theme.buttonInk)
            if live {
                Button(action: end.doPrimary) {
                    primary
                }
                .buttonStyle(.plain)
                .accessibilityLabel(end.primary)
                .accessibilityHint(end.primarySub)
                .padding(.top, end.footer.isEmpty ? 12 : 0)
                if end.secondary != nil {
                    Button(action: end.doSecondary) {
                        secondary
                    }
                    .buttonStyle(CardButtonStyle(look: secondaryLook))
                    .padding(.top, 6)
                }
            } else {
                primary
                    .padding(.top, end.footer.isEmpty ? 12 : 0)
                if end.secondary != nil {
                    secondary
                        .modifier(secondaryLook)
                        .padding(.top, 6)
                }
            }
        }
        .padding(EdgeInsets(top: 18, leading: 18, bottom: 16, trailing: 18))
        .frame(width: Motion.cardWidth, height: Motion.cardHeight, alignment: .topLeading)
        .background(Theme.paper)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .allowsHitTesting(live)
    }
}
