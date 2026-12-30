import Foundation

/// When the reader's editions come (`docs/adn-app/edition-engine.md`): two a day, the **Early Edition** at a time
/// they pick between 7 and 11 a.m. and the **Late Edition** between 3 and 7 p.m., 8 stories each; or one **Daily
/// Edition** of 16, in the morning or the afternoon. Each can come with a reminder when it's ready (the owner,
/// Dec. 6, 2026: "reminders for when the early and late editions are ready. With adjustments available by the
/// user for exact timing").
///
/// An edition stays on screen until the next one's time: the set the reader can get through. Times are minutes
/// after midnight, on the phone's clock.
public struct EditionSchedule: Codable, Hashable, Sendable {
    public enum Plan: String, Codable, Sendable, CaseIterable {
        /// The Early and Late editions.
        case two
        /// One Daily Edition.
        case daily
    }

    public enum Edition: String, Codable, Sendable, CaseIterable {
        case early, late, daily

        public var title: String {
            switch self {
            case .early: return "Early Edition"
            case .late: return "Late Edition"
            case .daily: return "Daily Edition"
            }
        }

        /// How many stories it has.
        public var size: Int { self == .daily ? 2 * Reader.editionSize : Reader.editionSize }

        /// The times a reader can choose from, in minutes after midnight.
        public var hours: [ClosedRange<Int>] {
            switch self {
            case .early: return [EditionSchedule.morning]
            case .late: return [EditionSchedule.afternoon]
            case .daily: return [EditionSchedule.morning, EditionSchedule.afternoon]
            }
        }
    }

    /// 7 to 11 a.m., and 3 to 7 p.m.
    public static let morning: ClosedRange<Int> = (7 * 60)...(11 * 60)
    public static let afternoon: ClosedRange<Int> = (15 * 60)...(19 * 60)

    public var plan: Plan
    public var early: Int
    public var late: Int
    public var daily: Int
    /// The editions that come with a reminder when they're ready (the phone must also allow it).
    public var reminders: Set<Edition>

    /// To start with: two editions, at 7 a.m. and 5 p.m., each with a reminder.
    public init(plan: Plan = .two, early: Int = 7 * 60, late: Int = 17 * 60, daily: Int = 7 * 60,
                reminders: Set<Edition> = Set(Edition.allCases)) {
        self.plan = plan
        self.early = early
        self.late = late
        self.daily = daily
        self.reminders = reminders
        clamp()
    }

    /// The editions of the plan, in the day's order, each with its time.
    public var editions: [(edition: Edition, at: Int)] {
        switch plan {
        case .two: return [(.early, early), (.late, late)]
        case .daily: return [(.daily, daily)]
        }
    }

    public func time(of edition: Edition) -> Int {
        switch edition {
        case .early: return early
        case .late: return late
        case .daily: return daily
        }
    }

    /// Sets an edition's time, kept within its hours.
    public mutating func set(_ edition: Edition, to minutes: Int) {
        switch edition {
        case .early: early = minutes
        case .late: late = minutes
        case .daily: daily = minutes
        }
        clamp()
    }

    /// The editions of the plan that come with a reminder.
    public var reminded: [(edition: Edition, at: Int)] {
        editions.filter { reminders.contains($0.edition) }
    }

    /// One edition, from when it's due.
    public struct Slot: Codable, Hashable, Sendable {
        public var edition: Edition
        public var start: Date

        public init(edition: Edition, start: Date) {
            self.edition = edition
            self.start = start
        }
    }

    /// The edition due at `date`: the last to start at or before it (yesterday's last before today's first).
    public func slot(at date: Date, calendar: Calendar = .current) -> Slot {
        let today: Date = calendar.startOfDay(for: date)
        for back in 0...2 {
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
            for (edition, at) in editions.reversed() {
                if let start = Self.start(at, on: day, calendar: calendar), start <= date {
                    return Slot(edition: edition, start: start)
                }
            }
        }
        return Slot(edition: editions[0].edition, start: today)
    }

    /// The next edition to start after `date`.
    public func next(after date: Date, calendar: Calendar = .current) -> Slot {
        let today: Date = calendar.startOfDay(for: date)
        for ahead in 0...2 {
            guard let day = calendar.date(byAdding: .day, value: ahead, to: today) else { continue }
            for (edition, at) in editions {
                if let start = Self.start(at, on: day, calendar: calendar), start > date {
                    return Slot(edition: edition, start: start)
                }
            }
        }
        return Slot(edition: editions[0].edition, start: date)
    }

    /// How long an edition made ready while the app was in the background is shown as it is when the reader opens it:
    /// after that, adn.com's newer stories are looked for first (the owner, Dec. 29, 2026).
    public static let readyFor: TimeInterval = 2 * 3600

    /// Whether the edition for `slot` is made again from new stories before the reader sees it: its own were fetched
    /// (`fetched`; nil: never) before its time, or it was made ready in the background more than `readyFor` ago and
    /// hasn't been on screen (`unopened`). One the reader has opened stays.
    public static func needsNewStories(_ slot: Slot, fetched: Date?, unopened: Bool, now: Date) -> Bool {
        guard let fetched, fetched >= slot.start else { return true }
        return unopened && now.timeIntervalSince(fetched) > readyFor
    }

    /// When iOS is asked to wake the app to make an edition ready: at the next one's time, or, if the one due now isn't
    /// ready (there was no connection), in a quarter of an hour, or at the next one's time if that's sooner.
    public func wake(after now: Date, ready: Bool, calendar: Calendar = .current) -> Date {
        let next: Date = self.next(after: now, calendar: calendar).start
        return ready ? next : min(next, now.addingTimeInterval(15 * 60))
    }

    /// `minutes` after midnight on `day`, on the clock (an hour that a clock change skips comes out as the
    /// next one that exists).
    static func start(_ minutes: Int, on day: Date, calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
    }

    /// "7:00 a.m.", "5:30 p.m."
    public static func clock(_ minutes: Int) -> String {
        let h: Int = minutes / 60, m: Int = minutes % 60
        let h12: Int = h % 12 == 0 ? 12 : h % 12
        return "\(h12):" + (m < 10 ? "0\(m)" : "\(m)") + (h < 12 ? " a.m." : " p.m.")
    }

    /// Each time within its edition's hours (the nearest end of them when it's outside).
    mutating func clamp() {
        early = Self.within(early, Edition.early.hours)
        late = Self.within(late, Edition.late.hours)
        daily = Self.within(daily, Edition.daily.hours)
    }

    static func within(_ minutes: Int, _ ranges: [ClosedRange<Int>]) -> Int {
        if ranges.contains(where: { $0.contains(minutes) }) { return minutes }
        let ends: [Int] = ranges.flatMap { [$0.lowerBound, $0.upperBound] }
        return ends.min { abs($0 - minutes) < abs($1 - minutes) } ?? minutes
    }

    private enum CodingKeys: String, CodingKey { case plan, early, late, daily, reminders }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let start = EditionSchedule()
        self.init(plan: (try? c.decodeIfPresent(Plan.self, forKey: .plan)) ?? start.plan,
                  early: (try? c.decodeIfPresent(Int.self, forKey: .early)) ?? start.early,
                  late: (try? c.decodeIfPresent(Int.self, forKey: .late)) ?? start.late,
                  daily: (try? c.decodeIfPresent(Int.self, forKey: .daily)) ?? start.daily,
                  reminders: (try? c.decodeIfPresent(Set<Edition>.self, forKey: .reminders)) ?? start.reminders)
    }
}
