import Foundation

/// A video in a story, for the player that opens over the app (the owner, Dec. 11, 2026, feedback #94: "It's rare
/// but sometimes we have video in stories. Can you build a video player that pops up over top of the app to view
/// it? Maybe triggered by a button."). adn.com's feeds leave videos out; the story service finds them in ADN's
/// content API (`supabase/functions/story`): the adaptive stream (`hls`), an MP4 of at most 720 lines for when
/// that can't play, the picture before it plays, and its length.
public struct Video: Codable, Hashable, Sendable, Identifiable {
    public var title: String
    public var hls: String
    public var mp4: String
    public var poster: String
    public var seconds: Int
    public var caption: String

    public init(title: String = "", hls: String = "", mp4: String = "", poster: String = "", seconds: Int = 0,
                caption: String = "") {
        self.title = title
        self.hls = hls
        self.mp4 = mp4
        self.poster = poster
        self.seconds = seconds
        self.caption = caption
    }

    private enum CodingKeys: String, CodingKey { case title, hls, mp4, poster, seconds, caption }

    /// A field the service leaves out reads empty.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? ""
        hls = (try? c.decodeIfPresent(String.self, forKey: .hls)) ?? ""
        mp4 = (try? c.decodeIfPresent(String.self, forKey: .mp4)) ?? ""
        poster = (try? c.decodeIfPresent(String.self, forKey: .poster)) ?? ""
        seconds = (try? c.decodeIfPresent(Int.self, forKey: .seconds)) ?? 0
        caption = (try? c.decodeIfPresent(String.self, forKey: .caption)) ?? ""
    }

    public var id: String { hls.isEmpty ? mp4 : hls }

    /// What the player plays: the adaptive stream, else the MP4; only over https.
    public var url: URL? {
        let s = hls.isEmpty ? mp4 : hls
        guard s.hasPrefix("https://") else { return nil }
        return URL(string: s)
    }

    /// Its length as a clock shows it: "5:55", "1:02:03"; empty when unknown.
    public var length: String {
        guard seconds > 0 else { return "" }
        let h = seconds / 3600, m = (seconds % 3600) / 60, s = seconds % 60
        let ss = s < 10 ? "0\(s)" : "\(s)"
        if h > 0 { return "\(h):" + (m < 10 ? "0\(m)" : "\(m)") + ":" + ss }
        return "\(m):" + ss
    }

    /// The button's words: "Watch the video · 5:55"; with more than one, each by its title.
    public func label(alone: Bool) -> String {
        let name: String = alone || title.isEmpty ? "Watch the video" : "Watch: \(title)"
        return length.isEmpty ? name : "\(name) · \(length)"
    }

    /// The story service's answer, `{"videos": {address: [video, …]}}`: each story's videos by its address
    /// (written as the app writes addresses, with the last slash), those it can play only. Empty if it can't
    /// be read.
    public static func parse(_ data: Data) -> [String: [Video]] {
        struct Answer: Decodable { var videos: [String: [Video]]? }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else { return [:] }
        var out: [String: [Video]] = [:]
        for (address, list) in answer.videos ?? [:] {
            let playable = list.filter { $0.url != nil }
            if !playable.isEmpty { out[address] = playable }
        }
        return out
    }

    /// A story's address as the story service writes it: no query or fragment, with the last slash.
    public static func address(_ link: String) -> String {
        var s = link
        if let cut = s.firstIndex(where: { $0 == "?" || $0 == "#" }) { s = String(s[..<cut]) }
        return s.hasSuffix("/") ? s : s + "/"
    }
}
