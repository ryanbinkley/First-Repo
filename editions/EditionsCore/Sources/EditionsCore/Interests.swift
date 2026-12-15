import Foundation

// The onboarding engine (the owner, Dec. 10, 2026; `docs/adn-app/edition-engine.md`, Onboarding): a new reader
// rates 8 recent stories, "How interesting is this?", and their editions are ranked by what they said from the
// first one on. For two weeks the same question sits at the end of stories, less often as the app learns.

/// What a story is about, for a reader's interests: its topic, from adn.com's section in its address; its place
/// in Alaska, from that section or the places it names first; and whether it's a wire story. adn.com's feeds
/// carry no topic tags, so this is what the phone can tell by itself, with the other sections a story is
/// published to where the story service has said (`Story.sections`): one filed under plain Alaska news (or a
/// place) takes its topic from them, and one with no place in its address its place.
public struct StoryTraits: Codable, Hashable, Sendable {
    public enum Topic: String, Codable, Sendable, CaseIterable {
        case politics, outdoors, sports, business, opinion
        case nationWorld = "nation_world"
        case arts, advice, life, crime, education, news

        /// As in "you find … interesting".
        public var label: String {
            switch self {
            case .politics: return "politics"
            case .outdoors: return "the outdoors"
            case .sports: return "sports"
            case .business: return "business"
            case .opinion: return "opinion"
            case .nationWorld: return "national and world news"
            case .arts: return "arts and food"
            case .advice: return "advice columns"
            case .life: return "Alaska life"
            case .crime: return "crime and courts"
            case .education: return "education"
            case .news: return "Alaska news"
            }
        }
    }

    public enum Place: String, Codable, Sendable, CaseIterable {
        case anchorage
        case matSu = "mat_su"
        case kenai, interior, southeast, rural, statewide, outside

        public var label: String {
            switch self {
            case .anchorage: return "Anchorage"
            case .matSu: return "the Mat-Su"
            case .kenai: return "the Kenai Peninsula"
            case .interior: return "Fairbanks and the Interior"
            case .southeast: return "Southeast"
            case .rural: return "rural Alaska"
            case .statewide: return "Alaska"
            case .outside: return "Outside"
            }
        }

        /// A part of Alaska other than Anchorage.
        public var isAwayFromAnchorage: Bool { [.matSu, .kenai, .interior, .southeast, .rural].contains(self) }
    }

    public var topic: Topic
    public var place: Place
    public var wire: Bool

    public init(topic: Topic, place: Place, wire: Bool = false) {
        self.topic = topic
        self.place = place
        self.wire = wire
    }

    public init(_ story: Story) {
        let (section, sub) = ADNFeed.sections(story.link)
        let wire: Bool = section == "nation-world" || Pattern.wire.firstMatch(story.byline) != nil
        let others: [(String, String)] = story.sections.map(Self.split)
        var topic: Topic = Self.topic(section: section, sub: sub)
        if topic == .news, let t = others.lazy.map({ Self.topic(section: $0.0, sub: $0.1) }).first(where: { $0 != .news }) {
            topic = t
        }
        let place: Place = Self.place(story, section: section, sub: sub, topic: topic, wire: wire, others: others)
        self.init(topic: topic, place: place, wire: wire)
    }

    /// A section's path ("/alaska-news/education") as section and subsection.
    static func split(_ path: String) -> (String, String) {
        let parts: [String] = path.split(separator: "/").map(String.init)
        return (parts.first ?? "", parts.count > 1 ? parts[1] : "")
    }

    static func topic(section: String, sub: String) -> Topic {
        switch section {
        case "opinions": return .opinion
        case "politics": return .politics
        case "sports": return .sports
        case "outdoors-adventure": return sub == "iditarod" ? .sports : .outdoors
        case "business-economy": return .business
        case "nation-world": return .nationWorld
        case "arts", "food", "entertainment": return .arts
        case "alaska-life":
            if sub == "advice" { return .advice }
            return sub.contains("food") ? .arts : .life
        case "alaska-news":
            switch sub {
            case "crime-courts": return .crime
            case "education": return .education
            case "wildlife", "environment", "science", "weather": return .outdoors
            case "politics": return .politics
            default: return .news
            }
        default: return .news
        }
    }

    /// adn.com's place subsections, where a story's address has one.
    static let placeSections: [String: Place] = [
        "anchorage": .anchorage, "mat-su": .matSu, "kenai": .kenai, "kenai-peninsula": .kenai,
        "fairbanks": .interior, "interior": .interior, "juneau": .southeast, "southeast": .southeast,
        "rural-alaska": .rural, "bristol-bay": .rural,
    ]

