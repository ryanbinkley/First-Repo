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
///   30). A read story isn't put in an edition again.
/// - The Clippings Edition keeps a story for good, read or not, until the reader takes it out.
public struct Reader: Codable, Hashable, Sendable {
    public static let editionSize = 8
    public static let readAt = 2.0 / 3.0
    /// The homepage's top stories that lead every edition, read ones left out.
    public static let topStories = 3

    /// Saved and clipped stories, numbered in the order the reader saved or clipped them.
    public private(set) var saved: [String: Int] = [:]
    public private(set) var clipped: [String: Int] = [:]
    /// Saved stories that have had their turn leading an edition.
    public private(set) var led: Set<String> = []
    public private(set) var read: Set<String> = []
    /// New stories already put in an edition.
    public private(set) var shown: Set<String> = []
    private var seq = 0

    public init() {}

    public func isSaved(_ id: String) -> Bool { saved[id] != nil }
    public func isClipped(_ id: String) -> Bool { clipped[id] != nil }
    public func isRead(_ id: String) -> Bool { read.contains(id) }

    /// Save is a toggle; saving again lets the story lead an edition again.
    public mutating func toggleSave(_ id: String) {
        if saved[id] != nil {
            saved[id] = nil
        } else {
            seq += 1
            saved[id] = seq
            led.remove(id)
        }
    }

    public mutating func toggleClip(_ id: String) {
        if clipped[id] != nil {
            clipped[id] = nil
        } else {
            seq += 1
            clipped[id] = seq
        }
    }

    /// For stories saved earlier that have already led an edition (the mockup's morning edition opens
    /// with two of them).
    public mutating func markSavedAndLed(_ id: String) {
        seq += 1
        saved[id] = seq
        led.insert(id)
    }

    /// The story counts as read (its `Reading` says so). Returns true the first time.
    @discardableResult
    public mutating func markRead(_ id: String) -> Bool {
        guard !read.contains(id) else { return false }
        read.insert(id)
        saved[id] = nil
        return true
    }

    /// Saved stories not yet read that haven't led an edition yet, in the order they were saved.
    public func carry(from stories: [Story]) -> [Story] {
        stories
            .filter { saved[$0.id] != nil && !led.contains($0.id) && !read.contains($0.id) }
            .sorted { (saved[$0.id] ?? 0) < (saved[$1.id] ?? 0) }
    }

    /// The next edition, `size` stories: the first `top` new ones (the homepage's top stories, when `fresh` is
    /// in the homepage's order), then saved stories, then the other new ones. New stories come from `fresh`, in
    /// the order they're recommended, leaving out any already shown or read. `saved` is every saved story in
    /// the edition (each has had its turn), `fresh` the rest.
    public func nextEdition(all: [Story], fresh: [Story], top: Int = Reader.topStories,
                            size: Int = Reader.editionSize) -> (saved: [Story], fresh: [Story], list: [Story]) {
        let new: [Story] = fresh.filter { !shown.contains($0.id) && !read.contains($0.id) }
        let lead: [Story] = Array(new.prefix(min(top, size)))
        var ids = Set(lead.map(\.id))
        let c: [Story] = Array(carry(from: all).filter { !ids.contains($0.id) }.prefix(size - lead.count))
        ids.formUnion(c.map(\.id))
        let rest: [Story] = Array(new.filter { !ids.contains($0.id) }.prefix(size - lead.count - c.count))
        let list: [Story] = lead + c + rest
        let savedHere: [Story] = list.filter { saved[$0.id] != nil }
        return (savedHere, list.filter { saved[$0.id] == nil }, list)
    }

    /// Moving on to an edition: its saved stories have had their turn, and its new ones have been shown.
    public mutating func begin(saved leading: [Story], fresh: [Story]) {
        for s in leading {
            led.insert(s.id)
            shown.insert(s.id)
        }
        for s in fresh { shown.insert(s.id) }
    }

    /// Back to the morning edition: every new story can be shown again.
    public mutating func resetShown() { shown = [] }

    /// The Saved Edition or the Clippings Edition: their stories, newest first.
    public func savedEdition(from stories: [Story]) -> [Story] {
        stories.filter { saved[$0.id] != nil }.sorted { (saved[$0.id] ?? 0) > (saved[$1.id] ?? 0) }
    }

    public func clippingsEdition(from stories: [Story]) -> [Story] {
        stories.filter { clipped[$0.id] != nil }.sorted { (clipped[$0.id] ?? 0) > (clipped[$1.id] ?? 0) }
    }
}
