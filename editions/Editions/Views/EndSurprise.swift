import EditionsCore
import SwiftUI
import UIKit

/// The end card's surprise, under "You're caught up." (the owner, Dec. 10, 2026: "We can delight them with a
/// surprise at the end each time"; docs/adn-app/end-card.md): the reader's day in words, their streak, the parts
/// of Alaska they read about, a reporter to meet, today's postcard to send a friend, "How was today's edition?",
/// the stories saved for later, or the daylight. EditionsCore's `EndCardPick` chose which; the numbers are read
/// as the card is drawn.
struct EndSurpriseView: View {
    @Environment(EditionStore.self) private var store
    let plan: EndPlan

    var body: some View {
        Group {
            switch plan.surprise {
            case .wordsRead?: wordsRead
            case .streak?: streak
            case .places?: places
            case .reporter?: reporter
            case .postcard?: postcard
            case .rateEdition?: rateEdition
            case .saved?: saved
            case .daylight?: daylight
            case nil: EmptyView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("end-surprise")
    }

    // MARK: The surprises

    private var wordsRead: some View {
        let day = store.readingToday
        let milestone: Int? = store.wordMilestoneToday
        let line: String = milestone.map { EndCardText.milestoneLine($0) }
            ?? EndCardText.wordsLine(words: day.words, seconds: day.seconds) ?? "Thanks for reading the Daily News."
        return block("Your day", big: EndCardText.words(day.words), line: line)
    }

    private var streak: some View {
        let n: Int = store.streakNow
        return block("Your streak", big: EndCardText.streak(n),
                     line: EndCardText.streakLine(n, milestone: store.streakMilestoneToday))
    }

    private var places: some View {
        let named: [StoryTraits.Place] = store.readingToday.places
            .compactMap { StoryTraits.Place(rawValue: $0) }
            .filter { $0 != .statewide && $0 != .outside }
        return VStack(alignment: .leading, spacing: 6) {
            kicker("Around Alaska")
            Text(EndCardText.places(named))
                .font(.custom("PTSerif-Bold", fixedSize: 18))
                .foregroundStyle(Theme.black)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Text(EndCardText.placesLine(named.count))
                .textStyle(.byline, color: Theme.gray)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private var reporter: some View {
        if let p = plan.reporter {
            VStack(alignment: .leading, spacing: 6) {
                kicker("Meet the reporter")
                HStack(alignment: .center, spacing: 12) {
                    RemotePicture(url: URL(string: p.img))
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(p.name)
                            .font(.custom("PTSerif-Bold", fixedSize: 18))
                            .foregroundStyle(Theme.black)
                            .lineLimit(1)
                        if let title = plan.reporterStory {
                            Text("Wrote “\(title)”")
                                .textStyle(.byline, color: Theme.gray)
                                .lineLimit(2)
                        }
                    }
                }
                Text(EndCardText.firstSentence(p.bio))
                    .textStyle(.byline, color: Theme.ink)
                    .lineLimit(2)
            }
        }
    }

    @ViewBuilder
    private var postcard: some View {
        if let scene = plan.scenery {
            let n = store.postcardNumber(scene)
            VStack(alignment: .leading, spacing: 6) {
                kicker(EndCardText.postcard(n.number, of: n.of))
                Text(scene.caption)
                    .textStyle(.byline, color: Theme.ink)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                button("Send it to a friend", icon: "paperplane") {
                    store.endTapped("postcard")
                    Task { await Postcard.send(scene, store: store) }
                }
                .padding(.top, 4)
            }
        }
    }

    private var rateEdition: some View {
        let chosen: Rating? = store.editionRating()
        return VStack(alignment: .leading, spacing: 8) {
            kicker("One question")
            Text("How was today’s edition?")
                .font(.custom("PTSerif-Bold", fixedSize: 20))
                .foregroundStyle(Theme.black)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            RatingButtons(chosen: chosen, id: "edition-rate", words: Self.ratingWords) { r in
                store.endTapped("rate_" + r.rawValue)
                store.rateEdition(r)
            }
            if chosen != nil {
                Text("Thanks. It helps tune your editions.")
                    .textStyle(.byline, color: Theme.gray)
                    .lineLimit(1)
            }
        }
    }

    /// The answers to "How was today's edition?", Not great on the left (as the owner put Not really there).
    static let ratingWords: [Rating: String] = [.down: "Not great", .meh: "OK", .up: "Great"]

    private var saved: some View {
        VStack(alignment: .leading, spacing: 6) {
            kicker("Saved for later")
            Text(EndCardText.saved(store.savedCount))
                .font(.custom("PTSerif-Bold", fixedSize: 22))
                .foregroundStyle(Theme.black)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            button("Read them now", icon: "bookmark") {
                store.endTapped("saved")
                store.showSaved()
            }
            .padding(.top, 4)
        }
    }

    private var daylight: some View {
        let town = EditionStore.town
        let now = Date()
        let day = Daylight.day(now, in: town)
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = TimeZone(identifier: town.timeZone) ?? .current
        var line: String = ""
        if let change = Daylight.changeText(now, in: town) {
            line = String(change.prefix(1)).uppercased() + String(change.dropFirst()) + "."
        }
        if let rise = day.sunrise, let set = day.sunset {
            line += (line.isEmpty ? "" : " ") + "Sunrise \(rise.formatted(style)), sunset \(set.formatted(style)) in \(town.name)."
        }
        let big: String = day.length <= 0 ? "No sunrise today" : day.length >= 86400 ? "The sun won’t set today"
            : Daylight.lengthText(day.length) + " of daylight"
        return block("Daylight", big: big, line: line)
    }

    // MARK: Parts

    private func kicker(_ text: String) -> some View {
        Text(text.uppercased())
            .font(TextStyle.label.font)
            .tracking(0.6)
            .foregroundStyle(Theme.gray)
            .lineLimit(1)
    }

    private func block(_ label: String, big: String, line: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            kicker(label)
            Text(big)
                .font(.custom("PTSerif-Bold", fixedSize: 22))
                .foregroundStyle(Theme.black)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            if !line.isEmpty {
                Text(line)
                    .textStyle(.byline, color: Theme.gray)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func button(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(TextStyle.button.font)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 38)
        }
        .buttonStyle(CardButtonStyle(look: CardButtonLook(fill: .white, border: Theme.buttonBorder, ink: Theme.buttonInk)))
        .accessibilityLabel(title)
    }
}

/// Today's postcard, to send a friend (the owner, Dec. 10, 2026: "I like the idea of a postcard you can send to a
/// friend, which tells them about the app"): the scenery behind the end card, with its caption and credit, and
/// ADN's logo, as a picture for the share sheet, with a line about the app.
@MainActor
enum Postcard {
    /// Where a friend can get the app. The owner, Dec. 10, 2026: "No link until launch, then we'll decide where it
    /// goes later." Until then, the message names the app without a link.
    static let appLink: String? = nil

    static var message: String {
        var s = "A postcard from Alaska, from the Anchorage Daily News. Sent with ADN Editions, the Daily News’s app."
        if let link = appLink { s += " " + link }
        return s
    }

    static func send(_ scene: Scenery, store: EditionStore) async {
        guard let url = URL(string: scene.photo.src), let photo = await ImageLoader.shared.image(url) else { return }
        let renderer = ImageRenderer(content: PostcardImage(photo: photo, caption: scene.caption))
        renderer.scale = 1
        guard let image = renderer.uiImage, let top = topController() else { return }
        let sheet = UIActivityViewController(activityItems: [image, message], applicationActivities: nil)
        sheet.completionWithItemsHandler = { type, completed, _, _ in
            Task { @MainActor in store.postcardShared(scene, app: type?.rawValue, completed: completed) }
        }
        sheet.popoverPresentationController?.sourceView = top.view
        top.present(sheet, animated: true)
    }

    private static func topController() -> UIViewController? {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        var vc: UIViewController? = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
        while let next = vc?.presentedViewController { vc = next }
        return vc
    }
}

/// The postcard's picture: the photo, and under it "Greetings from Alaska", the caption (with the photographer's
/// credit) and ADN's logo.
struct PostcardImage: View {
    let photo: UIImage
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(uiImage: photo)
                .resizable()
                .scaledToFill()
                .frame(width: 1200, height: 800)
                .clipped()
            HStack(alignment: .bottom, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Greetings from Alaska")
                        .font(.custom("PTSerif-Bold", fixedSize: 46))
                        .foregroundStyle(Theme.black)
                    Text(caption)
                        .font(.custom("PTSerif-Regular", fixedSize: 22))
                        .foregroundStyle(Theme.gray)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 6) {
                    Image("ADNLogo")
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 240)
                    Text("Editions")
                        .font(.custom("Lato-Bold", fixedSize: 20))
                        .foregroundStyle(Theme.black)
                }
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 30)
        }
        .frame(width: 1200)
        .background(Color.white)
    }
}
