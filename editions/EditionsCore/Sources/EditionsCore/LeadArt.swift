import Foundation

/// A story's lead art on adn.com, for a story the feed gives no photo (the owner, Dec. 6, 2026, feedback #41:
/// the homepage feed can leave out a story's lead photo, even a file photo, when its text has none). The
/// story's page carries it from ADN's publishing system, in `Fusion.globalContent`'s `promo_items.basic`.
/// The phone reads the page once and keeps what it finds (the app's `LeadArts`); a story with no photo either
/// way stays out of the editions (`ADNFeed.feed`).
public enum LeadArt {
    public struct Found: Codable, Hashable, Sendable {
        public var src: String
        public var width: Double
        public var height: Double
        public var caption: String
        public var credit: String

        public init(src: String, width: Double = 0, height: Double = 0, caption: String = "", credit: String = "") {
            self.src = src
            self.width = width
            self.height = height
            self.caption = caption
            self.credit = credit
        }
    }

    /// The page's lead photo; nil if it has none (no lead art, or a video or gallery instead).
    public static func found(html: String) -> Found? {
        guard let content = FusionPage.content(html: html),
              let promo = content["promo_items"] as? [String: Any],
              let basic = promo["basic"] as? [String: Any],
              (basic["type"] as? String) == "image",
              let src = basic["url"] as? String, src.hasPrefix("http") else { return nil }
        let text: String = HTML.unescape(((basic["caption"] as? String) ?? "")
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression))
        let (caption, given) = ADNFeed.splitCaption(text)
        var credit: String = given
        if credit.isEmpty {
            let by = ((basic["credits"] as? [String: Any])?["by"] as? [[String: Any]]) ?? []
            credit = by.compactMap { ($0["byline"] as? String) ?? ($0["name"] as? String) }
                .filter { !$0.isEmpty }.joined(separator: ", ")
        }
        return Found(src: src, width: number(basic["width"]), height: number(basic["height"]),
                     caption: caption, credit: credit)
    }

    /// The stories whose page should be read for lead art: on adn.com, with text, and no photo from the feed.
    public static func wanted(_ stories: [Story]) -> [Story] {
        stories.filter { $0.imgs.isEmpty && !$0.paras.isEmpty && $0.link.contains("adn.com/") }
    }

    /// The story with its lead art as its one photo, its break placed as a lead photo's is.
    public static func adding(_ art: Found, to story: Story) -> Story {
        var s = story
        let known: Bool = art.width > 0 && art.height > 0
        let photo = Photo(src: art.src, width: known ? art.width : 1600, height: known ? art.height : 1067,
                          kind: .scene, caption: art.caption, credit: art.credit, at: 0)
        s.breaks = ADNFeed.breaks([0], s.paras.count)
        s.imgs = Array([photo].prefix(s.breaks.count))
        return s
    }

    static func number(_ v: Any?) -> Double {
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) ?? 0 }
        return 0
    }
}

/// A page on adn.com: the story's details from ADN's publishing system, which the page carries as
/// `Fusion.globalContent`, and the lists of stories around it, as `Fusion.contentCache`.
enum FusionPage {
    static func content(html: String) -> [String: Any]? { data("globalContent", html: html) }

