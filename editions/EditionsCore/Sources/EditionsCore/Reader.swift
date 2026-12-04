import Foundation

/// What the reader has saved, clipped, read and seen, and the rules that turn it into editions
/// (the owner, rounds 16, 23 and 25):
/// - Each edition starts with the reader's saved stories, then new stories, `editionSize` in all.
/// - A saved story leads one edition only. If it isn't read there, it waits in the Saved Edition.
///   Saving it again (after taking it out) lets it lead again.
/// - Reading past `readAt` of a story's text counts as reading it, and takes it out of the Saved
///   Edition, quietly (no note since round 30). A read story doesn't lead an edition.
/// - The Clippings Edition keeps a story for good, read or not, until the reader takes it out.
public struct Reader: Codable, Hashable, Sendable {
    public static let editionSize = 8
    public static let readAt = 2.0 / 3.0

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

    /// Reading on: `progress` is how far the middle of the screen is through the story's text (0–1).
    /// Returns true the moment the story counts as read.
    @discardableResult
    public mutating func readProgress(_ id: String, _ progress: Double) -> Bool {
        guard !read.contains(id), progress >= Reader.readAt else { return false }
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

    /// The next edition: saved stories first, then new ones (from `fresh`, in the order they're
    /// recommended, skipping any already shown), `editionSize` in all.
    public func nextEdition(all: [Story], fresh: [Story]) -> (saved: [Story], fresh: [Story], list: [Story]) {
        let c = Array(carry(from: all).prefix(Reader.editionSize))
        let ids = Set(c.map(\.id))
        let f = Array(fresh.filter { !shown.contains($0.id) && !ids.contains($0.id) }
            .prefix(Reader.editionSize - c.count))
        return (c, f, c + f)
    }

    /// Moving on to an edition: its saved stories have had their turn, and its new ones have been shown.
    public mutating func begin(saved leading: [Story], fresh: [Story]) {
        for s in leading { led.insert(s.id) }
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
