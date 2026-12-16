import Foundation

/// The first-run tutorial (the owner, Dec. 11–13, 2026; docs/adn-app/design-log.md). A short tour, one step at
/// a time with the rest of the screen dimmed:
///
/// - **welcome**: what Editions is, with Show me and Skip the tour. On onboarding's rating cards for a new
///   reader; on the edition for a reader who'd been through onboarding before the tour came.
/// - **rate**: what the three answers do. On onboarding's rating cards only.
/// - **chosen**, **swipe**, **swipeUp**, **settings**: how the edition's stories are picked, swiping to the
///   next one, swiping up to read, and Your editions. On the reader's first edition.
///
/// Then tips, each shown once, the first time the reader gets there: **photos** (tap, pinch, tap again),
/// **saveClip** (Save for later and Clip) and **rabbitHoleBack** (the way back from a story opened from The
/// Rabbit Hole). "No more tips" turns them all off.
///
/// A step goes on with its button, or when the reader does what it shows: answers the question, swipes to the
/// next story, opens a story, opens Your editions.
public struct Tour: Codable, Equatable, Sendable {
    public enum Step: String, Codable, CaseIterable, Sendable {
        case welcome, rate, chosen, swipe, swipeUp, settings
    }

    public enum Tip: String, Codable, CaseIterable, Sendable {
        case photos, saveClip, rabbitHoleBack
    }

    /// Where a step can show.
    public enum Place: Sendable {
        /// Onboarding's rating cards.
        case onboarding
        /// The edition, with nothing over it.
        case edition
    }

    /// What the reader did that a step shows them how to do.
    public enum Action: Sendable {
        case rated, swiped, opened, openedSettings
    }

    /// The steps this reader gets, in order.
    public private(set) var steps: [Step]
    /// The step on screen, or waiting for its place; nil once the tour is done or skipped.
    public private(set) var step: Step?
    /// The tour was skipped (with Skip, not finished).
    public private(set) var skipped = false
    /// Tips already shown: each is shown once.
    public private(set) var tipsSeen: Set<Tip> = []
    /// "No more tips".
    public private(set) var tipsOff = false

    /// `newReader`: on their first launch, with onboarding ahead of them (the whole tour). Otherwise the reader
    /// was through onboarding before the tour came: no rating step.
    public init(newReader: Bool) {
        steps = newReader ? Step.allCases : Step.allCases.filter { $0 != .rate }
        step = steps.first
    }

    /// No tour and no tips (the UI tests that aren't about them).
    public static var off: Tour {
        var t = Tour(newReader: false)
        t.step = nil
        t.tipsOff = true
        return t
    }

    /// "Show the tutorial again" in Your editions, for a reader who skipped or missed it: the edition's steps from
    /// the welcome (onboarding is behind them, so no rating step), and every tip again, "No more tips" or not.
    public static var again: Tour { Tour(newReader: false) }

    public var isDone: Bool { step == nil }

    /// No step left and no tip to come: nothing more to show, ever.
    public var isOver: Bool {
        isDone && (tipsOff || Tip.allCases.allSatisfy { tipsSeen.contains($0) })
    }

    /// Where `step` shows: the welcome on either, rating on onboarding, the rest on the edition.
    public static func places(of step: Step) -> Set<Place> {
        switch step {
        case .welcome: return [.onboarding, .edition]
        case .rate: return [.onboarding]
        case .chosen, .swipe, .swipeUp, .settings: return [.edition]
        }
    }

    /// The step to show at `place`, if any.
    public func showing(at place: Place) -> Step? {
        guard let s = step, Self.places(of: s).contains(place) else { return nil }
        return s
    }

    /// Onboarding is over (finished, or put off without a connection). If the reader never got to the rating
    /// step, it's left out: the tour goes on from the edition's steps, and its dots count those.
    public mutating func leftOnboarding() {
        guard steps.contains(.rate), step == .welcome || step == .rate else { return }
        if step == .rate { step = next(after: .rate) }
        steps.removeAll { $0 == .rate }
    }

    /// The step's place among the dotted steps (all but the welcome), and how many there are: "2 of 5".
    public func dots(for step: Step) -> (at: Int, of: Int)? {
        let dotted: [Step] = steps.filter { $0 != .welcome }
        guard let i = dotted.firstIndex(of: step) else { return nil }
        return (i + 1, dotted.count)
    }

    /// Whether `step` is the tour's last.
    public func isLast(_ step: Step) -> Bool { steps.last == step }

    /// Next, Show me, or Start reading: on to the next step (the tour is done after the last).
    public mutating func next() {
        guard let s = step else { return }
        step = next(after: s)
    }

    /// Skip the tour: no more steps. Tips still come.
    public mutating func skip() {
        guard step != nil else { return }
        step = nil
        skipped = true
    }

    /// The reader did what the step on screen shows: on to the next step. Anything else changes nothing.
    public mutating func did(_ action: Action) {
        guard let s = step else { return }
        let matches: Bool
        switch (s, action) {
        case (.rate, .rated), (.swipe, .swiped), (.swipeUp, .opened), (.settings, .openedSettings): matches = true
        default: matches = false
        }
        if matches { step = next(after: s) }
    }

    /// Whether `tip` is still to be shown.
    public func wants(_ tip: Tip) -> Bool { !tipsOff && !tipsSeen.contains(tip) }

    /// `tip` has been shown: not again.
    public mutating func saw(_ tip: Tip) { tipsSeen.insert(tip) }

    /// "No more tips".
    public mutating func noMoreTips() { tipsOff = true }

    private func next(after s: Step) -> Step? {
        guard let i = steps.firstIndex(of: s), i + 1 < steps.count else { return nil }
        return steps[i + 1]
    }
}
