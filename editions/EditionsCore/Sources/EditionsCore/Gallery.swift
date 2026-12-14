import Foundation

/// A story's photo gallery (the owner, Dec. 12, 2026, feedback #100: "We need a way to view photo galleries like
/// this"). adn.com's feeds leave galleries out, as they do videos; the story service finds them in ADN's content
/// API (`supabase/functions/story`) and sends their photos with a story's videos.
public enum Gallery {
    /// The gallery photos in the story service's answer (its `photos`), by story address: each with its caption
    /// and credit apart, as the feeds' photos are. A story with fewer than two is left out.
    public static func parse(_ data: Data) -> [String: [Photo]] {
        struct Picture: Decodable {
            var src: String
            var caption: String?
            var width: Double?
            var height: Double?
        }
        struct Answer: Decodable { var photos: [String: [Picture]]? }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else { return [:] }
        var out: [String: [Photo]] = [:]
        for (address, list) in answer.photos ?? [:] {
            let photos: [Photo] = list.filter { $0.src.hasPrefix("https://") }.map { p in
                let (caption, credit) = ADNFeed.splitCaption(p.caption ?? "")
                let w: Double = p.width ?? 0, h: Double = p.height ?? 0
                let known: Bool = w > 0 && h > 0
                return Photo(src: p.src, width: known ? w : 1600, height: known ? h : 1067, kind: .scene,
                             caption: caption, credit: credit)
            }
            if photos.count >= 2 { out[address] = photos }
        }
        return out
    }
}
