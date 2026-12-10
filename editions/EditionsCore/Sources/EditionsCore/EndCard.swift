import Foundation

// The end card's surprise (the owner, Dec. 10, 2026: "Let's use the end card which is empty now, to gamify
// engagement ... We can delight them with a surprise at the end each time"; docs/adn-app/end-card.md). Under
// "You're caught up.", one surprise, different each time; under it, when the next edition comes and the weather.
// Everything here is worked out on the phone, from what it records of the reader's reading.

/// What the reader read each day, on this phone: the end card's numbers and streak.
public struct ReadingDays: Codable, Hashable, Sendable {
    public struct Day: Codable, Hashable, Sendable {
        /// Words read (the share of each story's text read, `Reading.read`, times its words).
        public var words: Int = 0
        /// Time with a story's text on screen.
        public var seconds: Double = 0
        /// Stories that came to count as read (two-thirds) that day.
        public var stories: Int = 0
        /// The parts of Alaska those stories were about (`StoryTraits.Place` raw values), first read first.
        public var places: [String] = []
        /// Editions read to their end card.
        public var finished: Int = 0

        public init() {}
    }

    /// Days kept: a year and a month.
    public static let keptDays = 400

    /// Day number (`dayNumber`) to that day's reading.
    public private(set) var days: [Int: Day] = [:]
    /// Words and seconds already counted for each story (a story read over several visits, or days, counts once).
    public private(set) var creditedWords: [String: Int] = [:]
    public private(set) var creditedSeconds: [String: Double] = [:]
    /// Words read before the days kept (for the running total).
    public private(set) var olderWords: Int = 0

    public init() {}

    /// The date's day on the phone's calendar, as a count of days (the same for every time in that day).
    public static func dayNumber(_ date: Date, calendar: Calendar) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let noon = utc.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: 12)) ?? date
        return Int((noon.timeIntervalSince1970 / 86400).rounded(.down))
    }

    public func day(_ n: Int) -> Day { days[n] ?? Day() }

    /// A story's reading so far (`wordsRead` of its words, `seconds` with it on screen, all visits together):
    /// what's new since it was last counted goes to day `n`.
    public mutating func credit(story: String, wordsRead: Int, seconds: Double, on n: Int) {
        let newWords: Int = max(0, wordsRead - (creditedWords[story] ?? 0))
        let newSeconds: Double = max(0, seconds - (creditedSeconds[story] ?? 0))
        guard newWords > 0 || newSeconds > 0 else { return }
        creditedWords[story] = max(creditedWords[story] ?? 0, wordsRead)
        creditedSeconds[story] = max(creditedSeconds[story] ?? 0, seconds)
        var d = day(n)
        d.words += newWords
        d.seconds += newSeconds
        days[n] = d
        trim(today: n)
    }

    /// A story came to count as read on day `n`; `place` is the part of Alaska it's about.
    public mutating func storyRead(place: StoryTraits.Place?, on n: Int) {
        var d = day(n)
        d.stories += 1
        if let p = place?.rawValue, !d.places.contains(p) { d.places.append(p) }
        days[n] = d
        trim(today: n)
    }

    /// The reader reached an edition's end card on day `n`.
    public mutating func editionFinished(on n: Int) {
        var d = day(n)
        d.finished += 1
        days[n] = d
        trim(today: n)
    }

    /// Forgets what's counted for stories no longer on the phone.
    public mutating func keep(stories: Set<String>) {
        creditedWords = creditedWords.filter { stories.contains($0.key) }
        creditedSeconds = creditedSeconds.filter { stories.contains($0.key) }
    }

    private mutating func trim(today: Int) {
        let old = days.keys.filter { $0 <= today - Self.keptDays }
        guard !old.isEmpty else { return }
        for k in old {
            olderWords += days[k]?.words ?? 0
            days[k] = nil
        }
    }

    /// A day counts toward the streak when the reader read a story (two-thirds of it) or an edition to its end.
    public func counts(_ n: Int) -> Bool {
        let d = day(n)
        return d.stories > 0 || d.finished > 0
    }

    /// Days read in a row, to today (or to yesterday, until today counts). Forgiving: a single missed day doesn't
    /// break it, once a week (the owner: streaks, without scolding; docs/adn-app/end-card.md).
    public func streak(today: Int) -> Int {
        var d: Int = counts(today) ? today : today - 1
        guard counts(d) else { return 0 }
        var n = 0
        var forgiven: Int? = nil
        let stop: Int = today - Self.keptDays
        while d > stop {
            if counts(d) {
                n += 1
                d -= 1
            } else if counts(d - 1), forgiven.map({ $0 - d >= 7 }) ?? true {
                forgiven = d
                d -= 1
            } else {
                break
            }
        }
        return n
    }

    /// Words read in all.
    public var totalWords: Int { olderWords + days.values.reduce(0) { $0 + $1.words } }

    /// Streak lengths worth a word on the end card.
    public static let streakMilestones: Set<Int> = [3, 7, 14, 30, 50, 100, 200, 365]
    /// Running totals of words worth a word on the end card.
    public static let wordMilestones: [Int] = [10_000, 25_000, 50_000, 100_000, 250_000, 500_000, 1_000_000]

    /// The total of words the reader passed today, if they passed one.
    public func wordMilestone(today: Int) -> Int? {
        let total: Int = totalWords
        let before: Int = total - day(today).words
        return Self.wordMilestones.last { before < $0 && total >= $0 }
    }

    /// Today counts and brought the streak to a milestone.
    public func streakMilestone(today: Int) -> Bool {
        counts(today) && Self.streakMilestones.contains(streak(today: today))
    }
}

