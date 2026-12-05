import EditionsCore
import SwiftUI

/// A story's edition card, as in the mockup: 244 by 300 points, in adn.com's type. Section (with a gold or blue
/// badge once saved or clipped), headline (up to four lines), summary (two), a rule, reading time and photos,
/// then Save, Clip and Read. `live`: the card in the middle of the edition, whose buttons work and whose
/// headline the UI test finds; side cards and the copies drawn as a story opens or comes in are pictures.
struct EditionCardFace: View {
    let story: Story
    let index: Int
    var live = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                Kicker(text: story.kicker)
                    .lineLimit(1)
                Spacer(minLength: 0)
                CardBadges(story: story, live: live)
            }
            StyledLabel(text: story.title, style: .cardHeadline, color: Theme.ink,
                        identifier: live ? "story-title-\(index)" : nil, maxLines: 4)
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
            Text(readingMeta(story))
                .textStyle(.byline, color: Theme.gray)
                .lineLimit(1)
                .padding(.top, 8)
            CardButtons(story: story, index: index)
                .padding(.top, 12)
        }
        .padding(EdgeInsets(top: 18, leading: 18, bottom: 16, trailing: 18))
        .frame(width: Motion.cardWidth, height: Motion.cardHeight, alignment: .topLeading)
        .background(Theme.paper)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .allowsHitTesting(live)
    }
}

/// The badges on a saved or clipped story's card: tap one to take the story off that list.
struct CardBadges: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    let story: Story
    let live: Bool

    var body: some View {
        HStack(spacing: 4) {
            if store.isSaved(story) {
                badge("bookmark.fill", fill: Theme.savedBorder,
                      label: "Saved. Take it out of your Saved Edition") { store.toggleSave(story) }
            }
            if store.isClipped(story) {
                badge("paperclip", fill: Theme.clipInk,
                      label: "Clipped. Take it out of your Clippings Edition") { store.toggleClip(story) }
            }
        }
    }

    private func badge(_ icon: String, fill: Color, label: String, action: @escaping () -> Void) -> some View {
        Button {
            if live && motion.canUseEdition { action() }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(fill, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The card's buttons, as in the mockup: Save (gold once saved), Clip (a paperclip, blue once clipped) and
/// Read.
struct CardButtons: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    let story: Story
    let index: Int

    var body: some View {
        let saved = store.isSaved(story), clipped = store.isClipped(story)
        HStack(spacing: 8) {
            Button {
                if motion.canUseEdition { store.toggleSave(story) }
            } label: {
                Label(saved ? "Saved" : "Save", systemImage: saved ? "bookmark.fill" : "bookmark")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(CardButtonStyle(fill: saved ? Theme.savedFill : .white,
                                         border: saved ? Theme.savedBorder : Theme.buttonBorder,
                                         ink: saved ? Theme.savedInk : Theme.buttonInk))
            .accessibilityLabel(saved ? "Saved. Take it out of your Saved Edition" : "Save to your Saved Edition")
            Button {
                if motion.canUseEdition { store.toggleClip(story) }
            } label: {
                Image(systemName: "paperclip")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(CardButtonStyle(fill: clipped ? Theme.clipFill : .white,
                                         border: clipped ? Theme.clipInk : Theme.buttonBorder,
                                         ink: clipped ? Theme.clipInk : Theme.buttonInk))
            .accessibilityLabel(clipped ? "Clipped. Take it out of your Clippings Edition" : "Clip to your Clippings Edition")
            Button {
                motion.openStory(index)
            } label: {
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

/// What the end of an edition says, and its two ways on (the mockup's endCard, for the app's editions).
struct EndCardContent {
    var kicker: String
    var title: String
    var text: String
    var primary: String
    var primarySub: String = ""
    var doPrimary: () -> Void
    var secondary: String
    var doSecondary: () -> Void

    static func make(store: EditionStore, motion: EditionMotion) -> EndCardContent {
        let n = store.stories.count
        let restart: () -> Void = { motion.restart() }
        let today: () -> Void = { if motion.canUseEdition { store.startMorning() } }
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
        case .morning:
            let more = store.feed.moreOfToday.count
            if more > 0 {
                let moreOfToday: () -> Void = { if motion.canUseEdition { store.showMoreOfToday() } }
                return EndCardContent(kicker: "End of this edition", title: "You’re caught up.",
                                      text: "That’s all \(n) stories in the Morning Edition. \(note)",
                                      primary: "More of today", primarySub: "\(more) more stories from today",
                                      doPrimary: moreOfToday,
                                      secondary: "Back to the first story", doSecondary: restart)
            }
            return EndCardContent(kicker: "End of this edition", title: "That’s everything so far.",
                                  text: "You’ve seen today’s stories. \(note)",
                                  primary: "Back to the first story", doPrimary: restart,
                                  secondary: "Your Saved Edition", doSecondary: saved)
        case .moreOfToday:
            return EndCardContent(kicker: "End of this edition", title: "That’s everything so far.",
                                  text: "You’ve seen today’s stories. \(note)",
                                  primary: "Back to the first story", doPrimary: restart,
                                  secondary: "Back to the Morning Edition", doSecondary: today)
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
            return "From adn.com, \(stamp(date))."
        case .saved(let date):
            return "From adn.com, \(stamp(date)); offline now."
        }
    }

    /// "6:42 AM" today, "Dec 3, 6:42 AM" before.
    private static func stamp(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        if Calendar.current.isDateInToday(date) { return time }
        return date.formatted(.dateTime.month(.abbreviated).day()) + ", " + time
    }
}

/// The end of the edition's card (the mockup's end card): where the reader is, and two buttons on.
struct EndCardFace: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    var live = false

    var body: some View {
        let end = EndCardContent.make(store: store, motion: motion)
        VStack(alignment: .leading, spacing: 0) {
            Kicker(text: end.kicker)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            StyledLabel(text: end.title, style: .listHeading, color: Theme.black, isHeader: true, maxLines: 2)
                .padding(.top, 10)
            Text(end.text)
                .textStyle(.byline, color: Theme.gray)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
            Spacer(minLength: 0)
            Button(action: end.doPrimary) {
                VStack(spacing: 2) {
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
            }
            .buttonStyle(.plain)
            .accessibilityLabel(end.primary)
            .accessibilityHint(end.primarySub)
            .padding(.top, 12)
            Button(action: end.doSecondary) {
                Text(end.secondary)
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(CardButtonStyle(fill: .white, border: Theme.buttonBorder, ink: Theme.buttonInk))
            .padding(.top, 6)
        }
        .padding(EdgeInsets(top: 18, leading: 18, bottom: 16, trailing: 18))
        .frame(width: Motion.cardWidth, height: Motion.cardHeight, alignment: .topLeading)
        .background(Theme.paper)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .allowsHitTesting(live)
    }
}
