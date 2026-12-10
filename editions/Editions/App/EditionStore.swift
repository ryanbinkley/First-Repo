import EditionsCore
import Foundation
import Observation

/// Which edition is on screen.
enum EditionKind: Equatable {
    /// The reader's Early, Late or Daily Edition.
    case main(EditionSchedule.Edition)
    case moreOfToday, saved, clippings

    var title: String {
        switch self {
        case .main(let e): return e.title
        case .moreOfToday: return "More of Today"
        case .saved: return "Saved Edition"
        case .clippings: return "Clippings Edition"
        }
    }

    /// Its name in our CDP's records.
    var record: String {
        switch self {
        case .main(let e): return e.rawValue
        case .moreOfToday: return "more_of_today"
        case .saved: return "saved"
        case .clippings: return "clippings"
        }
    }

    var isMain: Bool {
        if case .main = self { return true }
        return false
    }
}

/// The reader's Early, Late or Daily Edition, kept on the phone until the next one's time: between editions, the
/// app shows the last edition's unread stories (edition-engine.md).
struct MainEdition: Codable {
    var id: UUID
    var edition: EditionSchedule.Edition
    /// The time it's for: the reader's latest edition time when it was made.
    var slot: EditionSchedule.Slot
    var stories: [Story]
    var why: [Why]
    /// The saved stories that led it.
    var led: [String]
    /// When the stories it was made from were fetched (nil: the demo stories).
    var fetched: Date?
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

/// A story to rate in onboarding, and the kind of story it stands for (nil: a stand-in for a kind the feed
/// didn't have).
struct SampleCard: Identifiable {
    let story: Story
    let slot: OnboardingSample.Slot?
    var id: String { story.id }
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
    private(set) var kind: EditionKind = .main(.early)
    /// When the reader's editions come, and which come with a reminder.
    private(set) var schedule: EditionSchedule
    /// The reader's edition now, kept until the next one's time.
    private var main: MainEdition?
    /// The "Your editions" sheet is open (from the edition's name on the masthead, or once to introduce the
    /// editions and their reminders).
    var settingsOpen = false
    private(set) var settingsIntro = false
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
    /// The reader has started on the edition on screen: moved past its first card or opened a story. It's kept
    /// as it is then, even if it was made from stories fetched before its time (feedback #77).
    @ObservationIgnored private var started = false
    /// Photos recorded as shown since the app started (`photoShown`), by place and address.
    @ObservationIgnored private var photosShown: Set<String> = []
    /// Where the reader is with onboarding (EditionsCore's `Onboarding`): the first launch's 8 stories to rate,
    /// then, for two weeks, the same question at the end of stories. Their answers rank their editions.
    private(set) var onboarding: Onboarding?
    /// The first launch's rating cards are on screen (`OnboardingScreen`).
    private(set) var onboardingOpen = false
    /// The stories to rate, made once there are stories from adn.com (`OnboardingSample`).
    private(set) var sample: [SampleCard] = []
    /// The card on screen in onboarding, for feedback notes.
    @ObservationIgnored var sampleShown: SampleCard?
    /// adn.com's latest stories, fetched for the sample (more kinds of story than the homepage's), and whether
    /// that's been tried.
    @ObservationIgnored private var latestForSample: [Story] = []
    @ObservationIgnored private var latestTried = false
    /// The scenery behind the end of an edition (EditionsCore's `Scenery`): the list our CDP's art bank last gave,
    /// kept on the phone, and when it was fetched.
    private(set) var scenery: [Scenery] = []
    @ObservationIgnored private var sceneryFetched: Date?

