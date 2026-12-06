import EditionsCore
import Foundation
import Observation

/// Which edition is on screen.
enum EditionKind: Equatable {
    case morning, moreOfToday, saved, clippings

    var title: String {
        switch self {
        case .morning: return "Morning Edition"
        case .moreOfToday: return "More of Today"
        case .saved: return "Saved Edition"
        case .clippings: return "Clippings Edition"
        }
    }

    /// Its name in our CDP's records.
    var record: String {
        switch self {
        case .morning: return "morning"
        case .moreOfToday: return "more_of_today"
        case .saved: return "saved"
        case .clippings: return "clippings"
        }
    }
}

/// Where the stories on screen came from.
enum FeedSource: Equatable {
    /// The made-up demo stories: the first launch before adn.com answers, no connection, or the UI test.
    case demo
    /// adn.com's feed (the homepage's, or the latest stories when the homepage feed didn't answer), fetched
    /// at this time.
    case live(Date)
    /// The last feed the phone fetched, from this time, while it can't reach adn.com.
    case saved(Date)
}

/// The app's state: the stories it has, the edition on screen, and the reader's saved, clipped and read
/// stories (kept on the phone). The rules themselves live in EditionsCore's `Reader`.
///
/// Stories come from adn.com's feed. Saved and clipped stories are kept on the phone too, so they stay in
/// the Saved and Clippings editions after they leave the feed.
@Observable
final class EditionStore {
    private(set) var feed: Feed
    private(set) var source: FeedSource = .demo
    /// The feed's order: the homepage editors', or Anchorage first for adn.com's latest stories.
    private(set) var order: ADNFeed.Order = .editors
    private(set) var loading = false
    /// The last try at adn.com didn't work.
    private(set) var offline = false
    private(set) var reader: Reader
    private(set) var kind: EditionKind = .morning
    private(set) var stories: [Story] = []
    /// The page on screen: a story's index, or `stories.count` for the edition's end. It goes back to the first
    /// story in the same change that brings a new edition, so the pager never shows the new edition at the old
    /// page (after More of today, its end instead of its first story).
    var page = 0
    /// Counts editions shown, so the pager starts afresh with each.
    private(set) var edition = 0
    /// Saved and clipped stories, whatever feed they came from.
    private var kept: [Story] = []
    /// How far into each story the reader got, and how much they read (`Reading`). Kept out of observation:
    /// it changes as the reader scrolls, and only the moment a story counts as read touches what's drawn.
    @ObservationIgnored private var readings: [String: Reading] = [:]
    /// The story the reader is in now, and since when (seconds).
    @ObservationIgnored private var readingNow: String?
    @ObservationIgnored private var openedAt: Double?
    /// The edition on screen as recorded for our CDP (EventRecorder), and why each of its stories is there.
    @ObservationIgnored private(set) var editionID = UUID()
    @ObservationIgnored private var why: [String: Why] = [:]