    /// Places a story names, by part of Alaska.
    static let placeNames: [(Place, [String])] = [
        (.anchorage, ["anchorage", "eagle river", "chugiak", "girdwood", "jber", "midtown", "spenard", "muldoon"]),
        (.matSu, ["wasilla", "palmer", "mat-su", "matanuska", "big lake", "houston", "talkeetna", "willow", "sutton"]),
        (.kenai, ["kenai", "soldotna", "homer", "seward", "kasilof", "ninilchik", "nikiski", "sterling", "kachemak"]),
        (.interior, ["fairbanks", "north pole", "delta junction", "tok", "nenana", "healy", "fort wainwright",
                     "eielson"]),
        (.southeast, ["juneau", "ketchikan", "sitka", "petersburg", "wrangell", "haines", "skagway", "hoonah",
                      "prince of wales", "metlakatla", "yakutat"]),
        (.rural, ["bethel", "nome", "kotzebue", "utqiagvik", "utqiaġvik", "dillingham", "bristol bay", "kodiak",
                  "unalaska", "dutch harbor", "aleutian", "north slope", "kuskokwim", "yukon-kuskokwim",
                  "prudhoe bay", "deadhorse", "galena", "mcgrath", "unalakleet", "king cove", "sand point"]),
    ]

    /// Wire stories are Outside; politics and opinion are about Alaska as a whole (Juneau is where the
    /// Legislature sits, not what the story is about), unless adn.com files them under a place, in the address or
    /// another section it publishes them to. Otherwise the place the headline, summary and first two paragraphs
    /// name most, Alaska as a whole if none or a tie.
    static func place(_ story: Story, section: String, sub: String, topic: Topic, wire: Bool,
                      others: [(String, String)] = []) -> Place {
        if wire { return .outside }
        if let p = placeSections[sub] { return p }
        if let p = others.lazy.compactMap({ placeSections[$0.1] }).first { return p }
        if topic == .politics || topic == .opinion { return .statewide }
        let text: String = ([story.title, story.dek] + story.paras.prefix(2).map { $0.map(\.text).joined() })
            .joined(separator: " ").lowercased()
        var hits: [Place: Int] = [:]
        for (place, names) in placeNames {
            let n: Int = names.reduce(0) { $0 + Self.count($1, in: text) }
            if n > 0 { hits[place] = n }
        }
        guard let most = hits.values.max() else { return .statewide }
        let top: [Place] = hits.filter { $0.value == most }.map(\.key)
        return top.count == 1 ? top[0] : .statewide
    }

    static func count(_ name: String, in text: String) -> Int {
        var n = 0
        var range: Range<String.Index>? = text.startIndex..<text.endIndex
        while let r = range, let hit = text.range(of: name, range: r) {
            let before: Character? = hit.lowerBound > text.startIndex ? text[text.index(before: hit.lowerBound)] : nil
            let after: Character? = hit.upperBound < text.endIndex ? text[hit.upperBound] : nil
            if !(before?.isLetter ?? false) && !(after?.isLetter ?? false) { n += 1 }
            range = hit.upperBound..<text.endIndex
        }
        return n
    }
}

/// "How interesting is this?" (the owner's words, Dec. 10, 2026): up, meh or down.
public enum Rating: String, Codable, Sendable, CaseIterable {
    case up, meh, down

    public var value: Double {
        switch self {
        case .up: return 1
        case .meh: return 0
        case .down: return -1
        }
    }

    /// The button's words.
    public var label: String {
        switch self {
        case .up: return "Very"
        case .meh: return "Somewhat"
        case .down: return "Not really"
        }
    }
}

/// What a reader said interests them: each story they rated, with what it was about. Scores per topic and per
/// place come from the ratings, shrunk toward zero while there are few (one "up" is 0.5; three are 0.75).
public struct Interests: Codable, Hashable, Sendable {
    public struct Entry: Codable, Hashable, Sendable {
        public var story: String
        public var traits: StoryTraits
        public var rating: Rating
        public var at: Date
        /// "onboarding" (the first launch) or "story_end" (the question at the end of a story).
        public var source: String
    }

    public private(set) var ratings: [Entry] = []

    /// How much a story's place counts beside its topic.
    public static let placeWeight = 0.5

    public init() {}

    public var isEmpty: Bool { ratings.isEmpty }

    public func rating(for story: String) -> Rating? { ratings.last { $0.story == story }?.rating }

