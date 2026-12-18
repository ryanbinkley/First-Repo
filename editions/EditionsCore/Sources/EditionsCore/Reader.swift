import Foundation

/// What the reader has saved, clipped, read and seen, and the rules that turn it into editions
/// (the owner, rounds 16, 23 and 25, and Dec. 6, 2026):
/// - Each edition starts with the homepage's top `topStories` stories the reader hasn't read (big news comes
///   first, ahead of anything saved), then the reader's saved stories, then the other new stories,
///   `editionSize` in all.
/// - A saved story has its turn in one edition only. If it isn't read there, it waits in the Saved Edition.
///   Saving it again (after taking it out) gives it another turn.
/// - Reading `readAt` of a story's text (`Reading`: on screen long enough to be read, so a fast fling past it
///   doesn't count) counts as reading it, and takes it out of the Saved Edition, quietly (no note since round
///   30). A read story isn't put in an edition again, nor one the reader has been to the end of (feedback #74).
/// - A story the reader has seen doesn't keep coming back (the owner, Dec. 6, 2026; built Dec. 12 after feedback
///   #91, #97 and #98, two stories in edition after edition: "Why do they keep coming up"). One they
///   opened isn't put in an edition again, read or not. One whose card they saw and swiped past isn't put in a
///   later edition, except one of the homepage's top three: "if it's a top 3 story, and they swiped past it
///   (never entered story mode) then we can show it one more time." A card they never got to doesn't count.
/// - The Clippings Edition keeps a story for good, read or not, until the reader takes it out.
public struct Reader: Codable, Hashable, Sendable {
    public static let editionSize = 8
    public static let readAt = 2.0 / 3.0
    /// The homepage's top stories that lead every edition, read ones left out.
    public static let topStories = 3
    /// A story published longer ago than this isn't new. The homepage keeps features from weeks before low on
    /// its list, and the reader's interests could rank them up past the day's news (the owner, Dec. 11, 2026:
    /// "there are old stories included in my edition. Why is that? Are you out of current stories to show
    /// me?"). One goes in an edition only when nothing newer is left to fill it, never in More of Today.
    public static let newFor: TimeInterval = 3 * 86400

    /// When the story was published: the feed's date, else the day in its address; nil when neither says.
    public static func published(_ story: Story) -> Date? { story.published ?? ADNFeed.addressDay(story.link) }

    /// Published more than `newFor` before `now` (a story with no date counts as new).
    public static func isOld(_ story: Story, now: Date) -> Bool {
        published(story).map { now.timeIntervalSince($0) > newFor } ?? false
    }

    /// Saved and clipped stories, numbered in the order the reader saved or clipped them.
    public private(set) var saved: [String: Int] = [:]
    public private(set) var clipped: [String: Int] = [:]
    /// Saved stories that have had their turn leading an edition.
    public private(set) var led: Set<String> = []
    public private(set) var read: Set<String> = []
    /// Stories the reader has been to the end of (`Reading.finished`), read or not: none is put in an edition
    /// again (feedback #74: a story skimmed to its end the evening before came back the next day, as only half
    /// of it counted as read). A saved one stays in the Saved Edition until it's read.
    public private(set) var finished: Set<String> = []
    /// New stories already put in an edition.
    public private(set) var shown: Set<String> = []
    /// Stories the reader opened, read or not: none is put in an edition again.
    public private(set) var opened: Set<String> = []
    /// Stories whose card was on the screen since the reader's edition began (in it, More of Today or a list):
    /// counted in `passed`, if not opened, when the next edition comes.
    public private(set) var seen: Set<String> = []
    /// How many editions each story's card was seen in and swiped past, never opened.
    public private(set) var passed: [String: Int] = [:]
    /// When each story was last saved or taken out of the Saved Edition, clipped or unclipped (seconds since
    /// 2001), so the later change wins when the reader's devices are merged (`merge`).
    public private(set) var savedAt: [String: Double] = [:]
    public private(set) var clippedAt: [String: Double] = [:]
    private var seq = 0