    static func data(_ name: String, html: String) -> [String: Any]? {
        guard let start = html.range(of: "Fusion.\(name)="),
              let open = html.range(of: "{", range: start.upperBound..<html.endIndex),
              let end = html.range(of: "};Fusion.", range: open.lowerBound..<html.endIndex) else { return nil }
        let json = String(html[open.lowerBound..<end.lowerBound]) + "}"
        return (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [String: Any]
    }
}

extension Story {
    /// What the edition card shows under the headline: the story's subhead, or for a story without one (wire
    /// stories often have none, feedback #42), its first sentence without the dateline, or more of its opening
    /// when that's short (feedback #106). The story itself shows only a real subhead, since its opening follows
    /// anyway.
    public var cardDek: String {
        dek.isEmpty ? Lede.opening(paras) : dek
    }
}

/// A story's opening.
public enum Lede {
    /// The first sentence of the first paragraph that isn't a subhead, without a dateline ("WASHINGTON (AP) —");
    /// cut at a word, with an ellipsis, past `limit` characters.
    public static func firstSentence(_ paras: [[Run]], limit: Int = 220) -> String {
        guard let first = paras.first(where: { p in !p.contains { $0.subhead } && !ADNFeed.plain(p)
            .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { return "" }
        let text: String = withoutDateline(ADNFeed.plain(first).trimmingCharacters(in: .whitespacesAndNewlines))
        var sentence: String = sentenceEnd(text).map { String(text[..<$0]) } ?? text
        sentence = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard sentence.count > limit else { return sentence }
        let cut = sentence.prefix(limit)
        let words = cut.split(separator: " ").dropLast()
        return words.joined(separator: " ").trimmingCharacters(in: .punctuationCharacters) + "…"
    }

    /// What a card without a subhead shows: the first sentence or, when that's shorter than `short`
    /// characters (a scoreboard's "Tuesday", feedback #106: "Need something more to put in the card here.
    /// Maybe the first paragraph"), the opening paragraphs, one to a line, up to about `limit` characters, the
    /// last cut at a word.
    public static func opening(_ paras: [[Run]], limit: Int = 220, short: Int = 60) -> String {
        let sentence: String = firstSentence(paras, limit: limit)
        guard sentence.count < short else { return sentence }
        var lines: [String] = []
        var total = 0
        for p in paras where !p.contains(where: { $0.subhead }) {
            var text: String = ADNFeed.plain(p).trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty { continue }
            if lines.isEmpty { text = withoutDateline(text) }
            let room: Int = limit - total
            if text.count > room {
                let words = text.prefix(room).split(separator: " ").dropLast()
                if words.count >= 3 {
                    lines.append(words.joined(separator: " ").trimmingCharacters(in: .punctuationCharacters) + "…")
                }
                break
            }
            lines.append(text)
            total += text.count + 1
        }
        let out: String = lines.joined(separator: "\n")
        return out.count > sentence.count ? out : sentence
    }

    private static let dateline = Pattern(
        #"^[A-Z][A-Z.'’ -]*[A-Z.](,\s*[A-Z][A-Za-z.]*(\s[A-Z][A-Za-z.]*)*)?\s*(\([A-Za-z .&]+\))?\s*[—–-]{1,2}\s+"#)

    public static func withoutDateline(_ text: String) -> String {
        guard let m = dateline.firstMatch(text) else { return text }
        return (text as NSString).substring(from: m.range.location + m.range.length)
    }

    /// Words that end with a period without ending the sentence.
    private static let abbreviations: Set<String> = [
        "mr", "mrs", "ms", "dr", "sen", "rep", "gov", "lt", "gen", "col", "sgt", "capt", "maj", "cpl", "pvt", "st",
        "jr", "sr", "no", "vs", "inc", "co", "corp", "ave", "rd", "blvd", "mt", "ft", "u.s", "jan", "feb", "mar",
        "apr", "aug", "sept", "sep", "oct", "nov", "dec", "a.m", "p.m", "d.c",
    ]

    /// Where the first sentence ends: after a period, question or exclamation mark (and any closing quote)
    /// followed by a space and a capital letter or an opening quote, unless the period ends an abbreviation or
    /// an initial.
    static func sentenceEnd(_ text: String) -> String.Index? {
        let chars = Array(text)
        var i = 0
        var offset = text.startIndex
        while i < chars.count {
            let c = chars[i]
            if c == "." || c == "?" || c == "!" {
                var j = i + 1
                while j < chars.count, "\"”’)".contains(chars[j]) { j += 1 }
                if j + 1 < chars.count, chars[j] == " ",
                   chars[j + 1].isUppercase || "\"“‘".contains(chars[j + 1]) {
                    var k = i - 1
                    while k >= 0, chars[k] != " " { k -= 1 }
                    let word = String(chars[(k + 1)..<i]).lowercased()
                        .trimmingCharacters(in: CharacterSet(charactersIn: "(\"“"))
                    if c != "." || (!abbreviations.contains(word) && !(word.count == 1 && chars[i - 1].isLetter)) {
                        return text.index(offset, offsetBy: j - i)
                    }
                }
            }
            i += 1
            offset = text.index(after: offset)
        }
        return nil
    }
}