    /// Rates a story; rating it again replaces the first rating.
    public mutating func rate(_ story: Story, _ rating: Rating, at: Date = Date(), source: String) {
        ratings.removeAll { $0.story == story.id }
        ratings.append(Entry(story: story.id, traits: StoryTraits(story), rating: rating, at: at, source: source))
    }

    public func count(_ topic: StoryTraits.Topic) -> Int { ratings.filter { $0.traits.topic == topic }.count }

    public func score(_ topic: StoryTraits.Topic) -> Double {
        Self.shrunk(ratings.filter { $0.traits.topic == topic })
    }

    public func score(_ place: StoryTraits.Place) -> Double {
        Self.shrunk(ratings.filter { $0.traits.place == place })
    }

    static func shrunk(_ entries: [Entry]) -> Double {
        guard !entries.isEmpty else { return 0 }
        return entries.reduce(0) { $0 + $1.rating.value } / Double(entries.count + 1)
    }

    /// How much the reader should like a story like this, from about -1.5 to 1.5. A story about Alaska as a
    /// whole says nothing about place: nearly every story is one.
    public func interest(_ t: StoryTraits) -> Double {
        score(t.topic) + (t.place == .statewide ? 0 : Self.placeWeight * score(t.place))
    }

    /// What the ratings say about the story, for "Why this story": "you rated politics, the Mat-Su interesting".
    public func because(_ t: StoryTraits) -> String? {
        var liked: [String] = []
        if score(t.topic) > 0.2 { liked.append(t.topic.label) }
        if t.place != .statewide, score(t.place) > 0.2 { liked.append(t.place.label) }
        return liked.isEmpty ? nil : "you rated " + liked.joined(separator: " and ") + " interesting"
    }

    /// How much the reader's interests count beside the editors' order (which runs from 1, first, to 0, last):
    /// enough that one "up" (0.5) puts a story ahead of every story the reader hasn't said anything about, so
    /// the slots go to what they rated up, with the editors' order breaking ties (the owner, Dec. 10, 2026).
    public static let weight = 2.0

    /// The stories after an edition's top stories and saved ones: `count` of `pool` (in the editors' order),
    /// ranked by the editors' order and the reader's interests together, the last kept for something outside
    /// their usual (a topic they haven't rated up, nor down), so the mix keeps learning and doesn't narrow
    /// (`edition-engine.md`). Each with why it's there.
    public func pick(_ pool: [Story], count: Int) -> [(story: Story, why: Why)] {
        guard count > 0, !pool.isEmpty else { return [] }
        let n = Double(max(pool.count - 1, 1))
        var scored: [(story: Story, rank: Int, traits: StoryTraits, total: Double)] = pool.enumerated().map { i, s in
            let t = StoryTraits(s)
            return (s, i + 1, t, (1 - Double(i) / n) + Self.weight * interest(t))
        }
        scored.sort { $0.total != $1.total ? $0.total > $1.total : $0.rank < $1.rank }
        let usual: Int = count >= 3 ? count - 1 : count
        let chosen = Array(scored.prefix(usual))
        var out: [(story: Story, why: Why)] = chosen.map { c in
            (c.story, Why(.interest, rank: c.rank, because: because(c.traits)))
        }
        if usual < count {
            let taken = Set(chosen.map(\.story.id))
            let rest = scored.filter { !taken.contains($0.story.id) }
            // The editors' first story of a topic the reader hasn't rated up nor down; else the next as ranked.
            if let o = rest.sorted(by: { $0.rank < $1.rank }).first(where: { abs(score($0.traits.topic)) <= 0.2 }) {
                out.append((o.story, Why(.outside, rank: o.rank,
                                         because: "something outside the reader's usual: \(o.traits.topic.label)")))
            } else if let o = rest.first {
                out.append((o.story, Why(.interest, rank: o.rank, because: because(o.traits))))
            }
        }
        return out
    }
}

/// The first launch's stories to rate: 8 recent ones, each from a kind of story readers differ on, the five that
/// tell the most first (the owner chose 8 spread across sections, Dec. 10, 2026). Big Anchorage news isn't
/// among them: the homepage's top stories lead every edition anyway, and nearly everyone reads them.
public enum OnboardingSample {
    public static let size = 8
    /// Stories from the last this many days.
    public static let days = 4.0

    /// Half the readers get arts and food in the last slot, half an advice column ("Some people love these.
    /// We'll find out at onboarding," the owner, Dec. 6), so both are learned across readers.
    public enum Variant: String, Codable, Sendable, CaseIterable {
        case a, b