    /// A top-three story swiped past in this many editions doesn't lead another; any other story swiped past
    /// once isn't put in an edition again.
    public static let topPasses = 2

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case saved, clipped, led, read, finished, shown, opened, seen, passed, savedAt, clippedAt, seq
    }

    /// Kept on the phone: a reader saved before a field was added reads with it empty.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        saved = try c.decodeIfPresent([String: Int].self, forKey: .saved) ?? [:]
        clipped = try c.decodeIfPresent([String: Int].self, forKey: .clipped) ?? [:]
        led = try c.decodeIfPresent(Set<String>.self, forKey: .led) ?? []
        read = try c.decodeIfPresent(Set<String>.self, forKey: .read) ?? []
        finished = try c.decodeIfPresent(Set<String>.self, forKey: .finished) ?? []
        shown = try c.decodeIfPresent(Set<String>.self, forKey: .shown) ?? []
        opened = try c.decodeIfPresent(Set<String>.self, forKey: .opened) ?? []
        seen = try c.decodeIfPresent(Set<String>.self, forKey: .seen) ?? []
        passed = try c.decodeIfPresent([String: Int].self, forKey: .passed) ?? [:]
        savedAt = try c.decodeIfPresent([String: Double].self, forKey: .savedAt) ?? [:]
        clippedAt = try c.decodeIfPresent([String: Double].self, forKey: .clippedAt) ?? [:]
        seq = try c.decodeIfPresent(Int.self, forKey: .seq) ?? 0
    }

    public func isSaved(_ id: String) -> Bool { saved[id] != nil }
    public func isClipped(_ id: String) -> Bool { clipped[id] != nil }
    public func isRead(_ id: String) -> Bool { read.contains(id) }

    /// The story's card was on the screen.
    public mutating func markSeen(_ id: String) { seen.insert(id) }

    /// The reader opened the story. Returns true the first time.
    @discardableResult
    public mutating func markOpened(_ id: String) -> Bool { opened.insert(id).inserted }

    /// Save is a toggle; saving again lets the story lead an edition again. `at`: when (seconds since 2001).
    public mutating func toggleSave(_ id: String, at: Double = Date().timeIntervalSinceReferenceDate) {
        savedAt[id] = at
        if saved[id] != nil {
            saved[id] = nil
        } else {
            seq += 1
            saved[id] = seq
            led.remove(id)
        }
    }

    public mutating func toggleClip(_ id: String, at: Double = Date().timeIntervalSinceReferenceDate) {
        clippedAt[id] = at
        if clipped[id] != nil {
            clipped[id] = nil
        } else {
            seq += 1
            clipped[id] = seq
        }
    }

    /// For stories saved earlier that have already led an edition (the mockup's morning edition opens
    /// with two of them).
    public mutating func markSavedAndLed(_ id: String, at: Double = Date().timeIntervalSinceReferenceDate) {
        savedAt[id] = at
        seq += 1
        saved[id] = seq
        led.insert(id)
    }

    /// The story counts as read (its `Reading` says so). Returns true the first time.
    @discardableResult
    public mutating func markRead(_ id: String, at: Double = Date().timeIntervalSinceReferenceDate) -> Bool {
        guard !read.contains(id) else { return false }
        read.insert(id)
        if saved[id] != nil {
            saved[id] = nil
            savedAt[id] = at
        }
        return true
    }

    /// The reader has been to the end of the story. Returns true the first time.
    @discardableResult
    public mutating func markFinished(_ id: String) -> Bool {
        finished.insert(id).inserted
    }

    /// What the reader did on their other device, taken in (the owner, Dec. 18, 2026: "If i start an edition
    /// on the phone, does it pick up at the same place on the iPad?"). A story read, been to the end of, opened,
    /// shown or led on either device counts on both; a story swiped past counts the most editions either
    /// device saw it in. A story saved or taken out, clipped or unclipped on both takes the later change; one
    /// from before changes were timed is older than any timed one, and a story saved on either without a time
    /// stays saved. Cards seen count from the other device only in the same edition (`sameEdition`): seen in
    /// an edition this device never had, they'd count as swiped past when its next edition comes.
    public mutating func merge(_ other: Reader, sameEdition: Bool) {
        read.formUnion(other.read)
        finished.formUnion(other.finished)
        opened.formUnion(other.opened)
        shown.formUnion(other.shown)
        led.formUnion(other.led)
        for (id, n) in other.passed { passed[id] = max(passed[id] ?? 0, n) }
        if sameEdition { seen.formUnion(other.seen) }
        Self.take(&saved, &savedAt, theirs: other.saved, theirAt: other.savedAt, seq: &seq)
        Self.take(&clipped, &clippedAt, theirs: other.clipped, theirAt: other.clippedAt, seq: &seq)
    }

    /// The other device's saved (or clipped) stories, where its change is the later one. Stories new here keep
    /// the other device's order, after this one's.
    private static func take(_ mine: inout [String: Int], _ myAt: inout [String: Double],
                             theirs: [String: Int], theirAt: [String: Double], seq: inout Int) {
        let ids: [String] = Set(theirs.keys).union(theirAt.keys)
            .sorted { (theirs[$0] ?? 0, $0) < (theirs[$1] ?? 0, $1) }
        for id in ids {
            let wins: Bool
            switch (myAt[id], theirAt[id]) {
            case (nil, nil): wins = mine[id] == nil
            case (nil, _?): wins = true
            case (_?, nil): wins = false
            case let (a?, b?): wins = b > a
            }
            guard wins else { continue }
            if theirs[id] != nil {
                if mine[id] == nil {
                    seq += 1
                    mine[id] = seq
                }
            } else {
                mine[id] = nil
            }
            if let b = theirAt[id] { myAt[id] = b }
        }
    }

    /// Saved stories not yet read that haven't led an edition yet, in the order they were saved.
    public func carry(from stories: [Story]) -> [Story] {
        stories
            .filter { saved[$0.id] != nil && !led.contains($0.id) && !read.contains($0.id) }
            .sorted { (saved[$0.id] ?? 0) < (saved[$1.id] ?? 0) }
    }

    /// The next edition, `size` stories: the first `top` new ones (the homepage's top stories, when `fresh` is
    /// in the homepage's order), then saved stories, then the other new ones. New stories come from `fresh`, in
    /// the order they're recommended, leaving out any already shown or read, and any published more than
    /// `newFor` before `now`: those fill what's left at the end, in the feed's order, when `older` (an Early,
    /// Late or Daily Edition; not More of Today). `saved` is every saved story in the edition (each has had its
    /// turn), `fresh` the rest, `why` why each story in `list` is there.
    public func nextEdition(all: [Story], fresh: [Story], top: Int = Reader.topStories,
                            size: Int = Reader.editionSize, interests: Interests? = nil,
                            older: Bool = true, now: Date = Date())
        -> (saved: [Story], fresh: [Story], list: [Story], why: [Why]) {
        let unseen: [Story] = fresh.filter {
            !shown.contains($0.id) && !read.contains($0.id) && !finished.contains($0.id) && !opened.contains($0.id)
        }
        let new: [Story] = unseen.filter { !Self.isOld($0, now: now) }
        // A top story swiped past gets one more turn leading; any other story swiped past doesn't come back.
        let lead: [Story] = Array(new.filter { passed[$0.id, default: 0] < Self.topPasses }.prefix(min(top, size)))
        var ids = Set(lead.map(\.id))
        let c: [Story] = Array(carry(from: all).filter { !ids.contains($0.id) }.prefix(size - lead.count))
        ids.formUnion(c.map(\.id))
        let pool: [Story] = new.filter { !ids.contains($0.id) && passed[$0.id] == nil }
        let room: Int = size - lead.count - c.count
        // After the top stories and saved ones: the feed's order, or, once the reader has rated stories, the
        // feed's order and their interests together (onboarding, Dec. 10, 2026).
        var ranked: [String: Why] = [:]
        let rest: [Story]
        if let interests, !interests.isEmpty {
            let picks = interests.pick(pool, count: room)
            rest = picks.map(\.story)
            for p in picks { ranked[p.story.id] = p.why }
        } else {
            rest = Array(pool.prefix(room))
        }
        // Nothing newer left: the older ones, in the feed's order.
        let fill: [Story] = older
            ? Array(unseen.filter { Self.isOld($0, now: now) && !ids.contains($0.id) && passed[$0.id] == nil }
                .prefix(room - rest.count))
            : []
        let list: [Story] = lead + c + rest + fill
        let savedHere: [Story] = list.filter { saved[$0.id] != nil }
        // Each story's place in the feed's order (1 is first).
        var rank: [String: Int] = [:]
        for (i, s) in fresh.enumerated() where rank[s.id] == nil { rank[s.id] = i + 1 }
        let leadIDs = Set(lead.map(\.id)), carried = Set(c.map(\.id)), filled = Set(fill.map(\.id))
        let why: [Why] = list.map { s in
            if leadIDs.contains(s.id) {
                let again: String? = passed[s.id] == nil ? nil : "swiped past before: one more turn"
                return Why(.top, rank: rank[s.id], because: again)
            }
            if carried.contains(s.id) { return Why(.saved) }
            if let w = ranked[s.id] { return w }
            if filled.contains(s.id) { return Why(.older, rank: rank[s.id]) }
            return Why(.feed, rank: rank[s.id])
        }
        return (savedHere, list.filter { saved[$0.id] == nil }, list, why)
    }

    /// Moving on to an edition: its saved stories have had their turn, and its new ones have been shown.
    public mutating func begin(saved leading: [Story], fresh: [Story]) {
        for s in leading {
            led.insert(s.id)
            shown.insert(s.id)
        }
        for s in fresh { shown.insert(s.id) }
    }

    /// A new edition (the Early, Late or Daily): every new story can be shown again, except those the reader
    /// swiped past in the last one. `passing`: false when the new edition takes the place of the reader's
    /// edition in its own time (made from stories fetched before its time, or a new plan): the cards seen in
    /// that one haven't been swiped past yet.
    public mutating func resetShown(passing: Bool = true) {
        shown = []
        guard passing else { return }
        for id in seen where !opened.contains(id) { passed[id, default: 0] += 1 }
        seen = []
    }

    /// An edition replaced in its own time, because it was made from stories fetched before its time (adn.com
    /// answered after the app opened): the saved stories that led it haven't had their turn after all.
    public mutating func undo(led ids: [String]) {
        for id in ids { led.remove(id) }
    }

    /// The Saved Edition or the Clippings Edition: their stories, newest first.
    public func savedEdition(from stories: [Story]) -> [Story] {
        stories.filter { saved[$0.id] != nil }.sorted { (saved[$0.id] ?? 0) > (saved[$1.id] ?? 0) }
    }

    public func clippingsEdition(from stories: [Story]) -> [Story] {
        stories.filter { clipped[$0.id] != nil }.sorted { (clipped[$0.id] ?? 0) > (clipped[$1.id] ?? 0) }
    }
}