    private let defaults: UserDefaults
    /// Reading adn.com, not the UI test's demo stories.
    let live: Bool
    private static let readerKey = "reader.v1"
    private static let scheduleKey = "schedule.v1"
    private static let editionKey = "edition.v1"
    private static let introKey = "editions.intro.v1"
    private static let keptKey = "kept.v1"
    private static let readingsKey = "readings.v1"
    private static let orderKey = "feed.order"
    private static let onboardingKey = "onboarding.v1"
    private static let sceneryKey = "scenery.v1"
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
        schedule = defaults.data(forKey: Self.scheduleKey)
            .flatMap { try? JSONDecoder().decode(EditionSchedule.self, from: $0) } ?? EditionSchedule()
        main = defaults.data(forKey: Self.editionKey).flatMap { try? JSONDecoder().decode(MainEdition.self, from: $0) }
        onboarding = defaults.data(forKey: Self.onboardingKey)
            .flatMap { try? JSONDecoder().decode(Onboarding.self, from: $0) }
        if live {
            scenery = defaults.data(forKey: Self.sceneryKey)
                .flatMap { try? JSONDecoder().decode([Scenery].self, from: $0) } ?? []
        }
        // Stories already been to the end of, from before that was kept (feedback #74).
        for (id, r) in readings where r.finished { reader.markFinished(id) }
        // A reader who hasn't been through onboarding (a new one, or a tester's phone from before it) starts
        // with it; the edition is made under it, and again from their answers.
        if live && !(onboarding?.isFinished ?? false) { onboardingOpen = true }
        if live, let saved = Self.savedFeed(defaults) {
            self.feed = saved.feed
            order = saved.order
            source = .saved(saved.date)
        }
        showEdition()
        keepOffline()
        if onboardingOpen {
            beginOnboarding(again: false)
        } else if let o = onboarding {
            EventRecorder.shared.setOnboarding(o.label)
        }
    }

    var title: String { kind.title }

    /// Every story the app has: today's, the reader's saved and clipped ones, and their edition's.
    var library: [Story] {
        var seen = Set<String>()
        return (feed.all + kept + (main?.stories ?? [])).filter { seen.insert($0.id).inserted }
    }

    func story(_ id: String) -> Story? { library.first { $0.id == id } }

    func isSaved(_ story: Story) -> Bool { reader.isSaved(story.id) }
    func isClipped(_ story: Story) -> Bool { reader.isClipped(story.id) }
    var savedCount: Int { reader.savedEdition(from: library).count }
    var clippingsCount: Int { reader.clippingsEdition(from: library).count }

    // MARK: - adn.com

    /// Fetches adn.com's homepage feed, in the editors' order (when it doesn't answer, adn.com's latest stories,
    /// Anchorage first), for the reader's edition and More of Today. Without a connection, the stories already
    /// on screen stay (the last feed fetched, or the demo stories).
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

    /// New stories from adn.com. The reader's edition stays until the next one's time once it's made from
    /// stories fetched in its own time; the new ones go to More of Today. One made before (from the stories the
    /// phone had when it opened) is made again from these.
    private func use(_ fresh: Feed, from: FeedSource) {
        feed = fresh
        source = from
        // Readings of stories the app no longer has go (until there's a log of them to keep: edition-engine.md).
        let ids = Set(library.map(\.id))
        readings = readings.filter { ids.contains($0.key) }
        makeSample()
        let due: EditionSchedule.Slot = schedule.slot(at: Date())
        if let m = main, m.slot == due, let f = m.fetched, f >= m.slot.start { return }
        // One the reader has started on stays: a story they were about to read isn't swapped for another
        // (feedback #77). The new stories go to More of Today.
        if let m = main, m.slot == due, started, kind.isMain { return }
        startEdition(due, replacing: main?.slot == due)
    }

    /// The reader's edition was made from stories fetched before its time, and adn.com's new ones are on their
    /// way: it will be made again from them, so the screen says it's getting today's stories rather than show
    /// stories about to change (feedback #77).
    var editionWaiting: Bool {
        guard live, loading, kind.isMain, let m = main, m.slot == schedule.slot(at: Date()) else { return false }
        guard let f = m.fetched else { return true }
        return f < m.slot.start
    }

