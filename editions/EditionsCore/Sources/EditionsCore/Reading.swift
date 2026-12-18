import Foundation

/// How a reader went through one story's text: how far into it they got, and how much of it was on screen long
/// enough to be read (the owner, Dec. 6, 2026). A fast fling down to The Rabbit Hole carries the screen past the
/// text without counting as reading it; reading at any pace up to `fastestPace` does count.
///
/// The text is measured as fractions of its height (0 its top, 1 the bottom of its last line), in `partCount`
/// equal parts. Each moment the reader spends with text on screen is shared out among the words on screen: in
/// `dt` seconds a reader can take in at most `dt × fastestPace` words, so each word on screen gets that much
/// over the number of words on screen, toward being read once. A part's share is how much of it has been read
/// that way (0–1); a part with `partReadAt` of it read counts as read. Words are taken to be spread evenly down
/// the text (its photos are counted as text).
public struct Reading: Codable, Hashable, Sendable {
    /// The text in this many equal parts (5% each).
    public static let partCount = 20
    /// Faster than this, words going by on screen aren't being read: 15 words a second (900 a minute, three or
    /// four times a usual reading pace, well past a skimmer's). Scrolling steadily much faster reads nothing.
    public static let fastestPace: Double = 15
    /// A part with this much of it read counts as read (a little room for its first and last lines).
    public static let partReadAt: Double = 0.85

    /// The story's words.
    public let words: Int
    /// How much of each part has been read (0–1).
    public private(set) var parts: [Double]
    /// How far down the text the bottom of the screen has been (0–1): how far into the story they got.
    public private(set) var furthest: Double = 0
    /// Time spent with the text on screen, in seconds.
    public private(set) var seconds: Double = 0
    /// The text on screen since `since` (a time in seconds), until the next look; not kept between launches.
    private var top: Double? = nil
    private var bottom: Double? = nil
    private var since: Double? = nil

    private enum CodingKeys: String, CodingKey { case words, parts, furthest, seconds }

    public init(words: Int) {
        self.words = max(0, words)
        parts = Array(repeating: 0, count: Reading.partCount)
    }

    /// The screen shows the text from `top` to `bottom` (fractions of the text's height; either can be outside
    /// 0–1), at `time` (seconds). The time since the last look is credited to the text that was on screen then.
    public mutating func look(top: Double, bottom: Double, at time: Double) {
        credit(until: time)
        self.top = top
        self.bottom = bottom
        since = time
        let b: Double = min(1, max(0, bottom))
        if b > furthest { furthest = b }
    }

    /// The reader has left the story (or the app) at `time`.
    public mutating func leave(at time: Double) {
        credit(until: time)
        top = nil
        bottom = nil
        since = nil
    }

    private mutating func credit(until time: Double) {
        guard let t0 = since, let a0 = top, let b0 = bottom else { return }
        let dt: Double = time - t0
        let a: Double = max(0, a0), b: Double = min(1, b0)
        guard dt > 0, b > a, words > 0 else { return }
        seconds += dt
        // Words on screen, and the reading each of them gets.
        let onScreen: Double = (b - a) * Double(words)
        let each: Double = dt * Reading.fastestPace / max(1, onScreen)
        let n = Double(Reading.partCount)
        for i in 0..<Reading.partCount {
            let p0: Double = Double(i) / n, p1: Double = Double(i + 1) / n
            let overlap: Double = min(b, p1) - max(a, p0)
            guard overlap > 0 else { continue }
            // The part's share of its words that were on screen, each read by `each`.
            parts[i] = min(1, parts[i] + overlap * n * each)
        }
    }

    /// The same story read on the reader's other device: each part counts the more of what either read of it,
    /// and how far in and the time spent are the more of the two (taken in again, nothing changes).
    public mutating func merge(_ other: Reading) {
        guard other.parts.count == parts.count else { return }
        for i in parts.indices { parts[i] = max(parts[i], other.parts[i]) }
        furthest = max(furthest, other.furthest)
        seconds = max(seconds, other.seconds)
    }

    /// The share of the text read (0–1), in whole parts.
    public var read: Double { Double(parts.filter { $0 >= Reading.partReadAt }.count) / Double(parts.count) }

    /// Read, for the editions' rules: two-thirds of the text (`Reader.readAt`) has been read, wherever in the
    /// story it was.
    public var isRead: Bool { words > 0 && read >= Reader.readAt - 1e-9 }

    /// Reached the end of the text.
    public var finished: Bool { furthest >= 0.999 }

    /// Words a minute over the text read, or nil before there's enough to tell.
    public var pace: Double? {
        guard seconds >= 5, read > 0.05 else { return nil }
        return read * Double(words) / seconds * 60
    }

    /// A line for feedback notes: "72% of the text on screen, 55% read (about 240 words a minute); counts as read".
    public var summary: String {
        var s = "\(Int((furthest * 100).rounded()))% of the text on screen, \(Int((read * 100).rounded()))% read"
        if let p = pace { s += " (about \(Int((p / 10).rounded() * 10)) words a minute)" }
        s += isRead ? "; counts as read" : "; not read yet (two-thirds counts)"
        return s
    }
}

extension Story {
    /// The words in the story's text.
    public var wordCount: Int {
        paras.reduce(0) { total, para in
            total + para.reduce(0) { $0 + $1.text.split(whereSeparator: { $0 == " " || $0 == "\n" }).count }
        }
    }
}