    private let defaults: UserDefaults
    private let live: Bool
    private static let readerKey = "reader.v1"
    private static let keptKey = "kept.v1"
    private static let readingsKey = "readings.v1"
    private static let orderKey = "feed.order"
    /// adn.com's feed as last fetched, so the app opens on real stories even before it's online.
    private static var feedFile: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("adn-feed.xml")
    }

    /// `live`: read adn.com's feed (false for the UI test, which uses the demo stories).
    init(feed: Feed, defaults: UserDefaults, live: Bool) {
        self.feed = feed
        self.defaults = defaults
        self.live = live
        if let data = defaults.data(forKey: Self.readerKey),
           let saved = try? JSONDecoder().decode(Reader.self, from: data) {
            reader = saved
        } else {
            reader = Reader()
        }
        if let data = defaults.data(forKey: Self.keptKey),
           let saved = try? JSONDecoder().decode([Story].self, from: data) {
            kept = saved
        }
        if let data = defaults.data(forKey: Self.readingsKey),
           let saved = try? JSONDecoder().decode([String: Reading].self, from: data) {
            readings = saved
        }
        if live, let saved = Self.savedFeed(defaults) {
            self.feed = saved.feed
            order = saved.order
            source = .saved(saved.date)
        }
        startMorning()
    }

    var title: String { kind.title }

    /// Every story the app has: today's and the reader's saved and clipped ones.
    var library: [Story] {
        var seen = Set<String>()
        return (feed.all + kept).filter { seen.insert($0.id).inserted }
    }

    func story(_ id: String) -> Story? { library.first { $0.id == id } }

    func isSaved(_ story: Story) -> Bool { reader.isSaved(story.id) }
    func isClipped(_ story: Story) -> Bool { reader.isClipped(story.id) }
    var savedCount: Int { reader.savedEdition(from: library).count }
    var clippingsCount: Int { reader.clippingsEdition(from: library).count }

    // MARK: - adn.com

    /// Fetches adn.com's homepage feed and starts the morning edition from it, in the editors' order; when the
    /// homepage feed doesn't answer, adn.com's latest stories, Anchorage first. Without a connection, the
    /// stories already on screen stay (the last feed fetched, or the demo stories).
    @MainActor
    func loadLive() async {
        guard live, !loading else { return }
        loading = true
        defer { loading = false }
        for (url, order) in [(ADNFeed.homepage, ADNFeed.Order.editors), (ADNFeed.latest, ADNFeed.Order.anchorageFirst)] {
            guard let fresh = await fetch(url, order: order) else { continue }
            offline = false
            // The edition's first photos are analyzed before it shows, so they appear framed (PhotoLab); a
            // slow connection doesn't hold it up for more than a couple of seconds.
            let leads: [Photo] = fresh.morning.prefix(3).compactMap { $0.imgs.first }
            await PhotoLab.shared.prepare(leads, within: 2.5)
            self.order = order
            use(fresh, from: .live(Date()))
            return
        }
        // Keep what's on screen.
        offline = true
    }

    /// One feed's editions, saved on the phone for the next launch; nil if it can't be fetched or read.
    @MainActor
    private func fetch(_ url: URL, order: ADNFeed.Order) async -> Feed? {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode ?? 200 == 200,
              let parsed = try? await Task.detached(priority: .userInitiated, operation: {
                  try ADNFeed.stories(data)
              }).value else { return nil }
        // Stories the feed gives no photo: their lead art from adn.com (feedback #41).
        let stories: [Story] = await LeadArts.shared.filled(parsed)
        let fresh = ADNFeed.feed(from: stories, order: order)
        guard !fresh.morning.isEmpty else { return nil }
        try? data.write(to: Self.feedFile, options: .atomic)
        defaults.set(order.rawValue, forKey: Self.orderKey)
        return fresh
    }

    /// Fetches the feed again when it's more than `age` seconds old (coming back to the app later).
    @MainActor
    func refresh(olderThan age: TimeInterval) async {
        switch source {
        case .live(let date) where Date().timeIntervalSince(date) < age: return
        default: await loadLive()
        }
    }

    private func use(_ fresh: Feed, from: FeedSource) {
        feed = fresh
        source = from
        // Readings of stories the app no longer has go (until there's a log of them to keep: edition-engine.md).
        let ids = Set(library.map(\.id))
        readings = readings.filter { ids.contains($0.key) }
        startMorning()
    }

    private static func savedFeed(_ defaults: UserDefaults) -> (feed: Feed, order: ADNFeed.Order, date: Date)? {
        // A feed saved before the homepage feed was the latest stories'.
        let order = defaults.string(forKey: orderKey).flatMap(ADNFeed.Order.init(rawValue:)) ?? .anchorageFirst
        guard let data = try? Data(contentsOf: feedFile), let parsed = try? ADNFeed.stories(data) else { return nil }
        let feed = ADNFeed.feed(from: LeadArts.shared.kept(parsed), order: order)
        guard !feed.morning.isEmpty else { return nil }
        let date = (try? FileManager.default.attributesOfItem(atPath: feedFile.path)[.modificationDate]) as? Date
        return (feed, order, date ?? Date())
    }

    // MARK: - Editions

    /// The morning edition: the homepage's top three stories the reader hasn't read, then saved stories that
    /// haven't had their turn, then the homepage's other stories, leaving out any read.
    func startMorning() {
        reader.resetShown()
        show(.morning, fresh: feed.morning + feed.moreOfToday, top: Reader.topStories)
    }

    func showMoreOfToday() {
        // A More tap: the main measure of engagement, with finishing the edition (edition-engine.md).
        record("more_tapped", ["edition_size": .number(Double(stories.count))])
        show(.moreOfToday, fresh: feed.moreOfToday, top: 0)
    }

    /// The stories More of today would bring.
    var moreOfTodayCount: Int { reader.nextEdition(all: library, fresh: feed.moreOfToday, top: 0).list.count }

    func showSaved() {
        let list: [Story] = reader.savedEdition(from: library)
        present(.saved, list, why: list.map { _ in Why(.list) })
    }

    func showClippings() {
        let list: [Story] = reader.clippingsEdition(from: library)
        present(.clippings, list, why: list.map { _ in Why(.list) })
    }

    func toggleSave(_ story: Story) {
        reader.toggleSave(story.id)
        record(reader.isSaved(story.id) ? "saved" : "unsaved", story: story.id)
        persist()
    }

    func toggleClip(_ story: Story) {
        reader.toggleClip(story.id)
        record(reader.isClipped(story.id) ? "clipped" : "unclipped", story: story.id)
        persist()
    }

    /// The page on screen: a swipe on the edition, or reading on to the next story. Recorded when it changes:
    /// a card seen and not opened is a story swiped past (for the top-three repeat rule).
    func turn(to i: Int) {
        let changed: Bool = i != page
        page = i
        guard changed else { return }
        if stories.indices.contains(i) {
            record("card_shown", story: stories[i].id, ["position": .number(Double(i))])
        } else if i == stories.count {
            let read: Int = stories.filter { reader.isRead($0.id) }.count
            record("edition_end", ["size": .number(Double(stories.count)), "read": .number(Double(read))])
        }
    }

    /// Why a story is in the edition on screen, for feedback notes.
    func whyLine(_ story: Story) -> String? { why[story.id]?.line }

    /// The screen shows a story's text from `top` to `bottom` (fractions of the text; either can be past its
    /// ends). Only touches the state when the story first counts as read, so scrolling doesn't redraw every
    /// view that reads it.
    func look(_ story: Story, top: Double, bottom: Double) {
        let now: Double = Date().timeIntervalSinceReferenceDate
        if readingNow != story.id {
            if let id = readingNow { leave(id, at: now) }
            readingNow = story.id
            openedAt = now
            // Its place in the edition, or a detour (a Rabbit Hole story).
            var place: [String: EventValue] = ["detour": .flag(true)]
            if let at = stories.firstIndex(where: { $0.id == story.id }) { place = ["position": .number(Double(at))] }
            record("story_opened", story: story.id, place)
        }
        var r: Reading = readings[story.id] ?? Reading(words: story.wordCount)
        r.look(top: top, bottom: bottom, at: now)
        readings[story.id] = r
        countIfRead(story.id)
    }

    /// The reader has left the story they were in (back to the edition, on to another story, or out of the app).
    func leaveStory() {
        guard let id = readingNow else { return }
        leave(id, at: Date().timeIntervalSinceReferenceDate)
        readingNow = nil
    }

    /// How far into a story the reader got and how much they read, for feedback notes.
    func readingSummary(_ story: Story) -> String? { readings[story.id]?.summary }

    private func leave(_ id: String, at time: Double) {
        readings[id]?.leave(at: time)
        countIfRead(id)
        if let r = readings[id] {
            // How much of it was read (all visits so far), and this visit's time.
            var d: [String: EventValue] = [
                "read": .rounded(r.read), "furthest": .rounded(r.furthest), "words": .number(Double(r.words)),
                "seconds_reading": .rounded(r.seconds, 1), "counts_as_read": .flag(r.isRead), "finished": .flag(r.finished),
            ]
            if let t0 = openedAt { d["seconds"] = .rounded(time - t0, 1) }
            if let p = r.pace { d["pace"] = .number(p.rounded()) }
            record("story_left", story: id, d)
        }
        openedAt = nil
        if let data = try? JSONEncoder().encode(readings) {
            defaults.set(data, forKey: Self.readingsKey)
        }
    }

    private func countIfRead(_ id: String) {
        guard let r = readings[id], r.isRead, !reader.isRead(id) else { return }
        reader.markRead(id)
        record("story_read", story: id, ["words": .number(Double(r.words))])
        persist()
    }

    private func show(_ kind: EditionKind, fresh: [Story], top: Int) {
        let next = reader.nextEdition(all: library, fresh: fresh, top: top)
        reader.begin(saved: next.saved, fresh: next.fresh)
        present(kind, next.list, why: next.why)
        persist()
    }

    private func present(_ next: EditionKind, _ list: [Story], why reasons: [Why]) {
        kind = next
        stories = list
        page = 0
        edition += 1
        // Recorded with why each story is there ("Why this story"), and its first card shown.
        editionID = UUID()
        why = [:]
        for (s, w) in zip(list, reasons) where why[s.id] == nil { why[s.id] = w }
        EventRecorder.shared.edition(EditionRecord(id: editionID, kind: next.record, stories: list.map(\.id), why: reasons))
        record("edition_started", ["kind": .text(next.record), "size": .number(Double(list.count))])
        if let first = list.first { record("card_shown", story: first.id, ["position": .number(0)]) }
        // The photos, analyzed in the order they'll be seen: each story's first photo, then the rest.
        let leads: [Photo] = list.compactMap { $0.imgs.first }
        let others: [Photo] = list.flatMap { $0.imgs.dropFirst() }
        Task { @MainActor in
            PhotoLab.shared.want(leads + others)
        }
    }

    private func record(_ kind: String, story: String? = nil, _ data: [String: EventValue] = [:]) {
        EventRecorder.shared.record(kind, story: story, edition: editionID, data)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(reader) {
            defaults.set(data, forKey: Self.readerKey)
        }
        let keep = library.filter { reader.isSaved($0.id) || reader.isClipped($0.id) }
        if keep.map(\.id) != kept.map(\.id) {
            kept = keep
            if let data = try? JSONEncoder().encode(keep) {
                defaults.set(data, forKey: Self.keptKey)
            }
        }
    }
}