    /// When the stories on screen were fetched (nil: the demo stories).
    private var fetchedAt: Date? {
        switch source {
        case .demo: return nil
        case .live(let date), .saved(let date): return date
        }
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

    /// The reader's edition: the one they have, while it's the latest due (its stories they haven't read);
    /// otherwise the one due now.
    func showEdition() {
        let due: EditionSchedule.Slot = schedule.slot(at: Date())
        if let m = main, m.slot == due {
            let unread: [(Story, Why)] = zip(m.stories, m.why).filter { !reader.isRead($0.0.id) }
            present(.main(m.edition), unread.map { $0.0 }, why: unread.map { $0.1 }, resuming: m.id)
        } else {
            startEdition(due, replacing: false)
        }
    }

    /// A new edition for `slot`: the homepage's top three stories the reader hasn't read, then saved stories
    /// that haven't had their turn, then the homepage's other stories, leaving out any read; 8 stories, or 16 in
    /// a Daily Edition. `replacing`: it takes the place of the reader's edition before that one's time is up
    /// (made from stories fetched before its time, or a new plan), so that one's saved stories get their turn
    /// back.
    private func startEdition(_ slot: EditionSchedule.Slot, replacing: Bool) {
        if replacing, let m = main { reader.undo(led: m.led) }
        reader.resetShown()
        let next = reader.nextEdition(all: library, fresh: feed.morning + feed.moreOfToday, top: Reader.topStories,
                                      size: slot.edition.size, interests: onboarding?.interests)
        reader.begin(saved: next.saved, fresh: next.fresh)
        present(.main(slot.edition), next.list, why: next.why)
        main = MainEdition(id: editionID, edition: slot.edition, slot: slot, stories: next.list, why: next.why,
                           led: next.saved.map(\.id), fetched: fetchedAt)
        saveEdition()
        persist()
    }

    /// A new edition has come since the reader's (by their times).
    var editionDue: Bool { main?.slot != schedule.slot(at: Date()) }

    /// The edition due now, when it's a new one.
    var newEdition: EditionSchedule.Edition? { editionDue ? schedule.slot(at: Date()).edition : nil }

    /// The reader's edition's name ("Late Edition").
    var mainTitle: String { (main?.edition ?? schedule.slot(at: Date()).edition).title }

    /// When the next edition comes: "Your Late Edition comes at 5:00 p.m."
    var nextLine: String {
        let now = Date()
        let next: EditionSchedule.Slot = schedule.next(after: now)
        let calendar: Calendar = .current
        let time: String = EditionSchedule.clock(calendar.component(.hour, from: next.start) * 60
            + calendar.component(.minute, from: next.start))
        let day: String = calendar.isDate(next.start, inSameDayAs: now) ? "" : " tomorrow"
        return "Your \(next.edition.title) comes\(day) at \(time)."
    }

    /// The edition due now, from adn.com's latest stories (or the stories the phone has, without a connection).
    @MainActor
    func openNewEdition() async {
        // A tap on a reminder brings the app back too: the load under way brings the edition.
        guard !loading else { return }
        await loadLive()
        if editionDue || !kind.isMain { showEdition() }
    }

    /// Back to the app: a new edition if one has come (a reminder, or the reader's time), otherwise new stories
    /// for More of Today when the ones the app has are more than an hour old.
    @MainActor
    func becameActive() async {
        keepOffline()
        if editionDue {
            await openNewEdition()
        } else {
            await refresh(olderThan: 3600)
        }
        await loadScenery()
    }

    /// The scenery from our CDP's art bank (`Scenery`), when the app starts and then at most every six hours;
    /// kept on the phone for when it's offline. Not for the UI test's demo stories.
    @MainActor
    func loadScenery() async {
        guard live else { return }
        if let t = sceneryFetched, Date().timeIntervalSince(t) < 6 * 3600 { return }
        sceneryFetched = Date()
        guard let list = await EventRecorder.shared.scenery() else {
            sceneryFetched = nil
            return
        }
        if list != scenery { scenery = list }
        if let data = try? JSONEncoder().encode(list) { defaults.set(data, forKey: Self.sceneryKey) }
    }

    /// The photo behind the edition's end card: scenery in the light of the edition, morning for the Early and
    /// evening for the Late, a different one each day (`Scenery.pick`). None for the Saved and Clippings
    /// editions, or before the list has come.
    var endPhoto: Photo? {
        let edition: EditionSchedule.Edition?
        let date: Date
        switch kind {
        case .main(let e):
            edition = e
            date = main?.slot.start ?? Date()
        case .moreOfToday:
            edition = nil
            date = Date()
        case .saved, .clippings:
            return nil
        }
        return Scenery.pick(scenery, light: Scenery.light(for: edition, at: date), on: date)?.photo
    }

    /// The reader's editions, times and reminders. A new plan (two editions or one) brings its edition now; a
    /// new time brings the edition then, unless it makes another edition due now.
    func setSchedule(_ s: EditionSchedule) {
        guard s != schedule else { return }
        let before: EditionSchedule = schedule
        schedule = s
        if let data = try? JSONEncoder().encode(s) { defaults.set(data, forKey: Self.scheduleKey) }
        var d: [String: EventValue] = ["plan": .text(s.plan.rawValue),
                                       "reminders": .text(s.reminders.map(\.rawValue).sorted().joined(separator: ","))]
        for (e, at) in s.editions { d[e.rawValue] = .text(EditionSchedule.clock(at)) }
        record("editions_changed", d)
        EventRecorder.shared.setSchedule(s, reminders: nil)
        let due: EditionSchedule.Slot = s.slot(at: Date())
        guard var m = main, s.plan == before.plan else {
            startEdition(due, replacing: true)
            return
        }
        guard m.slot != due else { return }
        if due.start > m.slot.start && due.edition != m.edition {
            startEdition(due, replacing: false)
        } else {
            // The same edition at another time: it stays until the next edition's time.
            m.slot = due
            main = m
            saveEdition()
        }
    }

    /// Once, on the reader's phone: the settings sheet, saying what's new, so they can set their times and allow
    /// the reminders.
    func introduceEditions() {
        guard live, !onboardingOpen, !defaults.bool(forKey: Self.introKey) else { return }
        defaults.set(true, forKey: Self.introKey)
        settingsIntro = true
        settingsOpen = true
    }

    func openSettings() {
        settingsIntro = false
        settingsOpen = true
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

    // MARK: - Onboarding

    /// Onboarding from the start: the first launch's (`again`: false), or the reader's "Rate stories again" in
    /// Your editions. Ratings already given stay (a story rated again replaces its rating), and so does the
    /// time it was first finished until it's finished again.
    func beginOnboarding(again: Bool) {
        let o: Onboarding = onboarding ?? Onboarding(variant: .of(live ? Tester.phone : "demo"))
        onboarding = o
        saveOnboarding()
        sample = []
        sampleShown = nil
        settingsOpen = false
        onboardingOpen = true
        record("onboarding_started", ["onboarding": .text(o.label), "again": .flag(again)])
        makeSample()
    }

    /// adn.com's latest stories as well as the homepage's, for the sample to rate; then the sample.
    @MainActor
    func prepareOnboarding() async {
        guard onboardingOpen, sample.isEmpty else { return }
        if live && !latestTried {
            let request = URLRequest(url: ADNFeed.latest, cachePolicy: .reloadIgnoringLocalCacheData,
                                     timeoutInterval: 15)
            if let (data, response) = try? await URLSession.shared.data(for: request),
               (response as? HTTPURLResponse)?.statusCode ?? 200 == 200,
               let parsed = try? await Task.detached(priority: .userInitiated, operation: {
                   try ADNFeed.stories(data)
               }).value {
                latestForSample = parsed
            }
            latestTried = true
        }
        makeSample()
    }

    /// The 8 stories to rate (`OnboardingSample`), from the homepage's stories after its top three (they lead
    /// every edition anyway), then adn.com's latest. Made once, from adn.com's stories just fetched (on the
    /// reader's phone, never the demo stories), so it doesn't change while the reader rates.
    private func makeSample() {
        guard onboardingOpen, sample.isEmpty, let o = onboarding else { return }
        if live {
            guard latestTried, case .live = source else { return }
        }
        let skip: Int = order == .editors ? Reader.topStories : 0
        let pool: [Story] = feed.morning + feed.moreOfToday + latestForSample
        sample = OnboardingSample.pick(from: pool, variant: o.variant, skip: skip)
            .map { SampleCard(story: $0.story, slot: $0.slot) }
        let photos: [Photo] = sample.compactMap { $0.story.imgs.first }
        Task { @MainActor in
            PhotoLab.shared.want(photos)
        }
    }

    /// The reader's answer to "How interesting is this?": on onboarding's cards (`source` "onboarding", with
    /// the card's `slot` and `position`) or at the end of a story ("story_end").
    func rate(_ story: Story, _ rating: Rating, source: String, slot: OnboardingSample.Slot? = nil,
              position: Int? = nil) {
        guard var o = onboarding else { return }
        o.interests.rate(story, rating, source: source)
        onboarding = o
        saveOnboarding()
        let t = StoryTraits(story)
        var d: [String: EventValue] = [
            "rating": .text(rating.rawValue), "source": .text(source), "topic": .text(t.topic.rawValue),
            "place": .text(t.place.rawValue), "wire": .flag(t.wire), "onboarding": .text(o.label),
        ]
        if let slot { d["slot"] = .text(slot.rawValue) }
        if let position { d["position"] = .number(Double(position)) }
        record("story_rated", story: story.id, d)
    }

    func rating(_ story: Story) -> Rating? { onboarding?.interests.rating(for: story.id) }

    /// Whether the story ends with "How interesting is this?" (`Onboarding.asksAtEnd`).
    func asksAtEnd(_ story: Story) -> Bool { onboarding?.asksAtEnd(of: story) ?? false }

    /// The reader has rated the stories and chosen their editions: their edition, made again from their answers.
    func finishOnboarding() {
        guard var o = onboarding, onboardingOpen else { return }
        o.finishedAt = Date()
        onboarding = o
        saveOnboarding()
        let rated: Int = sample.filter { o.interests.rating(for: $0.story.id) != nil }.count
        record("onboarding_finished", ["onboarding": .text(o.label), "rated": .number(Double(rated)),
                                       "shown": .number(Double(sample.count))])
        EventRecorder.shared.setOnboarding(o.label)
        Task { await EventRecorder.shared.send() }
        // Its last step was the reader's editions and reminders: no need to introduce them again.
        defaults.set(true, forKey: Self.introKey)
        onboardingOpen = false
        sample = []
        sampleShown = nil
        let due: EditionSchedule.Slot = schedule.slot(at: Date())
        startEdition(due, replacing: main?.slot == due)
    }

    /// No connection, so no stories to rate: the reader goes on to the edition the phone has, and onboarding
    /// comes again next time the app starts.
    func postponeOnboarding() {
        guard onboardingOpen else { return }
        record("onboarding_postponed")
        onboardingOpen = false
        let due: EditionSchedule.Slot = schedule.slot(at: Date())
        startEdition(due, replacing: main?.slot == due)
    }

    private func saveOnboarding() {
        guard let o = onboarding, let data = try? JSONEncoder().encode(o) else { return }
        defaults.set(data, forKey: Self.onboardingKey)
    }

    /// The page on screen: a swipe on the edition, or reading on to the next story. Recorded when it changes:
    /// a card seen and not opened is a story swiped past (for the top-three repeat rule).
    func turn(to i: Int) {
        let changed: Bool = i != page
        page = i
        guard changed else { return }
        started = true
        if stories.indices.contains(i) {
            record("card_shown", story: stories[i].id, ["position": .number(Double(i))])
            if let lead = stories[i].imgs.first { photoShown(lead, story: stories[i].id, place: "edition") }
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
            started = true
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
        // Been to its end: not put in an edition again, read or not (feedback #74).
        if readings[id]?.finished == true, reader.markFinished(id) { persist() }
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
        let next = reader.nextEdition(all: library, fresh: fresh, top: top, interests: onboarding?.interests)
        reader.begin(saved: next.saved, fresh: next.fresh)
        present(kind, next.list, why: next.why)
        persist()
    }

    /// `resuming`: the reader's edition, back on screen (recorded once, when it was made).
    private func present(_ next: EditionKind, _ list: [Story], why reasons: [Why], resuming id: UUID? = nil) {
        kind = next
        stories = list
        page = 0
        edition += 1
        started = false
        why = [:]
        for (s, w) in zip(list, reasons) where why[s.id] == nil { why[s.id] = w }
        if onboardingOpen {
            // Made under onboarding, and made again from the reader's answers: not one they saw.
            editionID = id ?? UUID()
        } else if let id {
            editionID = id
            record("edition_resumed", ["kind": .text(next.record), "size": .number(Double(list.count))])
        } else {
            // Recorded with why each story is there ("Why this story"), and its first card shown.
            editionID = UUID()
            EventRecorder.shared.edition(EditionRecord(id: editionID, kind: next.record, stories: list.map(\.id),
                                                       why: reasons))
            record("edition_started", ["kind": .text(next.record), "size": .number(Double(list.count))])
        }
        if let first = list.first, !onboardingOpen {
            record("card_shown", story: first.id, ["position": .number(0)])
            if let lead = first.imgs.first { photoShown(lead, story: first.id, place: "edition") }
        }
        // The photos, analyzed in the order they'll be seen: each story's first photo, then the rest.
        let leads: [Photo] = list.compactMap { $0.imgs.first }
        let others: [Photo] = list.flatMap { $0.imgs.dropFirst() }
        Task { @MainActor in
            PhotoLab.shared.want(leads + others)
        }
    }

    /// A photo on screen behind the edition's card or a story's (`place`), recorded once each time the app
    /// starts: with the reframings in feedback notes (`photo_reframed`), how often the automatic framing needed
    /// fixing, build by build (the owner, Dec. 10, 2026; the `framing_trend` view). `framing` says whose framing
    /// was shown: "auto", "hand" (set in a note, or from the art bank) or "plain" (not analyzed yet).
    func photoShown(_ photo: Photo, story: String, place: String) {
        guard live, photo.src.hasPrefix("http") else { return }
        let key: String = place + " " + photo.src
        guard !photosShown.contains(key) else { return }
        photosShown.insert(key)
        let lab: PhotoLab = PhotoLab.shared
        let shown: Photo = lab.photo(photo)
        let framing: String = shown.hand != nil ? "hand" : (lab.analyzed[photo.src] != nil ? "auto" : "plain")
        record("photo_shown", story: story, ["photo": .text(photo.src), "place": .text(place),
                                            "kind": .text(shown.kind.rawValue), "framing": .text(framing)])
    }

    private func record(_ kind: String, story: String? = nil, _ data: [String: EventValue] = [:]) {
        EventRecorder.shared.record(kind, story: story, edition: editionID, data)
    }

    private func saveEdition() {
        guard let m = main, let data = try? JSONEncoder().encode(m) else { return }
        defaults.set(data, forKey: Self.editionKey)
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
            keepOffline()
        }
    }

    /// Saved and clipped stories read offline (the owner, Dec. 8, 2026): their text is kept with them, and their
    /// photos and writers' headshots are kept on the phone where iOS doesn't clear them. Called as they change
    /// and each time the app comes back, to fetch what couldn't be fetched without a connection.
    func keepOffline() {
        guard live else { return }
        let stories: [Story] = kept
        Task { @MainActor in
            var urls: [URL] = []
            for s in stories {
                let srcs: [String] = s.imgs.map(\.src) + (Authors.shared.card(for: s)?.people.map(\.img) ?? [])
                urls += srcs.filter { $0.hasPrefix("http") }.compactMap { URL(string: $0) }
            }
            await ImageLoader.shared.keep(urls)
        }
    }
}