/// Why a story is in an edition ("Why this story", the owner, Dec. 6, 2026): the rule that placed it, and its
/// place in the feed. Kept with the edition in our CDP, and shown in feedback notes.
public struct Why: Codable, Hashable, Sendable {
    public enum Rule: String, Codable, Sendable {
        /// One of the homepage's top stories the reader hadn't read.
        case top
        /// A saved story having its turn.
        case saved
        /// The next new story in the feed's order (the editors' homepage order, or the latest stories').
        case feed
        /// One of a list the reader opened: the Saved or Clippings Edition.
        case list
        /// Ranked by the editors' order and the reader's interests together (`Interests.pick`).
        case interest
        /// The slot kept for something outside the reader's usual.
        case outside
        /// Published more than `Reader.newFor` ago, filling the edition: nothing newer was left.
        case older
    }

    public let rule: Rule
    /// The story's place in the feed (1 is first), for `top`, `feed`, `interest`, `outside` and `older`.
    public let rank: Int?
    /// What the reader's ratings said about it: "you rated politics interesting"; for a top story, that the
    /// reader swiped past it before.
    public let because: String?

    public init(_ rule: Rule, rank: Int? = nil, because: String? = nil) {
        self.rule = rule
        self.rank = rank
        self.because = because
    }

    /// For the edition's record: ["rule": "top", "rank": 2].
    public var details: [String: EventValue] {
        var d: [String: EventValue] = ["rule": .text(rule.rawValue)]
        if let r = rank { d["rank"] = .number(Double(r)) }
        if let b = because { d["because"] = .text(b) }
        return d
    }

    /// For feedback notes: "top story 2 on the homepage".
    public var line: String {
        switch rule {
        case .top: return "top story \(rank ?? 0) on the homepage, not read yet" + (because.map { "; \($0)" } ?? "")
        case .saved: return "saved, having its turn"
        case .feed: return rank.map { "next in the feed's order (number \($0))" } ?? "next in the feed's order"
        case .list: return "in the list the reader opened"
        case .interest:
            let n: String = rank.map { " (number \($0) in the feed)" } ?? ""
            return (because.map { "ranked up: \($0)" } ?? "the feed's order, with the reader's interests") + n
        case .outside:
            return (because ?? "something outside the reader's usual") + (rank.map { " (number \($0) in the feed)" } ?? "")
        case .older:
            return "more than three days old, filling the edition: nothing newer left to show"
                + (rank.map { " (number \($0) in the feed)" } ?? "")
        }
    }
}
