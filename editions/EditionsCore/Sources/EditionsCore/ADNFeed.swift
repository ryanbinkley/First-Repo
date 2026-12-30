import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// adn.com's feeds, read on the phone: each item becomes a `Story` the way the story engine makes
/// them (`docs/adn-app/story-engine/feed.py` and `editions.py`): paragraphs as runs (links, bold, italics),
/// subheads, embeds left out, up to three photos with their captions and credits, where the photos' gaps go,
/// the author card, the tone, the kicker and The Rabbit Hole.
///
/// Photos are analyzed on the phone as they download (the app's PhotoLab, with `PhotoAnalysis`). What the
/// engine adds that the phone doesn't have yet: staff headshots and bios, and stories from the archive for
/// The Rabbit Hole.
public enum ADNFeed {
    /// The homepage feed: the stories on adn.com's homepage, in the editors' order (the lead story first),
    /// refreshed every few minutes. The editions follow it.
    public static let homepage = URL(string: "https://pub.adn.news/mobile/adn-current-homepage.xml")!
    /// adn.com's latest stories, newest first: read when the homepage feed can't be reached.
    public static let latest = URL(string: "https://www.adn.com/arc/outboundfeeds/rss/?outputType=xml")!

    /// A section's feed: every section and subsection of adn.com has one, at its own path (ADN, Dec. 10, 2026:
    /// "you can access every section by changing the pattern at the end"), with about four weeks of its stories
    /// and their full text. "politics" or "arts/film-tv".
    public static func sectionFeed(_ path: String) -> URL? {
        URL(string: "https://www.adn.com/arc/outboundfeeds/editions/\(path)/")
    }

    /// The section feeds for the stories at these addresses, for The Rabbit Hole: each story's subsection, or its
    /// section when it has none, in the order they first come. Not photo galleries (`visual`), which the feeds
    /// leave empty.
    public static func sectionPaths(_ links: [String]) -> [String] {
        var paths: [String] = []
        for link in links {
            let (section, sub) = sections(link)
            guard !section.isEmpty, section != "visual" else { continue }
            let path = sub.isEmpty ? section : "\(section)/\(sub)"
            if !paths.contains(path) { paths.append(path) }
        }
        return paths
    }

    /// The stories with posts from X or Instagram, those with posts from both first, then the newest; at most `limit`.
    public static func withPosts(_ stories: [Story], limit: Int = 3) -> [Story] {
        func both(_ s: Story) -> Bool { Set(s.paras.flatMap { $0.compactMap { $0.post?.site } }).count > 1 }
        let found: [Story] = stories.filter(\.hasPosts)
            .sorted { ($0.published ?? .distantPast) > ($1.published ?? .distantPast) }
        return Array((found.filter(both) + found.filter { !both($0) }).prefix(limit))
    }

    /// The sections onboarding's slots draw on (`OnboardingSample.Slot`), when the homepage and the latest
    /// stories don't have one of each kind: the last slot is arts and life for variant a, advice for b.
    public static func sampleSections(_ variant: OnboardingSample.Variant) -> [String] {
        ["politics", "outdoors-adventure", "sports", "opinions", "business-economy", "nation-world"]
            + (variant == .a ? ["arts", "alaska-life"] : ["alaska-life/advice"])
    }

    /// How the editions order a feed's stories.
    public enum Order: String, Sendable {
        /// The feed's own order: the homepage editors'.
        case editors
        /// Anchorage first, then the rest of Alaska, national and world, opinion (see `rank`); the feed's order
        /// within each. For the latest-stories feed, which is newest first.
        case anchorageFirst
    }

    /// One `<item>` of the feed, as it comes.
    public struct Item: Hashable, Sendable {
        public var title = ""
        public var link = ""
        public var description = ""
        public var creator = ""
        public var pubDate = ""
        /// The story's HTML (`content:encoded`).
        public var encoded = ""
        /// The feed's own photo for the story (`media:content`), used when the story's HTML has none.
        public var mediaURL = ""
        public var mediaCaption = ""
        public var mediaCredit = ""
        /// Its categories: `<category domain="section">` paths and the rest as tags, as the story service
        /// writes them (`Story.sections`, `Story.tags`); adn.com's own feeds have none.
        public var sections: [String] = []
        public var tags: [String] = []

        public init() {}
    }

    public enum ParseError: Error {
        case notRSS
    }

    /// The feed's items.
    public static func items(_ data: Data) throws -> [Item] {
        let parser = XMLParser(data: data)
        let reader = RSSReader()
        parser.delegate = reader
        guard parser.parse() else { throw parser.parserError ?? ParseError.notRSS }
        guard reader.sawChannel else { throw ParseError.notRSS }
        return reader.items
    }

    /// The feed's stories, in the feed's order (newest first).
    public static func stories(_ data: Data, year: Int = ADNFeed.currentYear()) throws -> [Story] {
        stories(from: try items(data), year: year)
    }

    /// The editions from the feed: the morning edition is `Reader.editionSize` stories with a photo, in the
    /// `order`; "more of today" is the rest with a photo, in the same order. A story with no photo (once the
    /// phone has looked for its lead art, `LeadArt`) is in neither, only where The Rabbit Hole can open it (the
    /// owner, Dec. 6, 2026, feedback #41). A story with neither text nor a photo (a photo gallery the feed
    /// leaves empty) is left out.
    public static func feed(_ data: Data, order: Order = .editors, year: Int = ADNFeed.currentYear()) throws -> Feed {
        feed(from: try stories(data, year: year), order: order)
    }

    public static func feed(from stories: [Story], order: Order = .editors) -> Feed {
        // With no editors' choice (adn.com's latest stories), the Alaska Journal's reprints are left out.
        let kept = stories.filter { !($0.paras.isEmpty && $0.imgs.isEmpty) && (order == .editors || !reprint($0.link)) }
        let ranked: [Story]
        switch order {
        case .editors:
            ranked = kept
        case .anchorageFirst:
            ranked = kept.enumerated()
                .sorted { a, b in
                    let ra = rank(a.element), rb = rank(b.element)
                    return ra != rb ? ra < rb : a.offset < b.offset
                }
                .map(\.element)
        }
        let shown: [Story] = ranked.filter { !$0.imgs.isEmpty }
        let morning = Array(shown.prefix(Reader.editionSize))
        let ids = Set(morning.map(\.id))
        return Feed(morning: morning, moreOfToday: shown.filter { !ids.contains($0.id) },
                    rabbitHole: ranked.filter { $0.imgs.isEmpty })
    }

