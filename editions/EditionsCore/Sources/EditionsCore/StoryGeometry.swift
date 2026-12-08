import Foundation

/// Story-mode measurements, for any screen. The mockup's numbers are for an 844-point-tall screen; the
/// ones the owner set as fractions of the screen stay fractions here.
public struct StoryGeometry: Hashable, Sendable {
    public var screen: ScreenSize

    public init(screen: ScreenSize) { self.screen = screen }

    /// Cards start this far from the top of the screen.
    public static let top: Double = 56
    /// The next card starts up from the bottom when the card above has this much left on screen
    /// (the owner's mark, round 13).
    public static let nextAt: Double = 80
    /// How long the page holds as The Rabbit Hole lands in the middle of the screen: only as long as the
    /// phone takes to let go of the swipe that carried it there, too short to feel, so the next swipe goes on
    /// at once (the owner, Dec. 6, 2026, feedback #53; it rested a second from round 30). And how long a
    /// trackpad's wheel must have been quiet before it lets go.
    public static let restSeconds: Double = 0.1
    public static let restQuietSeconds: Double = 0.16

    /// From the bottom of one card to the top of the next: the whole screen less `nextAt`.
    public var gapTotal: Double { screen.height - StoryGeometry.nextAt }

    /// The space between the author card and The Rabbit Hole, so it comes on screen as the author card's
    /// bottom reaches the middle of the screen (the owner, Dec. 6, 2026, feedback #52; two-thirds of the way
    /// up after feedback #48, three-quarters from round 29).
    public var endGap: Double { (screen.height / 2).rounded() }

    /// The Rabbit Hole's top while the page rests: centered on the screen, or `top` if it's taller than
    /// that allows (round 30).
    public func rabbitHoleRestTop(height: Double) -> Double {
        max(StoryGeometry.top, ((screen.height - height) / 2).rounded())
    }
}
