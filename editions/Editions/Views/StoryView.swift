import EditionsCore
import SwiftUI

/// A story: its photos stay behind while the text scrolls over them in paper cards. Between passages, a gap the
/// height of the screen (less `nextAt`) lets the next photo show. At the end, the author card, then The Rabbit
/// Hole. Pulling down past the top goes back to the edition, as in the mockup (no close button).
///
/// First pass: the mockup's lead, the photo's zoom-out in the gaps, the caption handoff and the rest at The
/// Rabbit Hole come next.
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

/// The scrolling column: the story card, the text in passages with gaps for the photos, the author card and
/// The Rabbit Hole.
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
            StoryHeadCard(story: story)
            ForEach(passages.indices, id: \.self) { k in
                PassageCard(paragraphs: passages[k])
                    .padding(.top, k == 0 ? 8 : 0)
                if k < passages.count - 1 {
                    Color.clear
                        .frame(height: geometry.gapTotal)
                        .onGeometryChange(for: Double.self) { proxy in
                            Double(proxy.frame(in: .global).minY)
                        } action: { top in
                            // Each photo has its gap: the lead photo's comes after the opening, so it shows
                            // again there, whole.
                            gapMoved(k, top)
                        }
                }
            }
            if let author = story.author, !author.people.isEmpty {
                AuthorCardView(card: author)
                    .padding(.top, 14)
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

private struct StoryHeadCard: View {
    let story: Story

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Kicker(text: story.kicker)
                Spacer()
                SaveClipButtons(story: story)
            }
            Text(story.title)
                .font(.system(.title, design: .serif, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("story-heading")
                .accessibilityAddTraits(.isHeader)
            Text([story.byline, story.mins > 0 ? "\(story.mins) min read" : ""].filter { !$0.isEmpty }
                .joined(separator: " · "))
                .font(.system(.caption))
                .foregroundStyle(Theme.muted)
        }
        .paperCard()
    }
}

private struct PassageCard: View {
    let paragraphs: [[Run]]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(paragraphs.indices, id: \.self) { k in
                let runs = paragraphs[k]
                if runs.first?.subhead == true {
                    Text(runs.map(\.text).joined())
                        .font(.system(.headline))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                } else {
                    Text(Self.attributed(runs))
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(Theme.body)
                        .lineSpacing(4)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .tint(Theme.link)
        .paperCard(padding: EdgeInsets(top: 20, leading: 22, bottom: 22, trailing: 22))
    }

    static func attributed(_ runs: [Run]) -> AttributedString {
        var out = AttributedString()
        for run in runs {
            var piece = AttributedString(run.text)
            var intent: InlinePresentationIntent = []
            if run.bold { intent.insert(.stronglyEmphasized) }
            if run.italic { intent.insert(.emphasized) }
            if !intent.isEmpty { piece.inlinePresentationIntent = intent }
            if !run.link.isEmpty, let url = URL(string: run.link) {
                piece.link = url
                piece.underlineStyle = Text.LineStyle.single
            }
            out += piece
        }
        return out
    }
}

private struct AuthorCardView: View {
    let card: AuthorCard

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Kicker(text: card.label)
            ForEach(card.people.indices, id: \.self) { k in
                let person = card.people[k]
                VStack(alignment: .leading, spacing: 4) {
                    Text(person.name)
                        .font(.system(.headline))
                        .foregroundStyle(Theme.ink)
                    if !person.bio.isEmpty {
                        Text(person.bio)
                            .font(.system(.subheadline))
                            .foregroundStyle(Theme.body)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if !person.org.isEmpty {
                        Text(person.org)
                            .font(.system(.subheadline))
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
        }
        .paperCard(padding: EdgeInsets(top: 18, leading: 20, bottom: 20, trailing: 20))
    }
}

/// The Rabbit Hole: stories to read next. One the app has opens here; others open on adn.com.
private struct RabbitHoleCard: View {
    @Environment(EditionStore.self) private var store
    @Environment(\.openURL) private var openURL
    let related: Related
    let openStory: (Story) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(related.head)
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            if !related.sub.isEmpty {
                Text(related.sub)
                    .font(.system(.subheadline))
                    .foregroundStyle(Theme.muted)
            }
            ForEach(related.items.indices, id: \.self) { k in
                let item = related.items[k]
                Button {
                    if let next = store.story(item.id) {
                        openStory(next)
                    } else if let url = URL(string: item.href) {
                        openURL(url)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title)
                            .font(.system(.body, design: .serif, weight: .medium))
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        if !item.meta.isEmpty {
                            Text(item.meta)
                                .font(.system(.caption))
                                .foregroundStyle(Theme.muted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if k < related.items.count - 1 {
                    Divider().overlay(Theme.rule)
                }
            }
        }
        .paperCard(padding: EdgeInsets(top: 18, leading: 20, bottom: 12, trailing: 20))
    }
}
