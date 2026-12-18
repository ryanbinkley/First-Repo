import Foundation

/// Where the reader is in their edition, kept on the device and shared with their other devices (through
/// iCloud), so the next device they pick up starts where they left off (the owner, Dec. 18, 2026: "If i start
/// an edition on the phone, does it pick up at the same place on the iPad? If not can we build that?").
///
/// The edition goes with it: the device that makes an edition first shares it, and the other shows that one
/// instead of making its own, so both have the same stories in the same order.
public struct ReadingPlace: Codable, Hashable, Sendable {
    /// When the reader was last here (seconds since 2001).
    public var at: Double
    /// The device it was on (a random id each install keeps).
    public var device: String
    /// The edition (its id).
    public var edition: UUID
    /// The story whose card is in front, or that's open; nil: the edition's end.
    public var story: String?
    /// In the story, not on its card in the edition.
    public var open: Bool
    /// How far down the story's text the top of the screen is (0 its top, 1 its end), when `open`.
    public var top: Double

    public init(at: Double, device: String, edition: UUID, story: String?, open: Bool = false, top: Double = 0) {
        self.at = at
        self.device = device
        self.edition = edition
        self.story = story
        self.open = open
        self.top = top
    }

    /// Clocks on two devices can differ by a little: a place has to be this much later to take over.
    public static let leeway: Double = 1

    /// This place, from another device, is where to pick up: the reader was here after their last move on this
    /// device (`mine`).
    public func takesOver(_ mine: ReadingPlace?) -> Bool {
        guard let mine else { return true }
        return device != mine.device && at > mine.at + Self.leeway
    }

    /// The edition back on screen at this place: of its stories (`ids`, in its order), the ones to show and the
    /// page to show. Stories read are left out, as when the reader comes back to their edition, except the one
    /// the reader is in (`open`): they pick up in it where they were. The page is this place's story, or, when
    /// that's left out, the next story shown after it; the edition's end for a place at its end, or past the
    /// last story shown. A story the edition doesn't have starts it at its first story.
    public func resume(_ ids: [String], isRead: (String) -> Bool) -> (shown: [Int], page: Int) {
        let shown: [Int] = ids.indices.filter { !isRead(ids[$0]) || (open && ids[$0] == story) }
        guard let story else { return (shown, shown.count) }
        guard let at = ids.firstIndex(of: story) else { return (shown, 0) }
        return (shown, shown.firstIndex { $0 >= at } ?? shown.count)
    }
}