/// The surprises the end card can show (docs/adn-app/end-card.md, the first batch). Games, puzzles and quizzes
/// wait for version 2, and badges for a reader recognition system (the owner, Dec. 10, 2026).
public enum EndSurprise: String, Codable, Sendable, CaseIterable {
    /// Words read today, with a feel for the size (1).
    case wordsRead = "words_read"
    /// Days read in a row (4).
    case streak
    /// The parts of Alaska read about today (11).
    case places
    /// One of the edition's reporters, with headshot and bio (19).
    case reporter
    /// About the photo behind the card, as a postcard to send a friend (22, 51, 24).
    case postcard
    /// "How was today's edition?" (57).
    case rateEdition = "rate_edition"
    /// Stories saved for later, waiting (30).
    case saved
    /// Today's daylight, and how it changed since yesterday (32): there every day, for a reader new to the app.
    case daylight
}

/// What the end card knows today, to pick its surprise.
public struct EndCardFacts: Hashable, Sendable {
    public var wordsToday: Int = 0
    public var secondsToday: Double = 0
    public var storiesToday: Int = 0
    public var placesToday: [StoryTraits.Place] = []
    public var streak: Int = 0
    public var streakMilestone = false
    public var wordMilestone: Int? = nil
    /// One of the edition's stories has a staff reporter with a headshot and bio.
    public var reporter = false
    /// The card has a photo behind it (scenery).
    public var postcard = false
    /// The reader already answered "How was today's edition?" for this edition.
    public var rated = false
    public var saved: Int = 0
    /// The daylight can be shown (the town is known).
    public var daylight = false

    public init() {}

    /// The places worth naming: parts of Alaska, not "Alaska" or "Outside".
    public var namedPlaces: [StoryTraits.Place] {
        placesToday.filter { $0 != .statewide && $0 != .outside }
    }
}

public enum EndCardPick {
    /// Words read today before the count is worth showing.
    public static let wordsWorthShowing = 300

    /// The surprises this reader has earned or can use today.
    public static func candidates(_ f: EndCardFacts) -> [EndSurprise] {
        var c: [EndSurprise] = []
        if f.wordsToday >= wordsWorthShowing { c.append(.wordsRead) }
        if f.streak >= 2 { c.append(.streak) }
        if f.namedPlaces.count >= 2 { c.append(.places) }
        if f.reporter { c.append(.reporter) }
        if f.postcard { c.append(.postcard) }
        if !f.rated && f.storiesToday > 0 { c.append(.rateEdition) }
        if f.saved > 0 { c.append(.saved) }
        if f.daylight { c.append(.daylight) }
        return c
    }