    /// The Alaska Journal's weekly issue (adn.com's `/alaska-journal/` section) comes out in one batch, mostly ADN
    /// stories from the past two weeks reprinted under new addresses dated the issue's day, so they look new
    /// (feedback #150–#153: four in one edition built from the latest stories, first run on adn.com 7 to 14 days
    /// before). Left out of the editions unless the editors put one on the homepage.
    public static func reprint(_ link: String) -> Bool { sections(link).0 == "alaska-journal" }

    /// Where a story goes in an edition: Anchorage (0), the rest of Alaska and the paper's other local
    /// sections (1), national and world news and wire stories (2), opinion (3).
    public static func rank(_ story: Story) -> Int {
        let (section, sub) = sections(story.link)
        if section == "opinions" { return 3 }
        if section == "nation-world" || Pattern.wire.firstMatch(story.byline) != nil { return 2 }
        if section == "alaska-news" && sub == "anchorage" { return 0 }
        return 1
    }

    public static func currentYear() -> Int { Calendar(identifier: .gregorian).component(.year, from: Date()) }

    // MARK: - Stories

    /// A story as read from the feed, before The Rabbit Hole is added (it needs the other stories).
    struct Parsed {
        var item: Item
        var section: String
        var sub: String
        var paras: [[Run]]
        var images: [(src: String, alt: String, width: Double, height: Double, at: Int)]
        var words: Int
        /// The headline's words, for The Rabbit Hole (`titleWords`).
        var titleWords: Set<String> = []
        var published: Date?
    }

    public static func stories(from items: [Item], year: Int) -> [Story] {
        stories(from: items, more: [], year: year).stories
    }

    /// The feed's stories, with The Rabbit Hole looking through the section feeds' stories (`more`) as well as
    /// the feed's own; `extra`: the section feeds' stories that aren't in the feed, newest first, for The Rabbit
    /// Hole to open in the app.
    public static func stories(from items: [Item], more: [Item], year: Int) -> (stories: [Story], extra: [Story]) {
        stories(on: shelf(items: items, more: more), year: year)
    }

    /// The shelf's stories: the feed's, and the section feeds' (`extra`), as `stories(from:more:year:)`.
    public static func stories(on shelf: Shelf, year: Int) -> (stories: [Story], extra: [Story]) {
        let wide = shelf.all.count > shelf.feedCount
        let make = { (p: Parsed) in story(p, all: shelf.all, year: year, wide: wide, index: shelf.index) }
        return (shelf.all[..<shelf.feedCount].map(make), shelf.all[shelf.feedCount...].map(make))
    }

    /// The stories The Rabbit Hole looks through, read once: a feed's (in its order) and the section feeds' that
    /// aren't in it (newest first). Stories that come later, from the story service, find theirs among them
    /// (`stories(from:shelf:year:)`).
    public struct Shelf: @unchecked Sendable {
        let all: [Parsed]
        let index: [String: Int]
        /// How many of `all` are the feed's own; the rest are the section feeds'.
        let feedCount: Int

        public static let empty = Shelf(all: [], index: [:], feedCount: 0)
        public var count: Int { all.count }
    }

    public static func shelf(items: [Item], more: [Item]) -> Shelf {
        var parsed = items.map(parse)
        var seen = Set(parsed.map { trimmedLink($0.item.link) })
        var others: [Parsed] = []
        var places: [String: Int] = [:]
        for (k, p) in parsed.enumerated() { places[trimmedLink(p.item.link)] = places[trimmedLink(p.item.link)] ?? k }
        for item in more {
            if seen.insert(trimmedLink(item.link)).inserted {
                others.append(parse(item))
            } else if let k = places[trimmedLink(item.link)], Pattern.post.firstMatch(item.encoded) != nil,
                      !parsed[k].paras.contains(where: { $0.contains { $0.post != nil } }) {
                // The homepage's feed leaves out a story's posts from X and Instagram; its section's has them.
                parsed[k].paras = SocialPost.moved(from: parse(item).paras, to: parsed[k].paras)
            }
        }
        let all = parsed + newestFirst(others)
        var index: [String: Int] = [:]
        for (k, p) in all.enumerated() where index[trimmedLink(p.item.link)] == nil {
            index[trimmedLink(p.item.link)] = k
        }
        return Shelf(all: all, index: index, feedCount: parsed.count)
    }

    /// Stories from the story service (`editions/supabase/functions/story`: the adn.com stories a story links to
    /// that the feeds don't have, in the feeds' shape), each with its Rabbit Hole looking through the shelf and
    /// the others that came with it. One already on the shelf is left out: the app has it.
    public static func stories(from items: [Item], shelf: Shelf, year: Int) -> [Story] {
        var index = shelf.index
        var parsed: [Parsed] = []
        for item in items where index[trimmedLink(item.link)] == nil {
            index[trimmedLink(item.link)] = shelf.all.count + parsed.count
            parsed.append(parse(item))
        }
        let all = shelf.all + parsed
        return parsed.map { story($0, all: all, year: year, wide: true, index: index) }
    }

    /// The adn.com stories a story links to in its text, in order, each once, as the story service takes them:
    /// "https://www.adn.com/…/2026/12/09/slug/" (no query or fragment, one last slash). Not the story itself.
    public static func storyLinks(_ story: Story) -> [String] {
        var seen: Set<String> = [trimmedLink(story.link)]
        var out: [String] = []
        for p in story.paras {
            for r in p where !r.link.isEmpty {
                let bare = r.link.split(whereSeparator: { $0 == "?" || $0 == "#" }).first.map(String.init) ?? ""
                let h = trimmedLink(bare)
                guard Pattern.storyLink.firstMatch(h + "/") != nil, !h.contains("guidelines"),
                      seen.insert(h).inserted else { continue }
                out.append(h + "/")
            }
        }
        return out
    }

