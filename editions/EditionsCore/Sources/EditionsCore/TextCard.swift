/// A card of a story's text: one passage, or several run together where the photo between them has no break of its own
/// (a stock image). They were two cards with a gap between them and no photo in it (the owner, Dec. 29, 2026).
public struct TextCard: Equatable, Sendable {
    public var paragraphs: [[Run]]
    /// The passages in it, by their place in the story: the photo after it is `passages.upperBound`'s.
    public var passages: ClosedRange<Int>

    /// The passages as cards: passage `k` and the next are one card where `joined(k)`.
    public static func cards(_ passages: [[[Run]]], joined: (Int) -> Bool) -> [TextCard] {
        var out: [TextCard] = []
        for (k, p) in passages.enumerated() {
            if let last = out.last, joined(k - 1) {
                out[out.count - 1] = TextCard(paragraphs: last.paragraphs + p, passages: last.passages.lowerBound...k)
            } else {
                out.append(TextCard(paragraphs: p, passages: k...k))
            }
        }
        return out
    }
}