    /// The surprise for this end card: one earned today first (a streak or words milestone), otherwise one of the
    /// candidates at random, not the one shown last time. `holdOut` of the time, none: the plain card, to
    /// measure the surprises against. `seed` makes the pick the same each time this edition's end card shows.
    public static func pick(_ f: EndCardFacts, last: EndSurprise?, seed: UInt64,
                            holdOut: Double = 0) -> (surprise: EndSurprise?, candidates: [EndSurprise], heldOut: Bool) {
        let all: [EndSurprise] = candidates(f)
        var rng = SplitMix(seed)
        if holdOut > 0 && rng.unit() < holdOut { return (nil, all, true) }
        if f.streakMilestone && all.contains(.streak) { return (.streak, all, false) }
        if f.wordMilestone != nil && all.contains(.wordsRead) { return (.wordsRead, all, false) }
        let fresh: [EndSurprise] = all.count > 1 ? all.filter { $0 != last } : all
        guard !fresh.isEmpty else { return (nil, all, false) }
        let i = Int(rng.unit() * Double(fresh.count))
        return (fresh[min(i, fresh.count - 1)], all, false)
    }

    /// A seed from text (an edition's id): FNV-1a.
    public static func seed(_ s: String) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in s.utf8 {
            h ^= UInt64(b)
            h = h &* 0x0000_0100_0000_01b3
        }
        return h
    }

    struct SplitMix {
        var state: UInt64
        init(_ seed: UInt64) { state = seed }
        mutating func next() -> UInt64 {
            state = state &+ 0x9e37_79b9_7f4a_7c15
            var z = state
            z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
            z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
            return z ^ (z >> 31)
        }
        mutating func unit() -> Double { Double(next() >> 11) / Double(UInt64(1) << 53) }
    }
}

/// The end card's words.
public enum EndCardText {
    /// Words in a page of a paperback.
    public static let wordsPerPage = 275

    /// "3,240 words today"
    public static func words(_ n: Int) -> String { "\(grouped(n)) words today" }

    /// "About 12 pages of a paperback, in 14 minutes." Nil for less than two pages.
    public static func wordsLine(words: Int, seconds: Double) -> String? {
        let pages = Int((Double(words) / Double(wordsPerPage)).rounded())
        guard pages >= 2 else { return nil }
        let minutes = Int((seconds / 60).rounded())
        let time: String = minutes >= 2 ? ", in \(minutes) minutes" : ""
        return "About \(pages) pages of a paperback\(time)."
    }

    /// "You passed 100,000 words read in Editions."
    public static func milestoneLine(_ total: Int) -> String {
        "You passed \(grouped(total)) words read in Editions."
    }

    /// "5 days in a row"
    public static func streak(_ n: Int) -> String { "\(n) days in a row" }

    /// A line under the streak.
    public static func streakLine(_ n: Int, milestone: Bool) -> String {
        if milestone {
            switch n {
            case 7: return "A full week with the Daily News."
            case 30: return "A month of days with the Daily News."
            case 365: return "A year of days with the Daily News."
            default: return "That’s a milestone. Thanks for reading."
            }
        }
        return "You’ve kept up with Alaska’s news \(n) days running."
    }

    /// "You read about Anchorage, the Mat-Su and rural Alaska today."
    public static func places(_ p: [StoryTraits.Place]) -> String {
        "You read about \(list(p.map(\.label))) today."
    }

    /// A line under the places.
    public static func placesLine(_ count: Int) -> String {
        count >= 4 ? "That’s a lot of Alaska for one day." : "A little more of Alaska, known a little better."
    }

    /// "3 stories saved for later"
    public static func saved(_ n: Int) -> String {
        n == 1 ? "1 story saved for later" : "\(n) stories saved for later"
    }

    /// "Postcard 12 of 31"
    public static func postcard(_ n: Int, of total: Int) -> String {
        total > 0 ? "Postcard \(min(n, total)) of \(total)" : "Today’s postcard"
    }

    /// "Anchorage, the Mat-Su and rural Alaska"
    public static func list(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return items[0] + " and " + items[1]
        default: return items.dropLast().joined(separator: ", ") + " and " + items[items.count - 1]
        }
    }

    /// "3,240"
    public static func grouped(_ n: Int) -> String {
        let s = String(abs(n))
        var out = ""
        for (i, ch) in s.reversed().enumerated() {
            if i > 0 && i % 3 == 0 { out.append(",") }
            out.append(ch)
        }
        return (n < 0 ? "-" : "") + String(out.reversed())
    }

    /// The first sentence of a bio (or the whole of a short one).
    public static func firstSentence(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let r = t.range(of: ". ") else { return t }
        return String(t[..<r.lowerBound]) + "."
    }
}