    /// Newest first, in their order where the dates are the same or missing.
    static func newestFirst(_ list: [Parsed]) -> [Parsed] {
        list.enumerated().sorted { a, b in
            let da = a.element.published ?? .distantPast, db = b.element.published ?? .distantPast
            return da != db ? da > db : a.offset < b.offset
        }.map(\.element)
    }

    public static func trimmedLink(_ link: String) -> String {
        var l = link
        while l.hasSuffix("/") { l.removeLast() }
        return l
    }

    static func parse(_ item: Item) -> Parsed {
        let (section, sub) = sections(item.link)
        var paras: [[Run]] = []
        var opening: [Run] = []
        var images: [(src: String, alt: String, width: Double, height: Double, at: Int)] = []
        let html = item.encoded as NSString
        for m in Pattern.block.matches(item.encoded) {
            if let attrs = html.group(m, 1) {
                var a: [String: String] = [:]
                for am in Pattern.attribute.matches(attrs) {
                    let ns = attrs as NSString
                    if let k = ns.group(am, 1), let v = ns.group(am, 2) { a[k] = v }
                }
                images.append((src: HTML.unescape(a["src"] ?? ""), alt: HTML.unescape(a["alt"] ?? ""),
                               width: Double(a["width"] ?? "") ?? 0, height: Double(a["height"] ?? "") ?? 0,
                               at: paras.count))
                continue
            }
            let isSubhead = html.group(m, 4) != nil
            var inner = HTML.unescapeAll(html.group(m, 2) ?? html.group(m, 4) ?? html.group(m, 5) ?? "")
            let posts: [Run] = SocialPost.all(in: inner).map { Run($0) }
            if !posts.isEmpty {
                inner = Pattern.post.removed(from: Pattern.script.removed(from: inner))
            }
            var r = Pattern.embed.firstMatch(inner) != nil ? [] : runs(inner)
            let text = r.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty || Pattern.separator.wholeMatch(text) {
                // A post goes with the paragraph before it; one before any, with the first.
                if paras.isEmpty { opening += posts } else { paras[paras.count - 1] += posts }
                continue
            }
            if isSubhead {
                for k in r.indices { r[k].subhead = true }
            }
            paras.append(paras.isEmpty ? opening + r + posts : r + posts)
        }
        if paras.isEmpty, !opening.isEmpty { paras = [opening] }
        let words = paras.reduce(0) { $0 + plain($1).split(whereSeparator: \.isWhitespace).count }
        return Parsed(item: item, section: section, sub: sub, paras: paras, images: images, words: words,
                      titleWords: titleWords(HTML.unescape(item.title)), published: date(item.pubDate))
    }

