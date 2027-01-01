import EditionsCore
import Foundation
import Observation
import UIKit

/// Which edition is on screen.
enum EditionKind: Equatable {
    /// The reader's Early, Late or Daily Edition.
    case main(EditionSchedule.Edition)
    case moreOfToday, saved, clippings
    /// Testers' look at the newest stories with posts from X or Instagram (`showPosts`).
    case posts

    var title: String {
        switch self {
        case .main(let e): return e.title
        case .moreOfToday: return "More of Today"
        case .saved: return "Saved Edition"
        case .clippings: return "Clippings Edition"
        case .posts: return "Stories with Posts"
        }
    }

    /// Its name in our CDP's records.
    var record: String {
        switch self {
        case .main(let e): return e.rawValue
        case .moreOfToday: return "more_of_today"
        case .saved: return "saved"
        case .clippings: return "clippings"
        case .posts: return "posts"
        }
    }

    var isMain: Bool {
        if case .main = self { return true }
        return false
    }
}

/// The reader's Early, Late or Daily Edition, kept on the phone until the next one's time: between editions, the
/// app shows the last edition's unread stories (edition-engine.md).
struct MainEdition: Codable, Equatable {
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
    /// Made while the app was in the background (or as it started), and not on screen yet: nothing in it counts as
    /// shown, and it's made again if it waits too long (`EditionSchedule.needsNewStories`). This device's alone.
    var unopened: Bool?
    /// When it was made ready in the background, its first photos framed (`prepareEdition`). This device's alone.
    var readied: Date?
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
    /// When the homepage feed was last built, if it has stopped (`ADNFeed.stopped`): the editions follow adn.com's
    /// latest stories instead, Anchorage first, until it's built again.
    private(set) var homepageStopped: Date?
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
    /// The app is on screen. iOS also wakes it in the background to make the next edition ready (`prepareEdition`),
    /// and starts it there if it isn't running: until it's on screen, nothing counts as shown to the reader.
    @ObservationIgnored private var inFront = false
    /// Counts the times it came on screen.
    private(set) var fronts = 0
    /// iOS has woken the app, and the edition is being made ready.
    @ObservationIgnored var preparing = false
    /// What goes on record once the app is on screen: the edition put on it, a story to pick up in, and the rest.
    @ObservationIgnored private var unshown: (() -> Void)?
    @ObservationIgnored private var resumeNext: ResumeRequest?
    @ObservationIgnored private var unsaid: [() -> Void] = []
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
    /// Onboarding's rating cards are on screen (not its waiting screen or its last step, the reader's editions).
    var ratingCardsShown = false
    /// The first-run tutorial (EditionsCore's `Tour`): the tour's step, and the tips already shown.
    private(set) var tour: Tour = .off
    /// The tip on screen (`TourOverlay`), if any.
    private(set) var tipShowing: Tour.Tip?
    /// adn.com's latest stories, fetched for the sample (more kinds of story than the homepage's), and whether
    /// that's been tried.
    @ObservationIgnored private var latestForSample: [Story] = []
    @ObservationIgnored private var latestTried = false
    /// The section feeds' stories for the sample's kinds of story (`ADNFeed.sampleSections`), newest first.
    @ObservationIgnored private var sectionsForSample: [Story] = []
    /// Each story's Rabbit Hole as the feed last made it, with the section feeds' stories once they've come
    /// (`loadSections`): a story in the reader's edition was put there before they came.
    private var latestRelated: [String: Related] = [:]
    @ObservationIgnored private var sectionsLoading = false
    /// The section feeds' stories that aren't on the homepage, for The Rabbit Hole to open (`loadSections`); they
    /// stay with a new homepage feed until its own come.
    @ObservationIgnored private var extras: [Story] = []
    /// adn.com's latest stories fetched with the homepage's, which follow them in More of Today (`loadLive`).
    @ObservationIgnored private var latestStories: [Story] = []
    /// The videos in the stories, by story ID, from the story service (`fetchVideos`), and the addresses asked.
    private(set) var videos: [String: [Video]] = [:]
    @ObservationIgnored private var videosAsked: Set<String> = []
    /// Each story's sections and tags, by address (`Video.address`), from the story service with its videos
    /// (`fetchVideos`), kept between launches so an edition made later knows its stories' (`withTopics`).
    @ObservationIgnored private var topics: [String: StoryTopics] = [:]
    /// The stories The Rabbit Hole looks through (the homepage's and the section feeds'), read once
    /// (`loadSections`), for the Rabbit Hole of the stories the story service brings.
    @ObservationIgnored private var shelf: ADNFeed.Shelf = .empty
    /// Stories a story links to that the feeds don't have, from the story service while the reader is in the
    /// story (`fetchLinks`), and the addresses asked for since the app started.
    @ObservationIgnored private var linked: [Story] = []
    @ObservationIgnored private var linksAsked: Set<String> = []
    /// The stories the open stories link to, by address without the last slash, for The Rabbit Hole's headlines
    /// (`related`): until one has come, its title there is made from its address.
    private var linkedAt: [String: Story] = [:]
    /// The scenery behind the end of an edition (EditionsCore's `Scenery`): the list our CDP's art bank last gave,
    /// kept on the phone, and when it was fetched.
    private(set) var scenery: [Scenery] = []
    @ObservationIgnored private var sceneryFetched: Date?
    /// The end card's surprise (docs/adn-app/end-card.md): the reader's reading day by day on this phone, the
    /// surprise picked for each edition's end (once, the first time it's drawn), the last one shown, the
    /// postcards collected, the editions rated, and the weather.
    @ObservationIgnored private var days = ReadingDays()
    @ObservationIgnored private var endPlans: [UUID: EndPlan] = [:]
    @ObservationIgnored private var lastSurprise: EndSurprise?
    @ObservationIgnored private(set) var postcards: [String] = []
    private(set) var editionRatings: [String: Rating] = [:]
    private(set) var weather: [Weather.Period] = []
    @ObservationIgnored private var weatherFetched: Date?
    @ObservationIgnored private var forecastURL: URL?
    /// The end card on screen since; editions read to their end today.
    @ObservationIgnored private var endShownAt: Date?
    @ObservationIgnored private var finishedEditions: Set<UUID> = []
    /// Where the reader is in their edition, kept on the device and shared with their other devices
    /// (`DeviceSync`, docs/device-sync.md), with when they last set their editions and on which device.
    @ObservationIgnored private var place: ReadingPlace?
    @ObservationIgnored private var scheduleSet = (at: 0.0, device: "")
    /// When the app last picked up a place (another device's, or its own at launch): for a moment after, the
    /// edition and story opening there aren't the reader's moves (`moved`).
    @ObservationIgnored private var followedAt: Date?
    @ObservationIgnored private var shareTask: Task<Void, Never>?
    /// A story to pick up in, where the reader was: the edition's views open it (`resumed`).
    private(set) var resume: ResumeRequest?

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
    private static let tourKey = "tour.v1"
    private static let sceneryKey = "scenery.v1"
    private static let daysKey = "readingDays.v1"
    private static let lastSurpriseKey = "endSurprise.last"
    private static let postcardsKey = "postcards.v1"
    private static let editionRatingsKey = "editionRatings.v1"
    private static let topicsKey = "storyTopics.v1"
    /// The last forecast, for the iPad's weather card at launch and offline (a period that has gone by isn't
    /// shown: `Weather.today`).
    private static let weatherKey = "weather.v1"
    private static let placeKey = "place.v1"
    private static let scheduleSetKey = "schedule.set.v1"
    /// How long after picking up a place the app's own moves don't count (`followedAt`).
    private static let followSeconds: TimeInterval = 4
    /// The share of end cards shown plain, to measure the surprises against: none while testing, a tenth once
    /// the app is public (docs/adn-app/end-card.md).
    static let endHoldOut: Double = 0
    /// The town for the weather and the daylight: Anchorage, until readers can choose theirs.
    static let town = Town.anchorage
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
        days = defaults.data(forKey: Self.daysKey).flatMap { try? JSONDecoder().decode(ReadingDays.self, from: $0) }
            ?? ReadingDays()
        lastSurprise = defaults.string(forKey: Self.lastSurpriseKey).flatMap { EndSurprise(rawValue: $0) }
        postcards = defaults.stringArray(forKey: Self.postcardsKey) ?? []
        editionRatings = defaults.data(forKey: Self.editionRatingsKey)
            .flatMap { try? JSONDecoder().decode([String: Rating].self, from: $0) } ?? [:]
        if live {
            scenery = defaults.data(forKey: Self.sceneryKey)
                .flatMap { try? JSONDecoder().decode([Scenery].self, from: $0) } ?? []
            topics = defaults.data(forKey: Self.topicsKey)
                .flatMap { try? JSONDecoder().decode([String: StoryTopics].self, from: $0) } ?? [:]
            weather = defaults.data(forKey: Self.weatherKey)
                .flatMap { try? JSONDecoder().decode([Weather.Period].self, from: $0) } ?? []
        } else {
            // The UI test's demo stories: a made-up forecast, for the iPad's weather card.
            weather = Weather.demo(now: Date())
        }
        // Stories already been to the end of, from before that was kept (feedback #74), and stories opened, from
        // before that was kept (each has its reading).
        for (id, r) in readings where r.finished { reader.markFinished(id) }
        for id in readings.keys { reader.markOpened(id) }
        // A reader who hasn't been through onboarding (a new one, or a tester's phone from before it) starts
        // with it; the edition is made under it, and again from their answers.
        if live && !(onboarding?.isFinished ?? false) { onboardingOpen = true }
        // The tutorial: a new reader's from the welcome on onboarding's first card; a reader from before it, from
        // the welcome on their edition, without the rating step. Not in the UI tests (`useTour`).
        tour = defaults.data(forKey: Self.tourKey).flatMap { try? JSONDecoder().decode(Tour.self, from: $0) }
            ?? (live ? Tour(newReader: onboardingOpen) : .off)
        if live, let saved = Self.savedFeed(defaults) {
            self.feed = saved.feed
            order = saved.order
            source = .saved(saved.date)
        }
        place = defaults.data(forKey: Self.placeKey).flatMap { try? JSONDecoder().decode(ReadingPlace.self, from: $0) }
        if let set = defaults.dictionary(forKey: Self.scheduleSetKey),
           let at = set["at"] as? Double, let device = set["device"] as? String {
            scheduleSet = (at, device)
        }
        // The reader's other devices: what they shared since, before the edition shows, so it can show theirs.
        if live {
            DeviceSync.shared.start()
            takeShared(showing: false)
        }
        showEdition()
        if live {
            DeviceSync.shared.changed = { [weak self] in self?.takeShared(showing: true) }
        }
        keepOffline()
        if onboardingOpen {
            beginOnboarding(again: false)
        } else if let o = onboarding {
            EventRecorder.shared.setOnboarding(o.label)
        }
    }

    var title: String { kind.title }

    /// Every story the app has: today's, the reader's saved and clipped ones, their edition's, and the stories
    /// their stories link to (from the story service).
    var library: [Story] {
        var seen = Set<String>()
        return (feed.all + kept + (main?.stories ?? []) + linked).filter { seen.insert($0.id).inserted }
    }

    func story(_ id: String) -> Story? { library.first { $0.id == id } }

    /// The reader took the way back from a story down The Rabbit Hole (`place`: the card above the story, or the
    /// one under the author's card).
    func leftRabbitHole(_ story: Story, place: String) {
        record("rabbit_hole_back", story: story.id, ["place": .text(place)])
    }

    /// The story at this address, if the phone has it (a query, a fragment and the last slash aside).
    func story(at url: URL) -> Story? {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        parts.query = nil
        parts.fragment = nil
        guard let address = parts.string else { return nil }
        func trimmed(_ link: String) -> String {
            var l = link
            while l.hasSuffix("/") { l.removeLast() }
            return l
        }
        let key: String = trimmed(address)
        return library.first { trimmed($0.link) == key }
    }

    func isSaved(_ story: Story) -> Bool { reader.isSaved(story.id) }
    func isClipped(_ story: Story) -> Bool { reader.isClipped(story.id) }
    var savedCount: Int { reader.savedEdition(from: library).count }
    var clippingsCount: Int { reader.clippingsEdition(from: library).count }

    // MARK: - adn.com

    /// Fetches adn.com's homepage feed, in the editors' order (when it doesn't answer, adn.com's latest stories,
    /// Anchorage first), for the reader's edition and More of Today; and adn.com's latest stories at the same
    /// time, to follow the homepage's (`Feed.adding`): a reader who has read most of the homepage's still gets
    /// an edition of new stories (Dec. 11, 2026). Without a connection, the stories already on screen stay (the
    /// last feed fetched, or the demo stories).
    @MainActor
    func loadLive() async {
        guard live, !loading else { return }
        loading = true
        defer {
            loading = false
            // One that waited for these stories, and stayed, is what the reader has.
            if !editionDue { openEdition() }
        }
        let began = Date()
        // For the sizes of its stories' photos.
        PhotoAddresses.shared.readHome()
        let latest = Task { @MainActor in await self.fetchLatest() }
        for (url, order) in [(ADNFeed.homepage, ADNFeed.Order.editors), (ADNFeed.latest, ADNFeed.Order.anchorageFirst)] {
            guard let got = await fetch(url, order: order) else { continue }
            var fresh = got.feed
            if order == .editors {
                latestStories = await latest.value
                // A homepage feed that has stopped while adn.com goes on publishing: its "top stories" are days
                // old (feedback #144–#146), so the latest stories make the editions instead.
                if ADNFeed.stopped(built: got.built, homepage: fresh.all, latest: latestStories) {
                    let built: Date = got.built ?? fresh.all.compactMap(\.published).max() ?? Date()
                    if homepageStopped == nil {
                        record("feed_stopped", ["feed": .text("homepage"),
                                                "hours": .number((Date().timeIntervalSince(built) / 3600).rounded())])
                    }
                    homepageStopped = built
                    continue
                }
                homepageStopped = nil
                fresh = fresh.adding(latestStories)
            } else {
                latest.cancel()
                latestStories = []
            }
            keep(got.data, order: order)
            offline = false
            // The photo the edition opens with is analyzed before it shows, so it appears framed (PhotoLab), and
            // the next two are on their way; a slow connection doesn't hold it up for more than a couple of
            // seconds. Nothing is waited for when the reader's edition stays, or in the background, where nobody is
            // waiting (`prepareEdition`).
            let fetched = Date()
            PhotoAddresses.shared.note(fresh.all)
            let leads: [Photo] = opening(fresh).prefix(3).compactMap { $0.imgs.first }
            let watched: Bool = UIApplication.shared.applicationState != .background
            let photo: PhotoLab.Readied = watched ? await PhotoLab.shared.prepare(leads, within: 2.5) : PhotoLab.Readied()
            let before: UUID = editionID
            self.order = order
            use(fresh, from: .live(Date()))
            if watched, editionID != before, !onboardingOpen {
                // How long the reader waited for it, and for what (the owner, Dec. 29, 2026: the first story is slow).
                var data: [String: EventValue] = [
                    "stories": .number(Self.hundredths(fetched.timeIntervalSince(began))),
                    "homepage": .number(Self.hundredths(got.seconds.feed)), "art": .number(Self.hundredths(got.seconds.art)),
                    "photo": .number(Self.hundredths(photo.waited)), "ready": .flag(photo.ready),
                ]
                if let s = photo.download { data["download"] = .number(Self.hundredths(s)) }
                if let s = photo.look { data["look"] = .number(Self.hundredths(s)) }
                record("edition_loaded", data)
            }
            // The section feeds for The Rabbit Hole come after: the edition doesn't wait for them.
            Task { @MainActor in await self.loadSections() }
            return
        }
        // Keep what's on screen.
        offline = true
        Task { @MainActor in await self.loadSections(cachedOnly: true) }
    }

    /// The Rabbit Hole for a story: as the feed last made it (with the section feeds' stories), or as the story
    /// came, with the headlines of the linked stories that have come since.
    func related(_ story: Story) -> Related { (latestRelated[story.id] ?? story.related).with { linkedAt[$0] } }

    /// The section feeds of the homepage's stories (`ADNFeed.sectionPaths`, ADN's section feeds, Dec. 10, 2026)
    /// for The Rabbit Hole: stories on the same subject from the last few weeks come up, and the stories the
    /// reporter linked open in the app when a section feed has them. The editions stay as they are.
    /// `cachedOnly`: the copies on the phone, without a connection.
    @MainActor
    func loadSections(cachedOnly: Bool = false) async {
        guard live, !sectionsLoading, let home = try? Data(contentsOf: Self.feedFile) else { return }
        sectionsLoading = true
        defer { sectionsLoading = false }
        guard let items = try? await Task.detached(priority: .utility, operation: { try ADNFeed.items(home) }).value
        else { return }
        let paths: [String] = ADNFeed.sectionPaths(items.map(\.link))
        let datas: [Data] = await SectionFeeds.shared.data(paths, cachedOnly: cachedOnly)
        guard !datas.isEmpty else { return }
        let year: Int = ADNFeed.currentYear()
        let built: (stories: [Story], extra: [Story], shelf: ADNFeed.Shelf) = await Task.detached(priority: .utility) {
            let more: [ADNFeed.Item] = datas.flatMap { (try? ADNFeed.items($0)) ?? [] }
            let shelf: ADNFeed.Shelf = ADNFeed.shelf(items: items, more: more)
            let made: (stories: [Story], extra: [Story]) = ADNFeed.stories(on: shelf, year: year)
            return (made.stories, made.extra, shelf)
        }.value
        shelf = built.shelf
        var fresh: Feed = ADNFeed.feed(from: LeadArts.shared.kept(built.stories), order: order).adding(latestStories)
        // Only for the feed on screen: one fetched meanwhile has its own sections to come.
        guard fresh.morning.map(\.id) == feed.morning.map(\.id),
              fresh.moreOfToday.map(\.id) == feed.moreOfToday.map(\.id) else { return }
        extras = built.extra.filter { !($0.paras.isEmpty && $0.imgs.isEmpty) }
        fresh.rabbitHole += extras
        feed = fresh
        PhotoAddresses.shared.note(fresh.all)
        takePosts(from: fresh.all)
        var related: [String: Related] = [:]
        for story in fresh.all where related[story.id] == nil { related[story.id] = story.related }
        latestRelated = related
    }

    /// The stories this story links to that the phone doesn't have (older than the section feeds' four weeks,
    /// or in a section it didn't fetch), from the story service while the reader is in it, with their photos
    /// framed ahead: a tap on the link opens the story in the app, in the app's own format, rather than in the
    /// browser (the owner, Dec. 10, 2026: "I like on the fly … Especially if we load the stories while the user
    /// is reading, that will cover the processing time"). Each address is asked for once while the app runs;
    /// one the service couldn't answer, again the next time.
    @MainActor
    func fetchLinks(of story: Story) async {
        guard live else { return }
        var wanted: [String] = []
        for address in ADNFeed.storyLinks(story) {
            if let have = URL(string: address).flatMap({ self.story(at: $0) }) {
                linkedAt[ADNFeed.trimmedLink(address)] = have
            } else if !linksAsked.contains(address) {
                wanted.append(address)
            }
        }
        guard !wanted.isEmpty else { return }
        // Those in its Rabbit Hole first.
        let shown: Set<String> = Set(related(story).items.map { ADNFeed.trimmedLink($0.href) })
        let first: [String] = wanted.filter { shown.contains(ADNFeed.trimmedLink($0)) }
        let ask: [String] = Array((first + wanted.filter { !shown.contains(ADNFeed.trimmedLink($0)) }).prefix(12))
        linksAsked.formUnion(ask)
        guard let data = await EventRecorder.shared.linkedStories(ask) else {
            linksAsked.subtract(ask)
            return
        }
        let shelf: ADNFeed.Shelf = self.shelf
        let year: Int = ADNFeed.currentYear()
        let found: [Story] = await Task.detached(priority: .utility) { () -> [Story] in
            guard let items = try? ADNFeed.items(data) else { return [] }
            return ADNFeed.stories(from: items, shelf: shelf, year: year)
        }.value
        let have = Set(library.map(\.id))
        let new: [Story] = found.filter { !have.contains($0.id) && !($0.paras.isEmpty && $0.imgs.isEmpty) }
        linked += new
        for s in new { linkedAt[ADNFeed.trimmedLink(s.link)] = s }
        PhotoLab.shared.want(new.compactMap { $0.imgs.first })
        record("linked_stories", story: story.id, ["asked": .number(Double(ask.count)), "found": .number(Double(new.count))])
    }

    /// The posts from X and Instagram that a section feed has in a story on screen, which came from the homepage's feed:
    /// it leaves them out (`Story.taking(postsOf:)`). Not in the story the reader is in.
    private func takePosts(from pool: [Story]) {
        let by: [String: Story] = Dictionary(pool.filter(\.hasPosts).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        guard !by.isEmpty else { return }
        func with(_ s: Story) -> Story { s.id == readingNow ? s : by[s.id].map { s.taking(postsOf: $0) } ?? s }
        let shown: [Story] = stories.map(with)
        if shown != stories { stories = shown }
        if let m = main {
            let kept: [Story] = m.stories.map(with)
            if kept != m.stories {
                main?.stories = kept
                saveEdition()
            }
        }
    }

    /// A post from X or Instagram the reader came near in a story: whether the live one came, and how long it took.
    func postLoaded(_ post: SocialPost, came: Bool, stage: String, seconds: Double) {
        guard live else { return }
        record("post_loaded", story: readingNow, ["site": .text(post.site.rawValue), "came": .flag(came), "stage": .text(stage),
                                                  "seconds": .number(Self.hundredths(seconds))])
    }

    /// A video in a post that was asked to play: "playing", and how long it took to start; "waiting" after 10 seconds; or
    /// "refused" (by iOS), "error" or "left". `side`: the short side of the version X or Instagram played, in pixels.
    func postVideo(_ post: SocialPost, outcome: String, side: Int, seconds: Double) {
        guard live else { return }
        record("post_video", story: readingNow, ["site": .text(post.site.rawValue), "outcome": .text(outcome),
                                                 "side": .number(Double(side)), "seconds": .number(Self.hundredths(seconds))])
    }

    /// A link tapped in the app (`Links`), and whether its story opened in the app or the page in the browser.
    func linkOpened(_ url: URL, inApp: Bool) {
        record("link_opened", story: readingNow, ["address": .text(url.absoluteString), "in_app": .flag(inApp)])
    }

    /// adn.com's latest stories, with lead art for those the feed gives no photo (as the homepage's); none if
    /// they don't come within a few seconds.
    @MainActor
    private func fetchLatest() async -> [Story] {
        guard let data = await Self.download(ADNFeed.latest, timeout: 8) else { return [] }
        let year: Int = ADNFeed.currentYear()
        guard let parsed = try? await Task.detached(priority: .userInitiated, operation: {
            try ADNFeed.stories(data, year: year)
        }).value else { return [] }
        return await LeadArts.shared.filled(parsed)
    }

    /// One feed's editions, with the feed as it came and when it was last built; nil if it can't be fetched or
    /// read. `keep` saves it on the phone for the next launch.
    @MainActor
    private func fetch(_ url: URL, order: ADNFeed.Order) async
        -> (feed: Feed, data: Data, built: Date?, seconds: (feed: Double, art: Double))? {
        let began = Date()
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode ?? 200 == 200,
              let parsed = try? await Task.detached(priority: .userInitiated, operation: {
                  try ADNFeed.stories(data)
              }).value else { return nil }
        let came = Date()
        // Stories the feed gives no photo: their lead art from adn.com (feedback #41).
        let stories: [Story] = await LeadArts.shared.filled(parsed)
        let seconds: (feed: Double, art: Double) = (came.timeIntervalSince(began), Date().timeIntervalSince(came))
        let fresh = ADNFeed.feed(from: stories, order: order)
        guard !fresh.morning.isEmpty else { return nil }
        return (fresh, data, ADNFeed.builtAt(data), seconds)
    }

    /// Seconds, to a hundredth.
    private static func hundredths(_ s: Double) -> Double { (s * 100).rounded() / 100 }

    private func keep(_ data: Data, order: ADNFeed.Order) {
        try? data.write(to: Self.feedFile, options: .atomic)
        defaults.set(order.rawValue, forKey: Self.orderKey)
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
        var fresh = fresh
        let have = Set(fresh.all.map(\.id))
        fresh.rabbitHole += extras.filter { !have.contains($0.id) }
        feed = fresh
        source = from
        // Their sections and tags (and videos), before an edition is made from them.
        let pool: [Story] = fresh.morning + fresh.moreOfToday
        Task { @MainActor in await self.fetchVideos(pool) }
        // Readings of stories the app no longer has go (until there's a log of them to keep: edition-engine.md),
        // except those from the last five weeks, which a section feed can bring back to The Rabbit Hole.
        let recent = Date().addingTimeInterval(-35 * 86400)
        let ids = Set(library.map(\.id)).union(readings.keys.filter { id in
            ADNFeed.addressDay(id).map { $0 > recent } ?? false
        })
        readings = readings.filter { ids.contains($0.key) }
        days.keep(stories: ids)
        makeSample()
        let due: EditionSchedule.Slot = schedule.slot(at: Date())
        if stays(due) {
            takePosts(from: pool)
            return
        }
        startEdition(due, replacing: main?.slot == due)
    }

    /// Whether new stories leave the reader's edition as it is: it was made from stories fetched in its own time, or
    /// the reader has started on it, so a story they were about to read isn't swapped for another (feedback #77). The
    /// new stories go to More of Today. One made ready in the background and not opened for two hours doesn't stay.
    private func stays(_ due: EditionSchedule.Slot) -> Bool {
        guard let m = main, m.slot == due else { return false }
        return !needsNewStories(m) || (started && kind.isMain)
    }

    private func needsNewStories(_ m: MainEdition) -> Bool {
        EditionSchedule.needsNewStories(m.slot, fetched: m.fetched, unopened: m.unopened == true, now: Date())
    }

    /// The stories of the edition that `use` would make from `fresh`, in order, without making it (`startEdition`): its
    /// first photo is made ready before it shows. None if the reader's edition stays.
    private func opening(_ fresh: Feed) -> [Story] {
        let due: EditionSchedule.Slot = schedule.slot(at: Date())
        if stays(due) { return [] }
        var r: Reader = reader
        let replacing: Bool = main?.slot == due
        if let m = main, replacing || m.unopened == true { r.undo(led: m.led) }
        r.resetShown(passing: !replacing)
        var seen = Set<String>()
        let all: [Story] = (fresh.all + library).filter { seen.insert($0.id).inserted }
        return r.nextEdition(all: all, fresh: (fresh.morning + fresh.moreOfToday).map(withTopics), top: Reader.topStories,
                             size: due.edition.size, interests: onboarding?.interests).list
    }

    /// The reader's edition was made from stories fetched before its time, and adn.com's new ones are on their
    /// way: it will be made again from them, so the screen says it's getting today's stories rather than show
    /// stories about to change (feedback #77). So too with one made ready in the background that has waited too long,
    /// or whose time has gone by, before the reader opened it.
    var editionWaiting: Bool {
        guard live, loading, kind.isMain, let m = main else { return false }
        guard m.slot == schedule.slot(at: Date()) else { return m.unopened == true }
        return needsNewStories(m)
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
            if live, let p = place, p.edition == m.id {
                resumeEdition(m, at: p)
            } else {
                let unread: [(Story, Why)] = zip(m.stories, m.why).filter { !reader.isRead($0.0.id) }
                present(.main(m.edition), unread.map { $0.0 }, why: unread.map { $0.1 }, resuming: m.id)
            }
        } else {
            startEdition(due, replacing: false)
        }
    }

    /// The reader's edition back on screen at their place (`ReadingPlace.resume`): its unread stories and the one
    /// they're in, at the story they were on, and in that story where they were (`resume`).
    private func resumeEdition(_ m: MainEdition, at p: ReadingPlace) {
        let r = p.resume(m.stories.map(\.id), isRead: { self.reader.isRead($0) })
        let why: [Why] = r.shown.map { m.why.indices.contains($0) ? m.why[$0] : Why(.feed) }
        followedAt = Date()
        present(.main(m.edition), r.shown.map { m.stories[$0] }, why: why, resuming: m.id)
        page = r.page
        if live, stories.indices.contains(page), let lead = stories[page].imgs.first { PhotoLab.shared.recall(lead) }
        if p.open, let id = p.story, stories.indices.contains(page), stories[page].id == id {
            let request = ResumeRequest(story: id, top: p.top)
            if inFront { resume = request } else { resumeNext = request }
        }
    }

    /// The views have opened the story to pick up in (or couldn't).
    func resumed() { resume = nil }

    /// A new edition for `slot`: the homepage's top three stories the reader hasn't read, then saved stories
    /// that haven't had their turn, then the homepage's other stories, leaving out any read, opened or swiped
    /// past (`Reader`); 8 stories, or 16 in a Daily Edition. `replacing`: it takes the place of the reader's
    /// edition before that one's time is up (made from stories fetched before its time, or a new plan), so that
    /// one's saved stories get their turn back.
    private func startEdition(_ slot: EditionSchedule.Slot, replacing: Bool) {
        // Nor did an edition made in the background that the reader never opened give them their turn.
        if let m = main, replacing || m.unopened == true { reader.undo(led: m.led) }
        // In its own edition's place, the cards seen haven't been swiped past yet.
        reader.resetShown(passing: !replacing)
        let fresh: [Story] = (feed.morning + feed.moreOfToday).map(withTopics)
        let next = reader.nextEdition(all: library, fresh: fresh, top: Reader.topStories,
                                      size: slot.edition.size, interests: onboarding?.interests)
        reader.begin(saved: next.saved, fresh: next.fresh)
        present(.main(slot.edition), next.list, why: next.why)
        main = MainEdition(id: editionID, edition: slot.edition, slot: slot, stories: next.list, why: next.why,
                           led: next.saved.map(\.id), fetched: fetchedAt, unopened: live && !inFront ? true : nil)
        saveEdition()
        // Not a move of the reader's yet (time 0): a place the reader has moved to on another device in this
        // edition's time takes over, and its edition with it.
        if live {
            place = ReadingPlace(at: 0, device: DeviceSync.shared.device, edition: editionID,
                                 story: next.list.first?.id)
            savePlace()
        }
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
        // "4:00 p.m." ends the sentence: no second period (feedback #99).
        return "Your \(next.edition.title) comes\(day) at \(time)" + (time.hasSuffix(".") ? "" : ".")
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
        // Back on the end card: its time on screen starts again.
        if page == stories.count && endShownAt == nil && !stories.isEmpty { endShownAt = Date() }
        keepOffline()
        // Picked up after the reader moved on another device: there, in its edition (which may be the new one).
        if live {
            DeviceSync.shared.refresh()
            takeShared(showing: true)
        }
        if editionDue {
            await openNewEdition()
        } else {
            await refresh(olderThan: 3600)
        }
        if !loading { openEdition() }
        await loadScenery()
        await loadWeather()
    }

    // MARK: - Ready before the reader opens it

    /// The app is on screen: what was put on it in the background, or as the app started, is what the reader sees, from
    /// now. An edition about to be made again from new stories isn't, until they've come (`loadLive`).
    func cameToFront() {
        guard !inFront else { return }
        inFront = true
        fronts += 1
        let waiting: [() -> Void] = unsaid
        unsaid = []
        for say in waiting { say() }
        if let m = main, m.slot == schedule.slot(at: Date()), !needsNewStories(m) { openEdition() }
        guard live else { return }
        let photos: [Photo] = stories.compactMap { $0.imgs.first } + stories.flatMap { $0.imgs.dropFirst() }
        Task { @MainActor in PhotoLab.shared.want(photos) }
    }

    func leftFront() { inFront = false }

    /// The edition on screen is in front of the reader: on record as shown (`present`), and, if they were in a story,
    /// back to it.
    private func openEdition() {
        guard inFront else { return }
        if let show = unshown {
            unshown = nil
            show()
            persist()
        }
        if main?.unopened == true, main?.id == editionID {
            main?.unopened = nil
            saveEdition()
        }
        if let r = resumeNext {
            resumeNext = nil
            followedAt = Date()
            resume = r
        }
    }

    /// Now if the app is on screen, or once it is: what the reader's other devices told this one while it was in the
    /// background isn't reading on this one.
    private func recordInFront(_ kind: String, story: String?, _ data: [String: EventValue]) {
        if inFront || !live {
            record(kind, story: story, data)
        } else {
            unsaid.append { [weak self] in self?.record(kind, story: story, data) }
        }
    }

    /// When iOS is asked to wake the app (`EditionRefresh`); nil for the UI test's demo stories, and in onboarding.
    var nextWake: Date? {
        guard live, !onboardingOpen else { return nil }
        return schedule.wake(after: Date(), ready: !editionDue && !(main.map(needsNewStories) ?? true))
    }

    /// iOS has woken the app in the background, after an edition's time (`EditionRefresh`): the edition is made from
    /// adn.com's stories now, and its first photos are downloaded and framed, so it's there when the reader opens the
    /// app (the owner's go-ahead, Dec. 29, 2026). iOS gives it about 30 seconds.
    /// Nothing in it counts as shown until then. Without a connection the reader's last edition stays, and opening
    /// the app gets the new one, as before.
    @MainActor
    func prepareEdition() async {
        defer { preparing = false }
        guard live, !onboardingOpen, !inFront else { return }
        let began = Date()
        // The reader may have started on it on another device.
        DeviceSync.shared.refresh()
        takeShared(showing: true)
        // The app's own load, if iOS started it for this.
        while loading, !Task.isCancelled { try? await Task.sleep(nanoseconds: 50_000_000) }
        let wanted: Bool = editionDue || (main.map(needsNewStories) ?? true)
        if wanted, !Task.isCancelled { await loadLive() }
        // Opened meanwhile: the reader has it.
        guard !inFront, !Task.isCancelled else { return }
        var result = wanted ? "made" : "had it"
        var framed = 0
        if editionDue || (main.map(needsNewStories) ?? true) {
            result = "no stories"
        } else {
            let photos: [Photo] = stories.dropFirst(page).prefix(3).compactMap { $0.imgs.first }
            framed = await PhotoLab.shared.ready(photos, by: began.addingTimeInterval(20))
            if wanted, main?.unopened == true {
                main?.readied = Date()
                saveEdition()
            }
            // The Rabbit Hole's stories, which come after the edition.
            while sectionsLoading, !Task.isCancelled, Date().timeIntervalSince(began) < 24 {
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
        }
        // How often iOS does this, how long after the edition's time, and how it went (not the reader's doing).
        let due: EditionSchedule.Slot = schedule.slot(at: began)
        record("background_refresh", [
            "result": .text(result), "edition": .text(due.edition.rawValue), "photos": .number(Double(framed)),
            "minutes": .rounded(began.timeIntervalSince(due.start) / 60, 1),
            "seconds": .number(Self.hundredths(Date().timeIntervalSince(began))),
        ])
        EventRecorder.shared.save()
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
    var endPhoto: Photo? { endScenery?.photo }

    /// The same on the iPad: covering the part left of the deck, not zoomed out as on the phone
    /// (`PadFraming.scenery`, feedback #111, #165).
    func padEndPhoto(on screen: ScreenSize) -> Photo? { endPhoto.map { PadFraming.scenery($0, on: screen) } }

    /// The scenery behind the end card (`endPhoto`).
    var endScenery: Scenery? {
        let edition: EditionSchedule.Edition?
        let date: Date
        switch kind {
        case .main(let e):
            edition = e
            date = main?.slot.start ?? Date()
        case .moreOfToday:
            edition = nil
            date = Date()
        case .saved, .clippings, .posts:
            return nil
        }
        return Scenery.pick(scenery, light: Scenery.light(for: edition, at: date), on: date)
    }

    /// The reader's editions, times and reminders. A new plan (two editions or one) brings its edition now; a
    /// new time brings the edition then, unless it makes another edition due now.
    func setSchedule(_ s: EditionSchedule) {
        guard s != schedule else { return }
        let before: EditionSchedule = schedule
        schedule = s
        if let data = try? JSONEncoder().encode(s) { defaults.set(data, forKey: Self.scheduleKey) }
        // Shared with the reader's other devices: the later setting wins.
        if live {
            scheduleSet = (Date().timeIntervalSinceReferenceDate, DeviceSync.shared.device)
            defaults.set(["at": scheduleSet.at, "device": scheduleSet.device], forKey: Self.scheduleSetKey)
            DeviceSync.shared.put(SharedSchedule(at: scheduleSet.at, device: scheduleSet.device, schedule: s), .schedule)
        }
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
        tourDid(.openedSettings)
    }

    func showMoreOfToday() {
        // A More tap: the main measure of engagement, with finishing the edition (edition-engine.md).
        record("more_tapped", ["edition_size": .number(Double(stories.count))])
        show(.moreOfToday, fresh: feed.moreOfToday, top: 0, older: false)
    }

    /// The stories More of today would bring: none more than `Reader.newFor` old.
    var moreOfTodayCount: Int {
        reader.nextEdition(all: library, fresh: feed.moreOfToday, top: 0, older: false).list.count
    }

    func showSaved() {
        let list: [Story] = reader.savedEdition(from: library)
        present(.saved, list, why: list.map { _ in Why(.list) })
    }

    func showClippings() {
        let list: [Story] = reader.clippingsEdition(from: library)
        present(.clippings, list, why: list.map { _ in Why(.list) })
    }

    /// The newest stories with posts from X or Instagram, for testers to see them in the app whenever they like (the
    /// owner, Dec. 30, 2026: an edition can go days without one, and one already opened doesn't come back). Those with
    /// posts from both come first. They're nearly all in adn.com's sports feed, which goes back about four weeks.
    /// False if there are none, or adn.com can't be reached.
    @MainActor
    func showPosts() async -> Bool {
        guard live else {
            // The UI test's demo stories.
            let demo: [Story] = ADNFeed.withPosts(feed.all)
            if !demo.isEmpty { present(.posts, demo, why: demo.map { _ in Why(.list) }) }
            return !demo.isEmpty
        }
        let datas: [Data] = await SectionFeeds.shared.data(["sports", "nation-world"], timeout: 15)
        let year: Int = ADNFeed.currentYear()
        let found: [Story] = await Task.detached(priority: .userInitiated) { () -> [Story] in
            let items: [ADNFeed.Item] = datas.flatMap { (try? ADNFeed.items($0)) ?? [] }
            return ADNFeed.withPosts(ADNFeed.stories(from: [], more: items, year: year).extra)
        }.value
        guard !found.isEmpty else { return false }
        // Known to the app, so they can be saved and opened as any other.
        let have = Set(library.map(\.id))
        linked += found.filter { !have.contains($0.id) }
        present(.posts, found, why: found.map { _ in Why(.list) })
        return true
    }

    func toggleSave(_ story: Story) {
        reader.toggleSave(story.id)
        record(reader.isSaved(story.id) ? "saved" : "unsaved", story: story.id)
        persist()
        shareSoon()
    }

    func toggleClip(_ story: Story) {
        reader.toggleClip(story.id)
        record(reader.isClipped(story.id) ? "clipped" : "unclipped", story: story.id)
        persist()
        shareSoon()
    }

    /// The share sheet opened for a story's link (whether it was sent isn't known).
    func shareOpened(_ story: Story) {
        record("share_opened", story: story.id)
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
            let variant: OnboardingSample.Variant = onboarding?.variant ?? .a
            async let latest: Data? = Self.download(ADNFeed.latest, timeout: 15)
            async let sections: [Data] = SectionFeeds.shared.data(ADNFeed.sampleSections(variant), timeout: 15)
            let (latestData, sectionData) = await (latest, sections)
            let year: Int = ADNFeed.currentYear()
            let parsed: (latest: [Story], sections: [Story]) = await Task.detached(priority: .userInitiated) {
                let latest: [Story] = latestData.flatMap { try? ADNFeed.stories($0, year: year) } ?? []
                let items: [ADNFeed.Item] = sectionData.flatMap { (try? ADNFeed.items($0)) ?? [] }
                // The section feeds' stories, once each, newest first.
                return (latest, ADNFeed.stories(from: [], more: items, year: year).extra)
            }.value
            latestForSample = parsed.latest
            sectionsForSample = parsed.sections
            latestTried = true
        }
        makeSample()
    }

    /// A page from adn.com, or nil.
    private static func download(_ url: URL, timeout: TimeInterval) async -> Data? {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode ?? 200 == 200 else { return nil }
        return data
    }

    /// The 8 stories to rate (`OnboardingSample`), from the homepage's stories after its top three (they lead
    /// every edition anyway), then adn.com's latest, then the section feeds' for the kinds still missing. Made
    /// once, from adn.com's stories just fetched (on the reader's phone, never the demo stories), so it doesn't
    /// change while the reader rates.
    private func makeSample() {
        guard onboardingOpen, sample.isEmpty, let o = onboarding else { return }
        if live {
            guard latestTried, case .live = source else { return }
        }
        let skip: Int = order == .editors ? Reader.topStories : 0
        let pool: [Story] = (feed.morning + feed.moreOfToday + latestForSample + sectionsForSample).map(withTopics)
        sample = OnboardingSample.pick(from: pool, variant: o.variant, skip: skip)
            .map { SampleCard(story: $0.story, slot: $0.slot) }
        let photos: [Photo] = sample.compactMap { $0.story.imgs.first }
        PhotoAddresses.shared.note(sample.map(\.story))
        Task { @MainActor in
            PhotoLab.shared.want(photos)
        }
    }

    /// The reader's answer to "How interesting is this?": on onboarding's cards (`source` "onboarding", with
    /// the card's `slot` and `position`) or at the end of a story ("story_end").
    func rate(_ story: Story, _ rating: Rating, source: String, slot: OnboardingSample.Slot? = nil,
              position: Int? = nil) {
        guard var o = onboarding else { return }
        let story: Story = withTopics(story)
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
        if source == "onboarding" { tourDid(.rated) }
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
        ratingCardsShown = false
        leftOnboarding()
        let due: EditionSchedule.Slot = schedule.slot(at: Date())
        startEdition(due, replacing: main?.slot == due)
    }

    /// No connection, so no stories to rate: the reader goes on to the edition the phone has, and onboarding
    /// comes again next time the app starts.
    func postponeOnboarding() {
        guard onboardingOpen else { return }
        record("onboarding_postponed")
        onboardingOpen = false
        ratingCardsShown = false
        leftOnboarding()
        let due: EditionSchedule.Slot = schedule.slot(at: Date())
        startEdition(due, replacing: main?.slot == due)
    }

    // MARK: - The tutorial

    /// The UI tests: no tutorial, unless the test is about it (`-tour`; `newReader` with onboarding).
    func useTour(_ t: Tour) {
        tour = t
        tipShowing = nil
        saveTour()
    }

    /// "Show the tutorial again" in Your editions: the tour from its welcome on the edition, and every tip again.
    func tourAgain() {
        tour = .again
        tipShowing = nil
        saveTour()
        record("tour_step", ["step": .text(Tour.Step.welcome.rawValue), "action": .text("again")])
    }

    /// Show me, Next or Start reading.
    func tourNext() {
        guard let s = tour.step else { return }
        tour.next()
        recordTour(s, "next")
    }

    /// Skip the tour (tips still come).
    func tourSkip() {
        guard let s = tour.step else { return }
        tour.skip()
        recordTour(s, "skipped")
    }

    /// The reader did what the step on screen shows them how to do: on to the next step.
    func tourDid(_ action: Tour.Action) {
        guard let s = tour.step else { return }
        tour.did(action)
        if tour.step != s { recordTour(s, "done") }
    }

    /// A step on screen for the first time (each time it comes back, as after a story, it's the same step).
    func tourShown(_ s: Tour.Step) {
        record("tour_step", ["step": .text(s.rawValue), "action": .text("shown")])
    }

    /// A tip on screen: shown once, so it won't come again whatever happens next.
    func showTip(_ tip: Tour.Tip) {
        guard tour.wants(tip), tipShowing == nil else { return }
        tour.saw(tip)
        tipShowing = tip
        saveTour()
        record("tour_tip", ["tip": .text(tip.rawValue), "action": .text("shown")])
    }

    /// Got it; or the reader did what it says (tapped the photo, went back), or left (`how` "gone").
    func closeTip(_ how: String) {
        guard let tip = tipShowing else { return }
        tipShowing = nil
        record("tour_tip", ["tip": .text(tip.rawValue), "action": .text(how)])
    }

    /// No more tips.
    func noMoreTips() {
        tour.noMoreTips()
        saveTour()
        closeTip("no_more_tips")
    }

    private func leftOnboarding() {
        tour.leftOnboarding()
        saveTour()
    }

    private func recordTour(_ s: Tour.Step, _ action: String) {
        saveTour()
        record("tour_step", ["step": .text(s.rawValue), "action": .text(action),
                             "skipped": .flag(tour.skipped), "done": .flag(tour.isDone)])
    }

    private func saveTour() {
        guard let data = try? JSONEncoder().encode(tour) else { return }
        defaults.set(data, forKey: Self.tourKey)
    }

    private func saveOnboarding() {
        guard let o = onboarding, let data = try? JSONEncoder().encode(o) else { return }
        defaults.set(data, forKey: Self.onboardingKey)
    }

    /// The page on screen: a swipe on the edition, or reading on to the next story. Recorded when it changes:
    /// a card seen and not opened is a story swiped past, which doesn't come back in a later edition (a top-three
    /// story gets one more turn; `Reader`).
    func turn(to i: Int) {
        let changed: Bool = i != page
        let wasEnd: Bool = page == stories.count
        page = i
        guard changed else { return }
        openEdition()
        started = true
        moved(story: stories.indices.contains(i) ? stories[i].id : nil, open: false)
        if wasEnd { leaveEndCard() }
        if stories.indices.contains(i) {
            record("card_shown", story: stories[i].id, ["position": .number(Double(i))])
            reader.markSeen(stories[i].id)
            persist()
            if let lead = stories[i].imgs.first { photoShown(lead, story: stories[i].id, place: "edition") }
        } else if i == stories.count {
            reachedEnd()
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
            openEdition()
            started = true
            if let id = readingNow { leave(id, at: now) }
            readingNow = story.id
            openedAt = now
            // Its place in the edition, or a detour (a Rabbit Hole story).
            var place: [String: EventValue] = ["detour": .flag(true)]
            if let at = stories.firstIndex(where: { $0.id == story.id }) { place = ["position": .number(Double(at))] }
            record("story_opened", story: story.id, place)
            // Opened, read or not: it isn't put in an edition again (feedback #97 and #98).
            if reader.markOpened(story.id) { persist() }
        }
        var r: Reading = readings[story.id] ?? Reading(words: story.wordCount)
        r.look(top: top, bottom: bottom, at: now)
        readings[story.id] = r
        countIfRead(story.id)
        // In a story of the edition: the reader's place.
        if stories.contains(where: { $0.id == story.id }) { moved(story: story.id, open: true, top: top) }
    }

    /// The reader has left the story they were in (back to the edition, on to another story, or out of the app:
    /// `closing` false, the story still open, the place still in it).
    func leaveStory(closing: Bool = true) {
        if closing, let p = place, p.open, let id = p.story, id == readingNow ?? id {
            moved(story: id, open: false)
        }
        guard let id = readingNow else { return }
        leave(id, at: Date().timeIntervalSinceReferenceDate)
        readingNow = nil
    }

    /// How far into a story the reader got and how much they read, for feedback notes.
    func readingSummary(_ story: Story) -> String? { readings[story.id]?.summary }

    private func leave(_ id: String, at time: Double) {
        readings[id]?.leave(at: time)
        countIfRead(id)
        // The words read (all visits so far): what's new counts toward today (the end card's numbers).
        if let r = readings[id] {
            days.credit(story: id, wordsRead: Int((r.read * Double(r.words)).rounded()), seconds: r.seconds, on: today)
            saveDays()
        }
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
        days.storyRead(place: story(id).map { StoryTraits(withTopics($0)).place }, on: today)
        saveDays()
        recordInFront("story_read", story: id, ["words": .number(Double(r.words))])
        persist()
    }

    private func show(_ kind: EditionKind, fresh: [Story], top: Int, older: Bool = true) {
        let next = reader.nextEdition(all: library, fresh: fresh.map(withTopics), top: top,
                                      interests: onboarding?.interests, older: older)
        reader.begin(saved: next.saved, fresh: next.fresh)
        present(kind, next.list, why: next.why)
        persist()
    }

    /// `resuming`: the reader's edition, back on screen (recorded once, when it was made).
    private func present(_ next: EditionKind, _ list: [Story], why reasons: [Why], resuming id: UUID? = nil) {
        leaveEndCard()
        kind = next
        stories = list
        page = 0
        edition += 1
        started = false
        why = [:]
        for (s, w) in zip(list, reasons) where why[s.id] == nil { why[s.id] = w }
        editionID = id ?? UUID()
        resumeNext = nil
        // Recorded now if the app is on screen, or once it is (`openEdition`): not one made in the background until the
        // reader opens it. One made under onboarding, and made again from the reader's answers, isn't one they saw.
        if onboardingOpen {
            unshown = nil
        } else if inFront || !live {
            unshown = nil
            recordShown(next, list, why: reasons, new: id == nil)
        } else {
            let new: Bool = id == nil || (main?.id == id && main?.unopened == true)
            unshown = { [weak self] in self?.recordShown(next, list, why: reasons, new: new) }
        }
        // What was found in its first photo before, read at once, so it opens framed.
        if live, let lead = list.first?.imgs.first { PhotoLab.shared.recall(lead) }
        // The photos, analyzed in the order they'll be seen: each story's first photo, then the rest.
        let leads: [Photo] = list.compactMap { $0.imgs.first }
        let others: [Photo] = list.flatMap { $0.imgs.dropFirst() }
        PhotoAddresses.shared.note(list)
        Task { @MainActor in
            PhotoLab.shared.want(leads + others)
            // And the videos in its stories, before the reader opens them.
            await self.fetchVideos(list)
            // And its writers the phone doesn't know yet.
            if self.live { await Authors.shared.learn(ahead: list) }
        }
    }

    /// An edition in front of the reader. A new one is recorded with why each story is there ("Why this story"), and, if
    /// it was made ready in the background, how many minutes before. And its first card is shown.
    private func recordShown(_ kind: EditionKind, _ list: [Story], why reasons: [Why], new: Bool) {
        var data: [String: EventValue] = ["kind": .text(kind.record), "size": .number(Double(list.count))]
        if new {
            // Not testers' own look at posts, which isn't one of the reader's editions.
            if kind != .posts {
                EventRecorder.shared.edition(EditionRecord(id: editionID, kind: kind.record, stories: list.map(\.id),
                                                           why: reasons))
            }
            if main?.id == editionID, let at = main?.readied {
                data["ready_minutes"] = .rounded(Date().timeIntervalSince(at) / 60, 1)
            }
            record("edition_started", data)
        } else {
            record("edition_resumed", data)
        }
        if let first = list.first {
            record("card_shown", story: first.id, ["position": .number(0)])
            reader.markSeen(first.id)
            if let lead = first.imgs.first { photoShown(lead, story: first.id, place: "edition") }
        }
    }

    /// The videos in these stories, from the story service (adn.com's feeds leave them out; the owner, Dec. 11,
    /// 2026, feedback #94), with their sections and tags (`topics`): for the feed's stories as they come, an
    /// edition's as it's made, and a story the reader opens (one from The Rabbit Hole). Each story is asked about
    /// once while the app runs, 20 at a time; again later if the service didn't answer.
    @MainActor
    func fetchVideos(_ stories: [Story]) async {
        guard live else { return }
        var ask: [String] = []
        var ids: [String: String] = [:]
        for s in stories where s.link.hasPrefix("https://www.adn.com/") && ADNFeed.addressDay(s.link) != nil {
            let address: String = Video.address(s.link)
            guard !videosAsked.contains(address), ids[address] == nil else { continue }
            ids[address] = s.id
            ask.append(address)
        }
        guard !ask.isEmpty else { return }
        videosAsked.formUnion(ask)
        var learned = false
        for start in stride(from: 0, to: ask.count, by: 20) {
            let part: [String] = Array(ask[start..<min(ask.count, start + 20)])
            guard let data = await EventRecorder.shared.videos(part) else {
                videosAsked.subtract(part)
                continue
            }
            for (address, list) in Video.parse(data) {
                if let id = ids[address] { videos[id] = list }
            }
            for (address, t) in StoryTopics.parse(data) where ids[address] != nil {
                topics[address] = t
                learned = true
            }
        }
        if learned { saveTopics() }
    }

    /// The story with its sections and tags, where the story service has said them (`StoryTraits` reads them).
    func withTopics(_ story: Story) -> Story {
        story.with(topics[Video.address(story.link)])
    }

    /// Kept for stories from the last six weeks.
    private func saveTopics() {
        let recent = Date().addingTimeInterval(-42 * 86400)
        topics = topics.filter { ADNFeed.addressDay($0.key).map { $0 > recent } ?? false }
        if let data = try? JSONEncoder().encode(topics) { defaults.set(data, forKey: Self.topicsKey) }
    }

    /// A video the reader opened in the player (`VideoPlayer`).
    func videoPlayed(_ video: Video, story: Story) {
        record("video_played", story: story.id, ["seconds": .number(Double(video.seconds)),
                                                 "stream": .text(video.hls.isEmpty ? "mp4" : "hls")])
    }

    /// A photo on screen behind the edition's card or a story's (`place`), recorded once each time the app
    /// starts: with the reframings in feedback notes (`photo_reframed`), how often the automatic framing needed
    /// fixing, build by build (the owner, Dec. 10, 2026; the `framing_trend` view). `framing` says whose framing
    /// was shown: "auto", "hand" (set in a note, or from the art bank) or "plain" (not analyzed yet).
    func photoShown(_ photo: Photo, story: String, place: String) {
        guard live, inFront, photo.src.hasPrefix("http") else { return }
        let key: String = place + " " + photo.src
        guard !photosShown.contains(key) else { return }
        photosShown.insert(key)
        let lab: PhotoLab = PhotoLab.shared
        let shown: Photo = lab.photo(photo)
        let framing: String = shown.hand(inPadStory: place == "pad story") != nil ? "hand" : (lab.analyzed[photo.src] != nil ? "auto" : "plain")
        record("photo_shown", story: story, ["photo": .text(photo.src), "place": .text(place),
                                            "kind": .text(shown.kind.rawValue), "framing": .text(framing)])
    }

    // MARK: The end card's surprise (docs/adn-app/end-card.md)

    private var today: Int { ReadingDays.dayNumber(Date(), calendar: .current) }

    private func saveDays() {
        if let data = try? JSONEncoder().encode(days) { defaults.set(data, forKey: Self.daysKey) }
    }

    /// The reporter to meet at the end: one of the edition's staff, with a headshot and a bio; one whose story
    /// the reader read first.
    private func reporterToMeet() -> (person: AuthorCard.Person, story: Story)? {
        let staff: [(person: AuthorCard.Person, story: Story)] = stories.compactMap { s in
            guard let p = s.author?.people.first(where: { !$0.bio.isEmpty && !$0.img.isEmpty && $0.org.isEmpty })
            else { return nil }
            return (p, s)
        }
        return staff.first { reader.isRead($0.story.id) } ?? staff.first
    }

    /// The end card's plan for the edition on screen: its surprise, picked the first time its end is drawn and
    /// kept. Only the day's editions have one (not More of today, Saved or Clippings).
    func endPlan() -> EndPlan? {
        guard case .main = kind else { return nil }
        if let p = endPlans[editionID] { return p }
        let n = today
        let d = days.day(n)
        let scene: Scenery? = endScenery
        let meet = reporterToMeet()
        var f = EndCardFacts()
        f.wordsToday = d.words
        f.secondsToday = d.seconds
        f.storiesToday = d.stories
        f.placesToday = d.places.compactMap { StoryTraits.Place(rawValue: $0) }
        f.streak = days.streak(today: n)
        f.streakMilestone = days.streakMilestone(today: n)
        f.wordMilestone = days.wordMilestone(today: n)
        f.reporter = meet != nil
        f.postcard = scene != nil
        f.rated = editionRatings[editionID.uuidString] != nil
        f.saved = savedCount
        f.daylight = true
        let pick = EndCardPick.pick(f, last: lastSurprise, seed: EndCardPick.seed(editionID.uuidString),
                                    holdOut: Self.endHoldOut)
        let plan = EndPlan(surprise: pick.surprise, candidates: pick.candidates, heldOut: pick.heldOut, facts: f,
                           reporter: meet?.person, reporterStory: meet?.story.title, scenery: scene)
        endPlans[editionID] = plan
        return plan
    }

    /// The reader reached the end card: the day counts toward the streak, the postcard is collected, and what it
    /// showed is recorded (with the surprises it could have shown, to compare them fairly).
    private func reachedEnd() {
        let n = today
        if finishedEditions.insert(editionID).inserted {
            days.editionFinished(on: n)
            saveDays()
        }
        let read: Int = stories.filter { reader.isRead($0.id) }.count
        var d: [String: EventValue] = ["size": .number(Double(stories.count)), "read": .number(Double(read)),
                                       "words_today": .number(Double(days.day(n).words)),
                                       "streak": .number(Double(days.streak(today: n)))]
        if let plan = endPlan() {
            d["surprise"] = .text(plan.surprise?.rawValue ?? "none")
            d["candidates"] = .text(plan.candidates.map(\.rawValue).joined(separator: ","))
            d["held_out"] = .flag(plan.heldOut)
            if let s = plan.surprise {
                lastSurprise = s
                defaults.set(s.rawValue, forKey: Self.lastSurpriseKey)
            }
            if let scene = plan.scenery, !postcards.contains(scene.id) {
                postcards.append(scene.id)
                defaults.set(postcards, forKey: Self.postcardsKey)
            }
        }
        record("edition_end", d)
        endShownAt = Date()
    }

    /// The reader left the end card (for another card, another edition or another app): how long it was on screen.
    func leaveEndCard() {
        guard let t = endShownAt else { return }
        endShownAt = nil
        record("end_card_left", ["seconds": .rounded(Date().timeIntervalSince(t), 1),
                                 "surprise": .text(endPlans[editionID]?.surprise?.rawValue ?? "none")])
    }

    /// A tap on the end card: its surprise's button, or More.
    func endTapped(_ action: String) {
        record("end_card_tapped", ["action": .text(action),
                                   "surprise": .text(endPlans[editionID]?.surprise?.rawValue ?? "none")])
    }

    /// Today's reading, the streak and today's milestones, as the end card is drawn.
    var readingToday: ReadingDays.Day { days.day(today) }
    var streakNow: Int { days.streak(today: today) }
    var streakMilestoneToday: Bool { days.streakMilestone(today: today) }
    var wordMilestoneToday: Int? { days.wordMilestone(today: today) }

    /// The postcard's number in the reader's collection, and how many there are.
    func postcardNumber(_ scene: Scenery) -> (number: Int, of: Int) {
        let n: Int = (postcards.firstIndex(of: scene.id).map { $0 + 1 }) ?? postcards.count + 1
        return (n, max(scenery.count, n))
    }

    /// The share sheet closed after a postcard: sent (and with which app) or not.
    func postcardShared(_ scene: Scenery, app: String?, completed: Bool) {
        record("postcard_sent", ["photo": .text(scene.id), "app": .text(app ?? ""), "completed": .flag(completed)])
    }

    /// The reader's answer to "How was today's edition?" (it can be changed).
    func editionRating() -> Rating? { editionRatings[editionID.uuidString] }

    func rateEdition(_ r: Rating) {
        editionRatings[editionID.uuidString] = r
        // The last 60 editions' answers are enough to show the one on screen.
        if editionRatings.count > 60, let oldest = editionRatings.keys.sorted().first { editionRatings[oldest] = nil }
        if let data = try? JSONEncoder().encode(editionRatings) { defaults.set(data, forKey: Self.editionRatingsKey) }
        let read: Int = stories.filter { reader.isRead($0.id) }.count
        record("edition_rated", ["rating": .text(r.rawValue), "size": .number(Double(stories.count)),
                                 "read": .number(Double(read))])
    }

    /// The weather now in the town (the National Weather Service's forecast), or nil.
    var weatherLine: String? {
        Weather.current(weather, now: Date()).map { Weather.line($0, in: Self.town) }
    }

    /// The forecast now and next, for the iPad's weather card (`Weather.today`): none until it has come.
    func weatherToday(at now: Date) -> [Weather.Period] {
        Weather.today(weather, now: now)
    }

    /// The forecast, when the app starts and then at most every hour. Not for the UI test's demo stories.
    @MainActor
    func loadWeather() async {
        guard live else { return }
        if let t = weatherFetched, Date().timeIntervalSince(t) < 3600 { return }
        weatherFetched = Date()
        if forecastURL == nil, let (data, response) = try? await URLSession.shared.data(for: Weather.points(Self.town)),
           (response as? HTTPURLResponse)?.statusCode == 200 {
            forecastURL = Weather.forecastURL(data)
        }
        guard let url = forecastURL,
              let (data, response) = try? await URLSession.shared.data(for: Weather.request(url)),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let periods = Weather.periods(data) else {
            weatherFetched = nil
            return
        }
        weather = periods
        if let data = try? JSONEncoder().encode(periods) { defaults.set(data, forKey: Self.weatherKey) }
    }

    private func record(_ kind: String, story: String? = nil, _ data: [String: EventValue] = [:]) {
        EventRecorder.shared.record(kind, story: story, edition: editionID, data)
    }

    private func saveEdition() {
        guard let m = main, let data = try? JSONEncoder().encode(m) else { return }
        defaults.set(data, forKey: Self.editionKey)
    }

    // MARK: - The reader's other devices (docs/device-sync.md)

    /// The reader moved in their edition: a card turned, a story opened, scrolled or closed. Their place is
    /// kept and shared. Only the reader's own moves count: not the edition or story opening where the app picked
    /// up a place (`followedAt`), nor showing the edition again at the same place.
    private func moved(story: String?, open: Bool, top: Double = 0) {
        guard live, kind.isMain, let m = main, m.id == editionID else { return }
        if let f = followedAt, Date().timeIntervalSince(f) < Self.followSeconds { return }
        let t: Double = open ? min(1, max(0, top)) : 0
        if let p = place, p.at > 0, p.edition == m.id, p.story == story, p.open == open, abs(p.top - t) < 0.01 { return }
        place = ReadingPlace(at: Date().timeIntervalSinceReferenceDate, device: DeviceSync.shared.device,
                             edition: m.id, story: story, open: open, top: t)
        savePlace()
        shareSoon()
    }

    private func savePlace() {
        guard let p = place, let data = try? JSONEncoder().encode(p) else { return }
        defaults.set(data, forKey: Self.placeKey)
    }

    /// Shares the reader's place and history a moment after they change (a scroll is many changes).
    private func shareSoon() {
        guard live else { return }
        shareTask?.cancel()
        shareTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled else { return }
            self?.shareNow()
        }
    }

    /// Shares the reader's place, their edition and how far into its stories they got, what they've read,
    /// opened, swiped past, saved and clipped, and their saved and clipped stories (the newest, as many as fit).
    /// Also as the app goes to the background.
    func shareNow() {
        guard live else { return }
        shareTask?.cancel()
        shareTask = nil
        let sync = DeviceSync.shared
        sync.put(reader, .reader)
        if var m = main, let p = place, p.edition == m.id {
            // Whether it's been opened here, and was made ready here, is this device's.
            m.unopened = nil
            m.readied = nil
            let ids = Set(m.stories.map(\.id))
            sync.put(SharedEdition(place: p, edition: m, readings: readings.filter { ids.contains($0.key) }), .edition)
        }
        var list: [Story] = kept.sorted {
            max(reader.saved[$0.id] ?? 0, reader.clipped[$0.id] ?? 0) > max(reader.saved[$1.id] ?? 0, reader.clipped[$1.id] ?? 0)
        }
        while !list.isEmpty && !sync.put(list, .kept) { list.removeLast(max(1, list.count / 4)) }
    }

    /// What the reader's other devices shared: their history is taken in, and their place, when it's later than
    /// the reader's last move here and in the edition due now, is where this device picks up (`showing`: the
    /// edition on screen moves there; false at launch, before it's shown). Shared back only what the other
    /// devices don't have yet, so two devices never answer each other's changes without end.
    func takeShared(showing: Bool) {
        guard live else { return }
        let sync = DeviceSync.shared
        let shared: SharedEdition? = sync.get(SharedEdition.self, .edition)
        var changed = false
        if let other = sync.get(Reader.self, .reader) {
            let same: Bool = shared?.edition.id == main?.id
            var merged = reader
            merged.merge(other, sameEdition: same)
            if merged != reader {
                reader = merged
                changed = true
            }
            var theirs = other
            theirs.merge(reader, sameEdition: same)
            if theirs != other { shareSoon() }
        }
        // Their saved and clipped stories this device doesn't have.
        if let theirs = sync.get([Story].self, .kept) {
            let have = Set(library.map(\.id))
            let new: [Story] = theirs.filter {
                !have.contains($0.id) && (reader.isSaved($0.id) || reader.isClipped($0.id))
            }
            if !new.isEmpty {
                kept += new
                changed = true
            }
        }
        if changed { persist() }
        if let s = sync.get(SharedSchedule.self, .schedule) {
            if s.at > scheduleSet.at + ReadingPlace.leeway, s.device != DeviceSync.shared.device {
                takeSchedule(s)
            } else if scheduleSet.at > s.at + ReadingPlace.leeway {
                sync.put(SharedSchedule(at: scheduleSet.at, device: scheduleSet.device, schedule: schedule), .schedule)
            }
        } else if scheduleSet.at > 0 {
            sync.put(SharedSchedule(at: scheduleSet.at, device: scheduleSet.device, schedule: schedule), .schedule)
        }
        guard let shared, !onboardingOpen else { return }
        if shared.readings.contains(where: { readings[$0.key] != $0.value }) {
            for (id, r) in shared.readings {
                var mine: Reading = readings[id] ?? r
                mine.merge(r)
                readings[id] = mine
                countIfRead(id)
            }
            if let data = try? JSONEncoder().encode(readings) { defaults.set(data, forKey: Self.readingsKey) }
        }
        let due: EditionSchedule.Slot = schedule.slot(at: Date())
        // The reader's place here counts only in the edition due now: one in an earlier edition is behind.
        let mine: ReadingPlace? = (main?.slot == due && place?.edition == main?.id) ? place : nil
        guard shared.edition.slot == due, shared.place.takesOver(mine) else { return }
        takePlace(shared, showing: showing)
    }

    /// The reader's place from another device: its edition becomes theirs here, and, if the app is showing,
    /// the edition on screen moves to it.
    private func takePlace(_ shared: SharedEdition, showing: Bool) {
        let m: MainEdition = shared.edition
        if main?.id != m.id {
            // This device's edition, made for the same time, gives way: its saved stories get their turn later.
            if let mine = main { reader.undo(led: mine.led.filter { !m.led.contains($0) }) }
            main = m
            saveEdition()
            persist()
        }
        place = shared.place
        savePlace()
        if shared.place.at > 0 { started = true }
        recordInFront("place_taken", story: shared.place.story,
                      ["open": .flag(shared.place.open), "top": .rounded(shared.place.top),
                       "seconds_ago": .rounded(Date().timeIntervalSinceReferenceDate - shared.place.at, 0)])
        guard showing else { return }
        resumeEdition(m, at: shared.place)
    }

    /// The reader's editions, times and reminders as set on another device, later than here.
    private func takeSchedule(_ s: SharedSchedule) {
        scheduleSet = (s.at, s.device)
        defaults.set(["at": s.at, "device": s.device], forKey: Self.scheduleSetKey)
        guard s.schedule != schedule else { return }
        schedule = s.schedule
        if let data = try? JSONEncoder().encode(s.schedule) { defaults.set(data, forKey: Self.scheduleKey) }
        Task { @MainActor in
            let status: String = await EditionReminders.sync(s.schedule, ask: false)
            EventRecorder.shared.setSchedule(s.schedule, reminders: status)
        }
    }

    /// For feedback notes: where the reader's place came from, and how big the shared values are.
    /// Where the editions' stories come from, for a feedback note.
    var feedLine: String {
        switch source {
        case .live(let date):
            let at: String = date.formatted(date: .abbreviated, time: .shortened)
            if let stopped = homepageStopped {
                return "adn.com's latest stories, fetched \(at); the homepage feed stopped, last built "
                    + stopped.formatted(date: .abbreviated, time: .shortened)
            }
            return (order == .editors ? "the homepage feed" : "adn.com's latest stories") + ", fetched \(at)"
        case .saved(let date):
            return "the stories saved on this device (offline), fetched "
                + date.formatted(date: .abbreviated, time: .shortened)
        case .demo:
            return "the demo stories"
        }
    }

    var syncLine: String {
        guard live else { return "off (demo stories)" }
        guard let p = place else { return "no place yet; shared: \(DeviceSync.shared.sizes)" }
        let whose: String = p.device == DeviceSync.shared.device ? "this device" : "another device"
        let ago: String = p.at > 0 ? "\(Int(Date().timeIntervalSinceReferenceDate - p.at))s ago" : "not moved yet"
        let at: String = p.story == nil ? "the end" : (p.open ? "in a story, \(Int((p.top * 100).rounded()))% in" : "on a card")
        return "place from \(whose) (\(ago)), \(at); shared: \(DeviceSync.shared.sizes)"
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
        PhotoAddresses.shared.note(stories)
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

/// What an edition's end card shows (`EditionStore.endPlan`): its surprise, the others it could have shown,
/// whether it was held out (plain, to measure against), and what the surprise needs.
struct EndPlan: Equatable {
    var surprise: EndSurprise?
    var candidates: [EndSurprise]
    var heldOut: Bool
    var facts: EndCardFacts
    var reporter: AuthorCard.Person?
    var reporterStory: String?
    var scenery: Scenery?
}
