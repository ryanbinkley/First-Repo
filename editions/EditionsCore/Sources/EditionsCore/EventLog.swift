import Foundation

/// A value in an event's details: text, a number, yes or no, or a list of text.
public enum EventValue: Codable, Hashable, Sendable {
    case text(String)
    case number(Double)
    case flag(Bool)
    case list([String])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let b = try? c.decode(Bool.self) {
            self = .flag(b)
        } else if let n = try? c.decode(Double.self) {
            self = .number(n)
        } else if let s = try? c.decode(String.self) {
            self = .text(s)
        } else {
            self = .list(try c.decode([String].self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .text(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .flag(let b): try c.encode(b)
        case .list(let l): try c.encode(l)
        }
    }

    /// A number rounded to `places` decimals, so the log doesn't carry 0.30000000000000004.
    public static func rounded(_ x: Double, _ places: Int = 3) -> EventValue {
        let k: Double = pow(10, Double(places))
        return .number((x * k).rounded() / k)
    }
}

/// Something the reader did, as the phone records it for our CDP (`editions/supabase`): an edition shown, a
/// story opened, how much of it was read, a More tap... Each has its own ID, made on the phone, so an event
/// sent twice is kept once.
public struct ReaderEvent: Codable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let at: Date
    /// What happened, in lowercase words joined by underscores: "story_opened".
    public let kind: String
    public let storyID: String?
    public let editionID: UUID?
    public let appVersion: String
    public let data: [String: EventValue]

    public init(id: UUID = UUID(), at: Date = Date(), kind: String, storyID: String? = nil, editionID: UUID? = nil,
                appVersion: String, data: [String: EventValue] = [:]) {
        self.id = id
        self.at = at
        self.kind = kind
        self.storyID = storyID
        self.editionID = editionID
        self.appVersion = appVersion
        self.data = data
    }
}

/// An edition the reader was given: its stories in order, and why each is there.
public struct EditionRecord: Codable, Hashable, Sendable, Identifiable {
    public let id: UUID
    /// "morning", "more_of_today", "saved", "clippings" (later "early", "late", "daily").
    public let kind: String
    public let startedAt: Date
    public let stories: [String]
    public let why: [Why]

    public init(id: UUID = UUID(), kind: String, startedAt: Date = Date(), stories: [String], why: [Why]) {
        self.id = id
        self.kind = kind
        self.startedAt = startedAt
        self.stories = stories
        self.why = why
    }
}

/// What the phone hasn't sent yet. Kept on the phone until it's sent, in batches, so nothing is lost without a
/// connection; past `keep` events the oldest go.
public struct EventLog: Codable, Sendable {
    /// Events in one request.
    public static let batch = 200
    /// Editions in one request.
    public static let editionBatch = 20
    /// The most kept waiting (weeks of reading).
    public static let keep = 20_000
    public static let keepEditions = 2_000

    public private(set) var events: [ReaderEvent] = []
    public private(set) var editions: [EditionRecord] = []

    public init() {}

    public var isEmpty: Bool { events.isEmpty && editions.isEmpty }

    public mutating func add(_ e: ReaderEvent) {
        events.append(e)
        if events.count > Self.keep { events.removeFirst(events.count - Self.keep) }
    }

    public mutating func add(_ e: EditionRecord) {
        editions.append(e)
        if editions.count > Self.keepEditions { editions.removeFirst(editions.count - Self.keepEditions) }
    }

    /// The next events to send, oldest first.
    public var nextEvents: [ReaderEvent] { Array(events.prefix(Self.batch)) }
    public var nextEditions: [EditionRecord] { Array(editions.prefix(Self.editionBatch)) }

    /// These were sent (events recorded meanwhile stay).
    public mutating func sent(events ids: Set<UUID>) { events.removeAll { ids.contains($0.id) } }
    public mutating func sent(editions ids: Set<UUID>) { editions.removeAll { ids.contains($0.id) } }
}