    static func story(_ s: Parsed, all: [Parsed], year: Int, wide: Bool = false, index: [String: Int]? = nil) -> Story {
        var photos: [Photo] = []
        var images = s.images
        if images.isEmpty, !s.item.mediaURL.isEmpty {
            // The caption usually ends with the full credit in parentheses; if not, the credit comes separately.
            let cap = s.item.mediaCaption, credit = s.item.mediaCredit
            let alt = credit.isEmpty || Pattern.credit.firstMatch(cap) != nil ? cap : "\(cap) (\(credit))"
            images = [(src: s.item.mediaURL, alt: alt, width: 0, height: 0, at: 0)]
        }
        for im in images.prefix(3) where !im.src.isEmpty {
            let (cap, credit) = splitCaption(im.alt)
            let known = im.width > 0 && im.height > 0
            photos.append(Photo(src: im.src, width: known ? im.width : 1600, height: known ? im.height : 1067,
                                kind: .scene, caption: cap, credit: credit, at: im.at))
        }
        let (card, paras, byline) = authorCard(s.item.creator, paras: s.paras)
        let bk = breaks(photos.map(\.at), paras.count)
        photos = Array(photos.prefix(bk.count))
        return Story(
            id: s.item.link,
            kicker: label(s.section, s.sub),
            title: HTML.unescape(s.item.title).trimmingCharacters(in: .whitespacesAndNewlines),
            dek: HTML.unescape(s.item.description.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression))
                .trimmingCharacters(in: .whitespacesAndNewlines),
            byline: byline,
            link: s.item.link,
            mins: max(1, Int((Double(s.words) / 230).rounded())),
            tone: tone(s),
            imgs: photos,
            paras: paras,
            breaks: bk,
            author: card,
            related: related(s, all: all, year: year, wide: wide, index: index),
            published: date(s.item.pubDate),
            sections: s.item.sections,
            tags: s.item.tags)
    }

    /// How far adn.com can publish past the homepage feed's last build before the feed counts as stopped: it's
    /// rebuilt every few minutes. On Dec. 16, 2026 it stopped, and three days later the editions still led with
    /// its stories, "top stories" from three days before (the owner, Dec. 19, feedback #144–#146: "This story is
    /// old, I've seen it a few times").
    public static let stoppedAfter: TimeInterval = 6 * 3600

    /// When the feed was last built: its channel's `lastBuildDate`; nil if it doesn't say.
    public static func builtAt(_ data: Data) -> Date? {
        let head = String(decoding: data.prefix(16_384), as: UTF8.self)
        guard let open = head.range(of: "<lastBuildDate>"),
              let close = head.range(of: "</lastBuildDate>", range: open.upperBound..<head.endIndex) else { return nil }
        return date(String(head[open.upperBound..<close.lowerBound]))
    }

    /// The homepage feed has stopped: adn.com's newest story (`latest`, adn.com's latest stories) came out more
    /// than `stoppedAfter` after the feed was last built (`built`, or else its own newest story). A quiet night,
    /// when nothing new comes out, doesn't count; nor does a feed with no dates, or no latest stories to compare.
    public static func stopped(built: Date?, homepage: [Story], latest: [Story]) -> Bool {
        guard let last = built ?? homepage.compactMap(\.published).max(),
              let newest = latest.compactMap(\.published).max() else { return false }
        return newest.timeIntervalSince(last) > stoppedAfter
    }

    /// The feed's dates: "Mon, 07 Dec 2026 23:27:46 +0000" (RFC 822, with or without the day's name, a zone
    /// name or an offset).
    static func date(_ text: String) -> Date? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        for format in ["EEE, dd MMM yyyy HH:mm:ss Z", "EEE, dd MMM yyyy HH:mm:ss zzz", "dd MMM yyyy HH:mm:ss Z",
                       "EEE, dd MMM yyyy HH:mm Z"] {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone(secondsFromGMT: 0)
            f.dateFormat = format
            if let d = f.date(from: t) { return d }
        }
        return nil
    }

    /// Section and subsection from the story's address: adn.com/alaska-news/anchorage/2026/12/04/... gives
    /// ("alaska-news", "anchorage"); adn.com/politics/2026/... gives ("politics", "").
    static func sections(_ link: String) -> (String, String) {
        guard let r = link.range(of: "adn.com/") else { return ("", "") }
        let parts = link[r.upperBound...].split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        let section = parts.first ?? ""
        let sub = parts.count > 1 && !parts[1].allSatisfy(\.isNumber) ? parts[1] : ""
        return (section, sub)
    }

    static let kickers: [String: String] = [
        "alaska-news/anchorage": "Anchorage", "alaska-news/": "Alaska", "alaska-news/crime-courts": "Crime & Courts",
        "politics/": "Politics", "sports/uaa-athletics": "Sports · UAA", "outdoors-adventure/iditarod": "Iditarod",
        "arts/": "Things to Do", "alaska-news/military": "Military", "alaska-news/aviation": "Aviation",
        "nation-world/": "Nation & World", "opinions/": "Opinion", "alaska-life/advice": "Life",
        // A letter to the editor says Letter, not Opinion (the owner, Dec. 11, 2026, feedback #96).
        "opinions/letters": "Letter",
        "business-economy/": "Business", "sports/national-sports": "Sports",
    ]

    /// The kicker over the headline.
    static func label(_ section: String, _ sub: String) -> String {
        if let k = kickers["\(section)/\(sub)"] ?? kickers["\(section)/"] { return k }
        return section.replacingOccurrences(of: "-", with: " ").capitalized
    }

    static func plain(_ p: [Run]) -> String { p.map(\.text).joined() }

    /// "quiet" for crime and tragedy (the photo barely moves), "lively" for sports, the outdoors and the arts,
    /// "civic" otherwise.
    static func tone(_ s: Parsed) -> String {
        let text = s.paras.map(plain).joined(separator: " ").lowercased()
        let hits = Set(Pattern.violent.matches(text).compactMap { (text as NSString).group($0, 1) })
        if s.sub == "crime-courts" || hits.count >= 3 { return "quiet" }
        return ["sports", "outdoors-adventure", "arts"].contains(s.section) ? "lively" : "civic"
    }

    /// A caption and its credit: "A moose crosses the road. (Jane Doe / ADN)" gives the credit in parentheses.
    static func splitCaption(_ alt: String) -> (String, String) {
        let alt = alt.trimmingCharacters(in: .whitespacesAndNewlines)
        let ns = alt as NSString
        guard let m = Pattern.credit.firstMatch(alt) else { return (alt, "") }
        let cap = ns.substring(to: m.range.location).trimmingCharacters(in: .whitespacesAndNewlines)
        return (cap, (ns.group(m, 1) ?? "").trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Where each photo's gap goes, as a paragraph index. The lead photo (at the top on adn.com) gets its gap
    /// after the opening, about 4 paragraphs in, sooner if the second photo is close. The rest go where
    /// adn.com has them.
    public static func breaks(_ at: [Int], _ n: Int) -> [Int] {
        var pos: [Int] = []
        for (k, given) in at.enumerated() {
            var a = given
            if k == 0 && a == 0 {
                a = at.count < 2 ? 4 : min(4, max(2, at[1] - 2))
            }
            if let last = pos.last { a = max(a, last + 2) }
            a = min(max(a, 1), max(1, n - 1))
            if let last = pos.last, a <= last { break }
            pos.append(a)
        }
        return pos
    }

    // MARK: - Bylines and the author card

    /// The byline as shown: empty when it has no letters (the feed sometimes carries placeholders like
    /// "123 123"), its spaces tidied.
    static func cleanByline(_ creator: String) -> String {
        let by = HTML.unescape(creator).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return by.contains(where: \.isLetter) ? by : ""
    }

    static func splitByline(_ by: String) -> (names: [String], outlet: String) {
        let by = cleanByline(by)
        // An editorial board writes as one author, with its own bio on adn.com (the owner, Dec. 7, 2026, feedback
        // #65): "Anchorage Daily News editorial board" isn't a news organization's byline.
        if by.range(of: "editorial board", options: .caseInsensitive) != nil { return ([by], "") }
        var parts = by.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        var outlet = ""
        if parts.count > 1, Pattern.outlet.firstMatch(parts[parts.count - 1]) != nil {
            outlet = parts.removeLast()
        } else if parts.count == 1, Pattern.outlet.firstMatch(parts[0]) != nil {
            return ([], parts[0])
        }
        let names = parts.flatMap { $0.components(separatedBy: " and ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.contains(where: \.isLetter) }
        return (names, outlet)
    }

    /// The author card, and the paragraphs without the contributors' tagline when it moved into the card.
    /// Names come from the byline; a wire story's card names the news organization; a contributor's italic
    /// tagline at the end of the piece ("Jane Doe is a teacher in Bethel.") becomes their bio, and one naming
    /// several contributors is shared out among them (`taglines`): the tagline is only in the card, not at the
    /// end of the text as well (the owner, Dec. 10, 2026, feedback #84). No card when the byline is only an
    /// organization.
    static func authorCard(_ creator: String, paras: [[Run]]) -> (AuthorCard?, [[Run]], String) {
        var paras = paras
        let (names, outlet) = splitByline(HTML.unescape(creator))
        var people = names.map { AuthorCard.Person(name: $0, org: outlet) }
        if !paras.isEmpty {
            for k in stride(from: paras.count - 1, to: max(-1, paras.count - 4), by: -1) {
                let r = paras[k]
                let t = plain(r).trimmingCharacters(in: .whitespacesAndNewlines)
                guard r.allSatisfy({ $0.italic || $0.text.trimmingCharacters(in: .whitespaces).isEmpty }) else { continue }
                let bios: [Int: String] = taglines(t, names: people.map(\.name))
                guard !bios.isEmpty, bios.keys.allSatisfy({ people[$0].bio.isEmpty }) else { continue }
                for (who, bio) in bios { people[who].bio = bio }
                let posts: [Run] = paras.remove(at: k).filter { $0.post != nil }
                if k > 0 { paras[k - 1] += posts }
                break
            }
        }
        let byline = cleanByline(creator)
        if people.isEmpty { return (nil, paras, byline) }
        return (AuthorCard(label: people.count > 1 ? "About the authors" : "About the author", people: people),
                paras, byline)
    }

    /// Each contributor's part of a tagline, by their place in `names`: the tagline starts with one of them
    /// (a title such as "Capt." before the name is fine), and each named after the first has their own part
    /// from the "; " or the sentence before their name ("Jane Doe is a teacher; and John Roe is a nurse.").
    /// Contributors named in one clause ("Jane Doe and John Roe are teachers.") share it: it's the first one's.
    /// Empty when the paragraph doesn't start with a contributor.
    static func taglines(_ text: String, names: [String]) -> [Int: String] {
        let t = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        var found: [(who: Int, at: String.Index, end: String.Index)] = names.enumerated().compactMap { i, name in
            guard !name.isEmpty, let r = t.range(of: name) else { return nil }
            return (i, r.lowerBound, r.upperBound)
        }
        found.sort { $0.at < $1.at }
        guard let first = found.first else { return [:] }
        // Before the first name, nothing but titles ("Capt.", "Lt. Col.").
        let before = t[t.startIndex..<first.at].split(separator: " ")
        guard before.count <= 3, before.allSatisfy({ $0.hasSuffix(".") && $0.count <= 6 }) else { return [:] }
        // Where each part starts: the paragraph's start, then after a "; " or a sentence's end between one name
        // and the next.
        var starts: [(who: Int, at: String.Index)] = [(first.who, t.startIndex)]
        for j in 1..<found.count {
            if let cut = lastBreak(in: t, from: found[j - 1].end, to: found[j].at) {
                starts.append((found[j].who, cut))
            }
        }
        var bios: [Int: String] = [:]
        for (j, s) in starts.enumerated() {
            let end: String.Index = j + 1 < starts.count ? starts[j + 1].at : t.endIndex
            var part = String(t[s.at..<end]).trimmingCharacters(in: .whitespaces)
            if part.lowercased().hasPrefix("and ") { part = String(part.dropFirst(4)) }
            part = part.replacingOccurrences(of: "\\s+([.,;])", with: "$1", options: .regularExpression)
            while let last = part.last, last == ";" || last == "," { part.removeLast() }
            part = part.trimmingCharacters(in: .whitespaces)
            if let last = part.last, !".!?\"”".contains(last) { part += "." }
            if !part.isEmpty { bios[s.who] = part }
        }
        return bios
    }

    /// Titles and initials that end in a period without ending a sentence.
    private static let notSentenceEnds: Set<String> = [
        "dr", "capt", "rep", "sen", "gov", "lt", "col", "sgt", "mr", "mrs", "ms", "rev", "prof", "st", "jr", "sr",
        "gen", "maj", "cmdr", "adm", "u.s", "no", "inc", "co", "ret", "dept", "ph.d",
    ]

    /// Just after the last "; " or end of a sentence (". ", "! ", "? ") in `t` between `from` and `to`.
    private static func lastBreak(in t: String, from: String.Index, to: String.Index) -> String.Index? {
        guard from < to else { return nil }
        var i = to
        while i > from {
            let prev = t.index(before: i)
            let c = t[prev]
            if c == " ", prev > from {
                let mark = t[t.index(before: prev)]
                if mark == ";" || mark == "!" || mark == "?" { return i }
                if mark == "." {
                    // The word before the period: a title or an initial doesn't end a sentence.
                    let head = t[from..<t.index(before: prev)]
                    let word = head.split(separator: " ").last.map(String.init)?.lowercased() ?? ""
                    let bare = word.trimmingCharacters(in: CharacterSet(charactersIn: "(\"“"))
                    if bare.count > 1 && !notSentenceEnds.contains(bare) { return i }
                }
            }
            i = prev
        }
        return nil
    }

    // MARK: - The Rabbit Hole

    static let stop = Set(("the a an of to in for on and at as is are be with by from after before over its it new how what why who says said will can "
        // Words in headlines on every subject: matched, they'd tie stories with nothing else in common, more
        // so with the section feeds' weeks of stories.
        + "your this that these those time more most than about into their there they them have been were could would "
        + "first year years week weeks people photos watch letter letters opinion editorial")
        .split(separator: " ").map(String.init))

    /// Words in many of adn.com's headlines that still say something about the subject: half a word's weight.
    static let common: Set<String> = ["alaska", "alaskan", "alaskans", "anchorage", "trump", "administration"]

    static func titleWords(_ t: String) -> Set<String> {
        let lower = t.lowercased()
        return Set(Pattern.word.matches(lower).compactMap { (lower as NSString).group($0, 0) }.filter { $0.count > 3 })
    }

    /// Stories to read next: first what the reporter linked in the story (newest first, the story's own
    /// subsection first), then stories on the same subject in today's feed and the section feeds; with neither,
    /// the latest in the story's own subsection (or, with none, its section), saying there's nothing more on the
    /// subject (feedback #73 and #79: "More in Alaska" was the section's first three stories, on other things).
    /// A story the phone has (in today's feed or a section feed) opens in the app.
    ///
    /// `wide`: `all` has the section feeds' stories too (about four weeks of each section), so "nothing more on
    /// this" is about lately, not today. `index`: each story's place in `all`, by its address without the last
    /// slash.
    static func related(_ s: Parsed, all: [Parsed], year: Int, wide: Bool = false, index: [String: Int]? = nil) -> Related {
        let trimmed = trimmedLink
        func meta(_ link: String) -> String {
            let (sec, sub) = sections(link)
            let date = dateOf(link, year: year)
            return date.isEmpty ? label(sec, sub) : "\(label(sec, sub)) · \(date)"
        }
        var seen: Set<String> = [trimmed(s.item.link)]
        var linked: [(item: Related.Item, date: String, same: Bool, order: Int)] = []
        for p in s.paras {
            for r in p where !r.link.isEmpty {
                let h = trimmed(String(r.link.split(separator: "?", omittingEmptySubsequences: false).first ?? ""))
                guard Pattern.storyLink.firstMatch(h + "/") != nil, !seen.contains(h), !h.contains("guidelines") else { continue }
                seen.insert(h)
                let hit: Parsed?
                if let index {
                    hit = index[h].map { all[$0] }
                } else {
                    hit = all.first { trimmed($0.item.link) == h }
                }
                let (sec, sub) = sections(h + "/")
                // Not in today's feed: a title from its address, or else the link's own words in the story
                // (feedback #31); with neither, it's left out.
                var title: String = hit.map { HTML.unescape($0.item.title) } ?? slugTitle(h)
                if title.isEmpty { title = linkWords(r.text) }
                guard !title.isEmpty else { continue }
                let date = Pattern.date.firstMatch(h + "/").flatMap { ((h + "/") as NSString).group($0, 1) } ?? ""
                linked.append((Related.Item(title: title, meta: meta(h + "/"), href: hit?.item.link ?? h + "/", why: "link",
                                            id: hit?.item.link ?? ""),
                               date, !s.sub.isEmpty && sec == s.section && sub == s.sub, linked.count))
            }
        }
        linked.sort { a, b in
            if a.same != b.same { return a.same }
            if a.date != b.date { return a.date > b.date }
            return a.order < b.order
        }
        var out = linked.prefix(3).map(\.item)
        let tw = s.titleWords.subtracting(stop)
        var candidates: [(score: Double, x: Parsed, order: Int)] = []
        for (k, x) in all.enumerated() where !seen.contains(trimmed(x.item.link)) {
            var score = !x.sub.isEmpty && x.sub == s.sub && x.section == s.section ? 2.0 : 0
            for w in tw.intersection(x.titleWords) { score += common.contains(w) ? 0.5 : 1.5 }
            if score >= 3 { candidates.append((score, x, k)) }
        }
        candidates.sort { $0.score != $1.score ? $0.score > $1.score : $0.order < $1.order }
        for c in candidates where out.count < 3 {
            out.append(Related.Item(title: HTML.unescape(c.x.item.title), meta: meta(c.x.item.link), href: c.x.item.link,
                                    why: "topic", id: c.x.item.link))
        }
        var head = "Keep reading"
        if out.isEmpty {
            let others: [Parsed] = newestFirst(all.filter { $0.section == s.section && $0.item.link != s.item.link })
            let mine: [Parsed] = s.sub.isEmpty ? [] : others.filter { $0.sub == s.sub }
            head = "Nothing more on this \(wide ? "lately" : "today"). The latest in "
                + (mine.isEmpty ? label(s.section, "") : label(s.section, s.sub))
            out = (mine.isEmpty ? others : mine).prefix(3).map {
                Related.Item(title: HTML.unescape($0.item.title), meta: meta($0.item.link), href: $0.item.link,
                             why: "section", id: $0.item.link)
            }
        }
        return Related(head: head, items: out)
    }

    static let months = ["Jan.", "Feb.", "Mar.", "Apr.", "May", "Jun.", "Jul.", "Aug.", "Sep.", "Oct.", "Nov.", "Dec."]

    /// The day in a story's address (adn.com/alaska-news/2026/12/04/…), at noon UTC; nil if it has none.
    public static func addressDay(_ link: String) -> Date? {
        guard let m = Pattern.dateParts.firstMatch(link) else { return nil }
        let ns = link as NSString
        guard let y = Int(ns.group(m, 1) ?? ""), let mo = Int(ns.group(m, 2) ?? ""), let d = Int(ns.group(m, 3) ?? "")
        else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: 12))
    }

    /// "Dec. 4" from a story's address, with the year when it isn't this year.
    static func dateOf(_ link: String, year: Int) -> String {
        guard let m = Pattern.dateParts.firstMatch(link) else { return "" }
        let ns = link as NSString
        guard let y = Int(ns.group(m, 1) ?? ""), let mo = Int(ns.group(m, 2) ?? ""), let d = Int(ns.group(m, 3) ?? ""),
              (1...12).contains(mo) else { return "" }
        return "\(months[mo - 1]) \(d)" + (y == year ? "" : ", \(y)")
    }

    static let proper: Set<String> = ["anchorage", "alaska", "alaskans", "alaskan", "iditarod", "assembly", "juneau",
                                      "fairbanks", "senate", "legislature", "bristol", "bay", "kenai", "mat-su", "nome",
                                      "bethel", "kodiak", "dec", "nov"]
    static let acronyms: Set<String> = ["epa", "uaa", "uaf", "faa", "ceo", "us", "apd", "gop", "nfl", "nba"]
    static let contractions = ["heres": "here's", "whats": "what's", "dont": "don't", "cant": "can't", "wont": "won't",
                               "isnt": "isn't", "doesnt": "doesn't", "theyre": "they're", "youre": "you're"]

    /// A readable title from a story's address, for links to stories the app doesn't have: its slug, which
    /// follows the date on today's adn.com (/section/2026/12/03/the-slug/) and comes before it on the old site
    /// (/section/article/the-slug/2013/03/14/, feedback #31). The section (the path's first part, which can have
    /// a hyphen too) is never the slug. Empty if the address has no slug.
    static func slugTitle(_ url: String) -> String {
        let path: String = URL(string: url)?.path ?? url
        let parts: [String] = path.split(separator: "/").dropFirst().map(String.init)
        guard let slug = parts.last(where: { $0.contains("-") && $0.contains(where: \.isLetter) }) else { return "" }
        return slug.split(separator: "-").enumerated().map { (i, part) -> String in
            let w = contractions[String(part)] ?? String(part)
            if acronyms.contains(w) { return w.uppercased() }
            if proper.contains(w) || i == 0 { return w.prefix(1).uppercased() + w.dropFirst() }
            return w
        }.joined(separator: " ")
    }

    /// A link's words in the story, as a title: three words or more, the first capitalized; else empty.
    static func linkWords(_ text: String) -> String {
        let t: String = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        guard t.split(separator: " ").count >= 3 else { return "" }
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    // MARK: - Runs

    /// Paragraph HTML to runs: links, bold and italics kept; other tags dropped; spaces collapsed.
    public static func runs(_ html: String) -> [Run] {
        var out: [Run] = []
        var href = "", bold = 0, italic = 0
        func add(_ raw: String) {
            let text = raw.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            guard !text.isEmpty else { return }
            if let last = out.last, last.link == href, last.bold == (bold > 0), last.italic == (italic > 0) {
                out[out.count - 1].text += text
            } else {
                out.append(Run(text, link: href, bold: bold > 0, italic: italic > 0))
            }
        }
        let ns = html as NSString
        var pos = 0
        for m in Pattern.token.matches(html) {
            add(ns.substring(with: NSRange(location: pos, length: m.range.location - pos)))
            pos = m.range.location + m.range.length
            let close = (ns.group(m, 1) ?? "") == "/"
            switch (ns.group(m, 2) ?? "").lowercased() {
            case "a":
                if close {
                    href = ""
                } else {
                    let attrs = ns.group(m, 3) ?? ""
                    let a = attrs as NSString
                    let found = Pattern.hrefDouble.firstMatch(attrs) ?? Pattern.hrefSingle.firstMatch(attrs)
                    href = found.flatMap { a.group($0, 1) }?.trimmingCharacters(in: .whitespaces) ?? ""
                }
            case "b", "strong": bold += close ? -1 : 1
            case "i", "em": italic += close ? -1 : 1
            case "br": add(" ")
            default: break
            }
        }
        add(ns.substring(from: pos))
        if !out.isEmpty {
            out[0].text = String(out[0].text.drop(while: \.isWhitespace))
            var last = out[out.count - 1].text
            while last.last?.isWhitespace == true { last.removeLast() }
            out[out.count - 1].text = last
        }
        return out.filter { !$0.text.isEmpty }
    }
}

// MARK: - Patterns

/// A regular expression, compiled once.
struct Pattern: @unchecked Sendable {
    let re: NSRegularExpression

    init(_ pattern: String, _ options: NSRegularExpression.Options = []) {
        // The patterns are fixed in the code: a bad one is a programming error.
        re = try! NSRegularExpression(pattern: pattern, options: options)
    }

    func matches(_ s: String) -> [NSTextCheckingResult] {
        re.matches(in: s, range: NSRange(location: 0, length: (s as NSString).length))
    }

    func firstMatch(_ s: String) -> NSTextCheckingResult? {
        re.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length))
    }

    /// The text without its matches.
    func removed(from s: String) -> String {
        re.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length), withTemplate: "")
    }

    func wholeMatch(_ s: String) -> Bool {
        guard let m = firstMatch(s) else { return false }
        return m.range.location == 0 && m.range.length == (s as NSString).length
    }

    static let block = Pattern(#"<img ([^>]+?)/?>|<p>(.*?)</p>|<h([2-4])>(.*?)</h\3>|("# + quotedPost + ")",
                               [.dotMatchesLineSeparators])
    /// A post from X or Instagram as adn.com's code has it, a quote, escaped (between a feed's paragraphs) or not.
    static let quotedPost = #"(?:&lt;|<)blockquote\s(?:(?!&gt;|>).)*?(?:twitter-tweet|twitter-video|instagram-media).*?"#
        + #"(?:&lt;|<)/blockquote\s*(?:&gt;|>)"#
    static let post = Pattern(quotedPost, [.dotMatchesLineSeparators, .caseInsensitive])
    static let script = Pattern(#"<\s*script\b.*?<\s*/\s*script\s*>"#, [.dotMatchesLineSeparators, .caseInsensitive])
    static let xPost = Pattern(#"<a\s[^>]*?href\s*=\s*["']https?://(?:www\.|mobile\.)?(?:twitter|x)\.com/(\w{1,20})/status(?:es)?/(\d{1,25})[^>]*>(.*?)</a>"#,
                               [.dotMatchesLineSeparators, .caseInsensitive])
    static let instagramPost = Pattern(#"https?://(?:www\.)?instagram\.com/(?:[\w.]+/)?(p|reel|tv)/([\w-]+)"#)
    static let postWords = Pattern(#"<p\b[^>]*>(.*?)</p>"#, [.dotMatchesLineSeparators, .caseInsensitive])
    static let postPicture = Pattern(#"\s*(?:https?://)?pic\.(?:twitter|x)\.com/\w+\s*$"#)
    static let postedBy = Pattern(#"^[—–-]?\s*(.*?)\s*\(@(\w+)\)"#)
    static let sharedBy = Pattern(#"shared by\s+(.*?)\s*\(@([\w.]+)\)"#, [.dotMatchesLineSeparators])
    static let attribute = Pattern(#"(\w+)="([^"]*)""#)
    static let embed = Pattern(#"<\s*(script|iframe|form|noscript|style)\b|<div[^>]*class="_form"#, [.caseInsensitive])
    static let token = Pattern(#"<(/?)(a|b|strong|i|em|br)\b([^>]*)>|<[^>]+>"#, [.caseInsensitive])
    static let hrefDouble = Pattern(#"href\s*=\s*"([^"]*)""#)
    static let hrefSingle = Pattern(#"href\s*=\s*'([^']*)'"#)
    static let separator = Pattern(#"[-–—_*\s]+"#)
    static let credit = Pattern(#"\(([^()]*)\)\s*$"#)
    static let violent = Pattern(#"\b(killed|died|death|dead|murder\w*|shooting|shot|homicide|fatal|execution|assault|rape|manslaughter|victim\w*)\b"#)
    /// News services whose stories adn.com runs: national news, after the paper's own.
    static let wire = Pattern(#"Associated Press|Washington Post|New York Times|Bloomberg|Reuters|Wall Street Journal|Los Angeles Times"#, [.caseInsensitive])
    static let outlet = Pattern(#"Associated Press|Washington Post|New York Times|Alaska Beacon|Bloomberg|Reuters|Wall Street Journal|Los Angeles Times|Special to|Daily News|Public Media"#, [.caseInsensitive])
    static let storyLink = Pattern(#"^https://www\.adn\.com/.+/\d{4}/\d{2}/\d{2}/"#)
    static let date = Pattern(#"/(\d{4}/\d{2}/\d{2})/"#)
    static let dateParts = Pattern(#"/(\d{4})/(\d{2})/(\d{2})/"#)
    static let word = Pattern(#"[a-z]+"#)
}

extension NSString {
    /// A capture group's text, or nil when the group didn't take part in the match.
    func group(_ m: NSTextCheckingResult, _ i: Int) -> String? {
        guard i < m.numberOfRanges else { return nil }
        let r = m.range(at: i)
        return r.location == NSNotFound ? nil : substring(with: r)
    }
}

// MARK: - HTML entities

enum HTML {
    static let entity = Pattern(#"&(#[0-9]{1,7}|#[xX][0-9a-fA-F]{1,6}|[A-Za-z][A-Za-z0-9]{1,31});"#)

    static let named: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{A0}",
        "ndash": "–", "mdash": "—", "lsquo": "‘", "rsquo": "’", "sbquo": "‚", "ldquo": "“", "rdquo": "”",
        "bdquo": "„", "hellip": "…", "bull": "•", "middot": "·", "prime": "′", "Prime": "″", "laquo": "«",
        "raquo": "»", "copy": "©", "reg": "®", "trade": "™", "deg": "°", "times": "×", "divide": "÷",
        "frac12": "½", "frac14": "¼", "frac34": "¾", "cent": "¢", "pound": "£", "euro": "€", "yen": "¥",
        "sect": "§", "para": "¶", "ensp": "\u{2002}", "emsp": "\u{2003}", "thinsp": "\u{2009}", "shy": "\u{AD}",
        "zwj": "\u{200D}", "zwnj": "\u{200C}", "iexcl": "¡", "iquest": "¿", "plusmn": "±", "micro": "µ",
        "aacute": "á", "agrave": "à", "acirc": "â", "auml": "ä", "atilde": "ã", "aring": "å", "aelig": "æ",
        "ccedil": "ç", "eacute": "é", "egrave": "è", "ecirc": "ê", "euml": "ë", "iacute": "í", "igrave": "ì",
        "icirc": "î", "iuml": "ï", "ntilde": "ñ", "oacute": "ó", "ograve": "ò", "ocirc": "ô", "ouml": "ö",
        "otilde": "õ", "oslash": "ø", "uacute": "ú", "ugrave": "ù", "ucirc": "û", "uuml": "ü", "yacute": "ý",
        "yuml": "ÿ", "szlig": "ß", "Aacute": "Á", "Agrave": "À", "Acirc": "Â", "Auml": "Ä", "Atilde": "Ã",
        "Aring": "Å", "Ccedil": "Ç", "Eacute": "É", "Egrave": "È", "Ecirc": "Ê", "Iacute": "Í", "Ntilde": "Ñ",
        "Oacute": "Ó", "Ouml": "Ö", "Oslash": "Ø", "Uacute": "Ú", "Uuml": "Ü",
    ]

    /// Entities decoded once, as `html.unescape` does: numeric and the common named ones. Unknown names stay.
    static func unescape(_ s: String) -> String {
        guard s.contains("&") else { return s }
        let ns = s as NSString
        var out = ""
        var pos = 0
        for m in entity.matches(s) {
            out += ns.substring(with: NSRange(location: pos, length: m.range.location - pos))
            pos = m.range.location + m.range.length
            let name = ns.group(m, 1) ?? ""
            if name.hasPrefix("#") {
                let digits = name.dropFirst()
                let value = digits.first == "x" || digits.first == "X"
                    ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
                if let value, value != 0, let scalar = Unicode.Scalar(value) {
                    out.unicodeScalars.append(scalar)
                } else {
                    out += "\u{FFFD}"
                }
            } else if let v = named[name] {
                out += v
            } else {
                out += ns.substring(with: m.range)
            }
        }
        out += ns.substring(from: pos)
        return out
    }

    /// The feed escapes a story's own markup inside each paragraph, sometimes twice ("A&amp;amp;M"): decode
    /// until it stops changing, at most three times.
    static func unescapeAll(_ s: String) -> String {
        var s = s
        for _ in 0..<3 {
            let t = unescape(s)
            if t == s { break }
            s = t
        }
        return s
    }
}

// MARK: - XML

/// Reads the RSS items. Element names are as written (`content:encoded`), and CDATA counts as text.
final class RSSReader: NSObject, XMLParserDelegate {
    var items: [ADNFeed.Item] = []
    var sawChannel = false
    private var current: ADNFeed.Item?
    private var text = ""
    private var mediaCount = 0
    private var categoryDomain = ""

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        switch elementName {
        case "channel":
            sawChannel = true
        case "item":
            current = ADNFeed.Item()
            mediaCount = 0
        case "category":
            categoryDomain = attributeDict["domain"] ?? ""
        case "media:content":
            mediaCount += 1
            if mediaCount == 1, current != nil, (attributeDict["medium"] ?? "image") == "image" {
                current?.mediaURL = attributeDict["url"] ?? ""
            }
        default:
            break
        }
        text = ""
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        text += String(decoding: CDATABlock, as: UTF8.self)
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        guard current != nil else { return }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch elementName {
        case "item":
            if let item = current, !item.link.isEmpty { items.append(item) }
            current = nil
        case "title": current?.title = value
        case "link": current?.link = value
        case "description": current?.description = value
        case "dc:creator": current?.creator = value
        case "pubDate": current?.pubDate = value
        case "content:encoded": current?.encoded = text
        case "media:description": if mediaCount == 1 { current?.mediaCaption = value }
        case "media:credit": if mediaCount == 1 { current?.mediaCredit = value }
        case "category":
            if value.isEmpty { break }
            if categoryDomain == "section" {
                if value.hasPrefix("/"), current?.sections.contains(value) == false { current?.sections.append(value) }
            } else if current?.tags.contains(value) == false {
                current?.tags.append(value)
            }
        default: break
        }
        text = ""
    }
}