        /// From the phone's install ID, so a reader always gets the same one.
        public static func of(_ id: String) -> Variant {
            let sum: Int = id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            return sum % 2 == 0 ? .a : .b
        }
    }

    public enum Slot: String, Codable, Sendable, CaseIterable {
        case politics, outdoors, sports
        case awayFromAnchorage = "away_from_anchorage"
        case opinion, business
        case nationWorld = "nation_world"
        case artsOrAdvice = "arts_or_advice"
    }

    public static func fits(_ t: StoryTraits, _ slot: Slot, _ variant: Variant) -> Bool {
        switch slot {
        case .politics: return t.topic == .politics
        case .outdoors: return t.topic == .outdoors
        case .sports: return t.topic == .sports
        case .awayFromAnchorage: return t.place.isAwayFromAnchorage && t.topic != .opinion
        case .opinion: return t.topic == .opinion
        case .business: return t.topic == .business
        case .nationWorld: return t.topic == .nationWorld || t.place == .outside
        case .artsOrAdvice: return variant == .a ? [.arts, .life].contains(t.topic) : t.topic == .advice
        }
    }

    /// The stories to rate, from `stories` in the order they're recommended (the homepage's, then the latest):
    /// with a photo, from the last `days`, not a story of crime or tragedy (`quiet`: an odd thing to ask "how
    /// interesting" about), the first `skip` (the homepage's top stories) left out. A slot nothing fits is filled
    /// with a kind of story not yet in the sample (the last slot falls back to the other variant's first).
    public static func pick(from stories: [Story], variant: Variant, now: Date = Date(), skip: Int = 0)
        -> [(story: Story, slot: Slot?)] {
        let fresh: [Story] = stories.dropFirst(skip).filter { s in
            !s.imgs.isEmpty && !s.isQuiet && (s.published.map { now.timeIntervalSince($0) < days * 86400 } ?? true)
        }
        var seen = Set<String>()
        let pool: [(Story, StoryTraits)] = fresh.compactMap { s in
            guard seen.insert(s.id).inserted else { return nil }
            return (s, StoryTraits(s))
        }
        var taken = Set<String>()
        var picks: [(story: Story, slot: Slot?)] = []
        var missing: [Slot] = []
        for slot in Slot.allCases {
            var hit = pool.first { !taken.contains($0.0.id) && fits($0.1, slot, variant) }
            if hit == nil, slot == .artsOrAdvice {
                let other: Variant = variant == .a ? .b : .a
                hit = pool.first { !taken.contains($0.0.id) && fits($0.1, slot, other) }
            }
            if let h = hit {
                taken.insert(h.0.id)
                picks.append((h.0, slot))
            } else {
                missing.append(slot)
            }
        }
        // Stand-ins: kinds of story not yet in the sample, in the feed's order.
        for _ in missing {
            let topics = Set(picks.map { StoryTraits($0.story).topic })
            guard let h = pool.first(where: { !taken.contains($0.0.id) && !topics.contains($0.1.topic) })
                ?? pool.first(where: { !taken.contains($0.0.id) }) else { break }
            taken.insert(h.0.id)
            picks.append((h.0, nil))
        }
        return Array(picks.prefix(size))
    }
}

/// Where a reader is with onboarding: which version they got, when they finished the first launch's ratings, and
/// every rating since.
public struct Onboarding: Codable, Hashable, Sendable {
    /// Kept with the reader's events (`readers.onboarding_version`), so versions can be compared.
    public static let version = "1"
    /// For two weeks after the first launch, stories end with the same question (`edition-engine.md`).
    public static let periodDays = 14.0
    /// It's asked about a story whose topic has fewer ratings than this: the app asks less as it learns.
    public static let enoughPerTopic = 3

    public var variant: OnboardingSample.Variant
    public var finishedAt: Date?
    public var interests = Interests()

    public init(variant: OnboardingSample.Variant) {
        self.variant = variant
    }

    public var label: String { Self.version + variant.rawValue }
    public var isFinished: Bool { finishedAt != nil }

    /// Whether this story ends with the question: during the two weeks, for a story already rated (to see or
    /// change it) or one whose topic the app doesn't know enough about yet.
    public func asksAtEnd(of story: Story, now: Date = Date()) -> Bool {
        guard let f = finishedAt, now.timeIntervalSince(f) < Self.periodDays * 86400 else { return false }
        if interests.rating(for: story.id) != nil { return true }
        return interests.count(StoryTraits(story).topic) < Self.enoughPerTopic
    }
}
