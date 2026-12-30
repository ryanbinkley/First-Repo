import Foundation

/// One story as the app shows it, in the format the story engine writes
/// (`docs/adn-app/story-engine/editions.py`). Decoding is forgiving: a missing field takes a default,
/// so the engine can add fields without breaking older builds.
public struct Story: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    /// The section label above the headline ("Anchorage", "Sports").
    public var kicker: String
    public var title: String
    /// The summary under the headline on the edition card.
    public var dek: String
    public var byline: String
    /// The story's page on adn.com.
    public var link: String
    /// Reading time in minutes.
    public var mins: Int
    /// "quiet" (obituaries, tragedies: the photo barely moves), "civic" or "lively".
    public var tone: String
    public var imgs: [Photo]
    /// The story's text: paragraphs, each a list of runs.
    public var paras: [[Run]]
    /// Where the story's text is broken by its photos' gaps: after this many paragraphs, one per photo.
    public var breaks: [Int]
    public var author: AuthorCard?
    public var related: Related
    /// When adn.com first published it (the feed's `pubDate`); nil when unknown.
    public var published: Date?
    /// Every section it's published to on adn.com, as paths ("/sports/high-school-sports"), its own first; a
    /// story is often in more than the one its address names. Empty when unknown: adn.com's feeds leave them
    /// out, and they come from ADN's content API by way of the story service (`StoryTopics`).
    public var sections: [String]
    /// The editors' tags, which mark running events and series ("2026 elections", a column's name), not topics,
    /// and which only some stories have (ADN, Dec. 15, 2026). From the content API, as `sections`.
    public var tags: [String]

    public var isQuiet: Bool { tone == "quiet" }

    public init(id: String, kicker: String = "", title: String, dek: String = "", byline: String = "",
                link: String = "", mins: Int = 0, tone: String = "civic", imgs: [Photo] = [],
                paras: [[Run]] = [], breaks: [Int] = [], author: AuthorCard? = nil,
                related: Related = Related(), published: Date? = nil, sections: [String] = [], tags: [String] = []) {
        self.id = id
        self.kicker = kicker
        self.title = title
        self.dek = dek
        self.byline = byline
        self.link = link
        self.mins = mins
        self.tone = tone
        self.imgs = imgs
        self.paras = paras
        self.breaks = breaks
        self.author = author
        self.related = related
        self.published = published
        self.sections = sections
        self.tags = tags
    }

    private enum CodingKeys: String, CodingKey {
        case id, kicker, title, dek, byline, link, mins, tone, imgs, paras, breaks, author, related, published
        case sections, tags
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        kicker = try c.decodeIfPresent(String.self, forKey: .kicker) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        dek = try c.decodeIfPresent(String.self, forKey: .dek) ?? ""
        byline = try c.decodeIfPresent(String.self, forKey: .byline) ?? ""
        link = try c.decodeIfPresent(String.self, forKey: .link) ?? ""
        mins = try c.decodeIfPresent(Int.self, forKey: .mins) ?? 0
        tone = try c.decodeIfPresent(String.self, forKey: .tone) ?? "civic"
        imgs = try c.decodeIfPresent([Photo].self, forKey: .imgs) ?? []
        paras = try c.decodeIfPresent([[Run]].self, forKey: .paras) ?? []
        breaks = try c.decodeIfPresent([Int].self, forKey: .breaks) ?? []
        author = try c.decodeIfPresent(AuthorCard.self, forKey: .author)
        related = try c.decodeIfPresent(Related.self, forKey: .related) ?? Related()
        published = (try? c.decodeIfPresent(Date.self, forKey: .published)) ?? nil
        sections = (try? c.decodeIfPresent([String].self, forKey: .sections)) ?? []
        tags = (try? c.decodeIfPresent([String].self, forKey: .tags)) ?? []
    }
}

/// A story's sections and tags (`Story.sections`, `Story.tags`), from ADN's content API by way of the story
/// service, which the phone asks about the stories in its feed. ADN offered to put the tags in the feeds, or to
/// build a feed from the content API; the owner, Dec. 15, 2026: "if we can get the same info without him having
/// to build something, then let's just do that".
public struct StoryTopics: Codable, Hashable, Sendable {
    public var sections: [String]
    public var tags: [String]

    public init(sections: [String] = [], tags: [String] = []) {
        self.sections = sections
        self.tags = tags
    }

    /// The story service's answer's `topics`, `{"topics": {address: {"sections": […], "tags": […]}}}`, by address
    /// (as `Video.address` writes it). Empty if it has none or can't be read.
    public static func parse(_ data: Data) -> [String: StoryTopics] {
        struct Answer: Decodable { var topics: [String: StoryTopics]? }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else { return [:] }
        return (answer.topics ?? [:]).filter { !$0.value.sections.isEmpty || !$0.value.tags.isEmpty }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sections = ((try? c.decodeIfPresent([String].self, forKey: .sections)) ?? []).filter { $0.hasPrefix("/") }
        tags = (try? c.decodeIfPresent([String].self, forKey: .tags)) ?? []
    }
}

extension Story {
    /// The story with these sections and tags, where it has none of its own.
    public func with(_ topics: StoryTopics?) -> Story {
        guard let topics else { return self }
        var s = self
        if s.sections.isEmpty { s.sections = topics.sections }
        if s.tags.isEmpty { s.tags = topics.tags }
        return s
    }
}

extension Story {
    /// When it was published, as adn.com says it on a story ("Published 3 hours ago"), for the edition card;
    /// a story more than a day old gives its date ("Published Dec. 6"). The owner, Dec. 8, 2026: "since this is
    /// an edition based product, let's just go with the original publish date", in adn.com's relative style.
    public func publishedLine(now: Date = Date(), calendar: Calendar = .current) -> String? {
        guard let published else { return nil }
        return "Published " + Self.ago(published, now: now, calendar: calendar)
    }

    /// "just now", "1 minute ago", "5 hours ago", or a date in AP style: "Dec. 6", "Sept. 30, 2025".
    static func ago(_ date: Date, now: Date, calendar: Calendar) -> String {
        let seconds: Double = now.timeIntervalSince(date)
        if seconds < 60 { return "just now" }
        if seconds < 3600 {
            let m = Int(seconds / 60)
            return m == 1 ? "1 minute ago" : "\(m) minutes ago"
        }
        if seconds < 86_400 {
            let h = Int(seconds / 3600)
            return h == 1 ? "1 hour ago" : "\(h) hours ago"
        }
        let months = ["Jan.", "Feb.", "March", "April", "May", "June", "July", "Aug.", "Sept.", "Oct.", "Nov.", "Dec."]
        let d = calendar.dateComponents([.year, .month, .day], from: date)
        let month: String = months[max(0, min(11, (d.month ?? 1) - 1))]
        let day: String = "\(month) \(d.day ?? 1)"
        return d.year == calendar.component(.year, from: now) ? day : "\(day), \(d.year ?? 0)"
    }
}

/// A run of story text: plain, bold, italic, a link, or a subhead. Or, with no text, a post from X or Instagram.
public struct Run: Codable, Hashable, Sendable {
    public var text: String
    /// The link's address, or empty.
    public var link: String
    public var bold: Bool
    public var italic: Bool
    /// The paragraph is a subhead.
    public var subhead: Bool
    /// A post the story carries here. A build from before them reads this as a run with no text.
    public var post: SocialPost?

    public init(_ text: String, link: String = "", bold: Bool = false, italic: Bool = false, subhead: Bool = false) {
        self.text = text
        self.link = link
        self.bold = bold
        self.italic = italic
        self.subhead = subhead
    }

    public init(_ post: SocialPost) {
        self.init("")
        self.post = post
    }

    private enum CodingKeys: String, CodingKey {
        case text = "t", link = "href", bold = "b", italic = "i", subhead = "sub", post
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        link = try c.decodeIfPresent(String.self, forKey: .link) ?? ""
        bold = try c.decodeIfPresent(Bool.self, forKey: .bold) ?? false
        italic = try c.decodeIfPresent(Bool.self, forKey: .italic) ?? false
        subhead = try c.decodeIfPresent(Bool.self, forKey: .subhead) ?? false
        post = (try? c.decodeIfPresent(SocialPost.self, forKey: .post)) ?? nil
    }
}

/// A photo, with what the analysis step found in it (see `analyze3.py`): a region of interest to keep
/// in view, and for photos of people, the subject to put in the middle of the screen.
public struct Photo: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        /// People: the photo is framed on its subject.
        case subject
        /// No faces: the photo is framed on its salient region.
        case scene
    }

    public var src: String
    public var width: Double
    public var height: Double
    public var kind: Kind
    /// The region to keep in view, as fractions of the photo: [left, top, right, bottom].
    public var roi: [Double]
    /// A texture (a city from the air, a crowd) that can fill the screen.
    public var fill: Bool
    /// The anchor to put in the middle of the screen: one face, or a group's middle (fractions).
    public var anchorX: Double?
    public var anchorY: Double?
    /// A group's main person, used when the group is too wide for the screen (fractions).
    public var mainX: Double?
    public var mainY: Double?
    /// A group's width (fraction of the photo), and whether the photo has one person alone.
    public var groupWidth: Double
    public var solo: Bool
    public var caption: String
    public var credit: String
    /// The paragraph this photo sits after on adn.com.
    public var at: Int
    /// Why the photo is framed as it is: what the analysis found and decided (`PhotoAnalysis`), for feedback.
    public var why: [String]
    /// A map, chart or diagram: shown whole, however small (the owner, Dec. 5, 2026).
    public var whole: Bool
    /// People, animals or the main object, to keep whole on the screen ([left, top, right, bottom] fractions;
    /// empty if none), and what they are ("the people", "the dog"…), for the reasons.
    public var keep: [Double]
    public var keepLabel: String
    /// A bigger, surer object is beside the one to keep: on the iPad, a story isn't moved for it (feedback #173).
    public var outdone = false
    /// The people's heads, which the screen's sides mustn't cut in half (the owner, Dec. 5, 2026): each from
    /// left to right, as fractions of the width, one after the other ([x0, x1, x0, x1, …]).
    public var heads: [Double]
    /// Big lettering, which the screen's sides mustn't cut in the middle of a word (feedback #28): each line
    /// from left to right, as fractions of the width ([x0, x1, x0, x1, …]).
    public var letters: [Double]
    /// The people in a crowd too many to keep whole (feedback #170): each from left to right, as fractions of the
    /// width ([x0, x1, x0, x1, …]). The photo is centered on the most of them that fit whole on the screen.
    public var crowd: [Double]
    /// No photo break in the story for it: a stock image (iStock and the like), or one with nothing in it to frame.
    public var abstract: Bool
    /// The picture inside plain bars that are part of the file (a photo padded to another shape, feedback
    /// #11): framed as the photo, the bars left out ([left, top, right, bottom] fractions; empty if none).
    public var content: [Double]
    /// A grid of portraits: the main person's own picture in it, which the edition shows alone and larger
    /// (the owner, Dec. 5, 2026, feedback #9), and the part of it to keep in view, their head and shoulders
    /// (fractions of the whole photo; empty if none). The story fades to the whole grid.
    public var cell: [Double]
    public var cellRegion: [Double]
    /// The top of the main person's head (a fraction of the height), for the room above it (the owner, Dec. 6,
    /// 2026, feedback #43 and #44); nil if there's no one to give it to, or their head is already cut by the
    /// photo's own top edge.
    public var headTop: Double?
    /// The bottom of the lowest face among the main people (their chin, a fraction of the height): no one's face
    /// goes under the card (the owner, Dec. 7, 2026, feedback #69). Nil if there's no one.
    public var chin: Double?
    /// The top and bottom of the one person the photo is of, as much of them as it shows (fractions of the height;
    /// empty for anything else): in a story, they go in the middle of the open space, not only their head and
    /// shoulders (the owner, Dec. 29, 2026, feedback #179).
    public var figure: [Double] = []
    /// The person lies down or leans back, below their face what they wear (`PhotoAnalysis.below`): on the edition too,
    /// `figure` goes in the middle of the space above the card (feedback #180).
    public var lying = false
    /// Detail spread evenly over it, with something in focus in it (`fill` is off then): in a story it may come down from
    /// the top of the open space, as a texture does (feedback #184).
    public var texture = false
    /// The left and right of that one person's whole head, hair and ears included, in a close-up (fractions of the
    /// width; empty if it wasn't measured): the screen's sides don't cut it (feedback #178).
    public var wholeHead: [Double] = []
    /// Its framing set by hand, if it has one (`HandFraming`): shown instead of the automatic framing.
    public var hand: HandFraming?
    /// Its framing set by hand in a story on the iPad, where the photo fills a wider space than behind the edition
    /// and its subject goes somewhere else: a framing set in one place doesn't suit the other (the owner, Dec. 23,
    /// 2026, feedback #158: one set on the edition cut the subject off in the story). On the
    /// phone the two are alike, and `hand` serves both. Kept on the iPad it was set on, never in the feed.
    public var storyHand: HandFraming?

    public init(src: String, width: Double = 1600, height: Double = 1067, kind: Kind = .scene,
                roi: [Double] = [0.15, 0.15, 0.85, 0.85], fill: Bool = false,
                anchorX: Double? = nil, anchorY: Double? = nil, mainX: Double? = nil, mainY: Double? = nil,
                groupWidth: Double = 0, solo: Bool = false, caption: String = "", credit: String = "", at: Int = 0,
                why: [String] = [], whole: Bool = false, keep: [Double] = [], keepLabel: String = "",
                heads: [Double] = [], abstract: Bool = false, content: [Double] = [], cell: [Double] = [],
                cellRegion: [Double] = [], letters: [Double] = [], headTop: Double? = nil, hand: HandFraming? = nil,
                chin: Double? = nil, crowd: [Double] = []) {
        self.src = src
        self.width = width
        self.height = height
        self.kind = kind
        self.roi = roi
        self.fill = fill
        self.anchorX = anchorX
        self.anchorY = anchorY
        self.mainX = mainX
        self.mainY = mainY
        self.groupWidth = groupWidth
        self.solo = solo
        self.caption = caption
        self.credit = credit
        self.at = at
        self.why = why
        self.whole = whole
        self.keep = keep
        self.keepLabel = keepLabel
        self.heads = heads
        self.abstract = abstract
        self.content = content
        self.cell = cell
        self.cellRegion = cellRegion
        self.letters = letters
        self.headTop = headTop
        self.hand = hand
        self.chin = chin
        self.crowd = crowd
    }

    /// The framing set by hand for a place on the iPad: the edition's, or a story's.
    public func hand(inPadStory: Bool) -> HandFraming? { inPadStory ? storyHand : hand }

    /// Whether what's kept whole is people or an animal, and not just what stands out (a building, a truck).
    public var keepsLiving: Bool {
        keepBox != nil && !keepLabel.isEmpty && keepLabel != "what stands out" && keepLabel != Photo.mainObject
            && keepLabel != Photo.eyeScene
    }

    /// `keepLabel` for an object that stands out, with no people or animals in the photo: its focus.
    static let mainObject = "the main object"
    /// `keepLabel` for one person whose body wasn't found, kept whole as what stands out around their face (its edges
    /// are rougher than a body's: `Framing.roughOver`).
    static let personFound = "all of the person"
    /// `keepLabel` for a scene kept whole across, as far as the eye goes (a street full of signs, feedback #172).
    static let eyeScene = "where the eye goes"

    /// What to keep whole, if there's anything.
    public var keepBox: (x0: Double, y0: Double, x1: Double, y1: Double)? {
        keep.count == 4 && keep[2] > keep[0] ? (keep[0], keep[1], keep[2], keep[3]) : nil
    }

    /// The picture inside plain bars, if the photo has them.
    public var contentBox: (x0: Double, y0: Double, x1: Double, y1: Double)? { Photo.box(content) }

    /// The main person's own picture in a grid of portraits, and their head and shoulders in it.
    public var cellBox: (x0: Double, y0: Double, x1: Double, y1: Double)? { Photo.box(cell) }
    public var cellRegionBox: (x0: Double, y0: Double, x1: Double, y1: Double)? { Photo.box(cellRegion) }

    /// Four fractions as a box, if they make one.
    public static func box(_ a: [Double]) -> (x0: Double, y0: Double, x1: Double, y1: Double)? {
        a.count == 4 && a[2] > a[0] && a[3] > a[1] ? (a[0], a[1], a[2], a[3]) : nil
    }

    public var keepWhat: String { keepLabel.isEmpty ? "the subject" : keepLabel }

    /// The heads, as left and right edges.
    public var headSpans: [(x0: Double, x1: Double)] { Photo.spans(heads) }

    /// The lines of big lettering, as left and right edges.
    public var letterSpans: [(x0: Double, x1: Double)] { Photo.spans(letters) }

    /// The people in a crowd, as left and right edges.
    public var crowdSpans: [(x0: Double, x1: Double)] { Photo.spans(crowd) }

    static func spans(_ a: [Double]) -> [(x0: Double, x1: Double)] {
        stride(from: 0, to: a.count - 1, by: 2).map { (a[$0], a[$0 + 1]) }
    }

    /// The region of interest, or the middle 70% of the photo when there isn't a usable one.
    public var region: (x0: Double, y0: Double, x1: Double, y1: Double) {
        roi.count == 4 ? (roi[0], roi[1], roi[2], roi[3]) : (0.15, 0.15, 0.85, 0.85)
    }

    private enum CodingKeys: String, CodingKey {
        case src, width = "w", height = "h", kind, roi, fill, anchorX = "ax", anchorY = "ay",
             mainX = "mx", mainY = "my", groupWidth = "gw", solo, caption = "cap", credit, at, why, whole, keep,
             keepLabel, heads, abstract, content, cell, cellRegion, letters, headTop, hand, chin, crowd, outdone, figure, wholeHead, lying, texture
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        src = try c.decodeIfPresent(String.self, forKey: .src) ?? ""
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? 1600
        height = try c.decodeIfPresent(Double.self, forKey: .height) ?? 1067
        kind = (try? c.decodeIfPresent(Kind.self, forKey: .kind)) ?? .scene
        roi = try c.decodeIfPresent([Double].self, forKey: .roi) ?? [0.15, 0.15, 0.85, 0.85]
        fill = try c.decodeIfPresent(Bool.self, forKey: .fill) ?? false
        anchorX = try c.decodeIfPresent(Double.self, forKey: .anchorX)
        anchorY = try c.decodeIfPresent(Double.self, forKey: .anchorY)
        mainX = try c.decodeIfPresent(Double.self, forKey: .mainX)
        mainY = try c.decodeIfPresent(Double.self, forKey: .mainY)
        groupWidth = try c.decodeIfPresent(Double.self, forKey: .groupWidth) ?? 0
        solo = try c.decodeIfPresent(Bool.self, forKey: .solo) ?? false
        caption = try c.decodeIfPresent(String.self, forKey: .caption) ?? ""
        credit = try c.decodeIfPresent(String.self, forKey: .credit) ?? ""
        at = try c.decodeIfPresent(Int.self, forKey: .at) ?? 0
        why = try c.decodeIfPresent([String].self, forKey: .why) ?? []
        whole = try c.decodeIfPresent(Bool.self, forKey: .whole) ?? false
        keep = try c.decodeIfPresent([Double].self, forKey: .keep) ?? []
        keepLabel = try c.decodeIfPresent(String.self, forKey: .keepLabel) ?? ""
        heads = try c.decodeIfPresent([Double].self, forKey: .heads) ?? []
        abstract = try c.decodeIfPresent(Bool.self, forKey: .abstract) ?? false
        content = try c.decodeIfPresent([Double].self, forKey: .content) ?? []
        cell = try c.decodeIfPresent([Double].self, forKey: .cell) ?? []
        cellRegion = try c.decodeIfPresent([Double].self, forKey: .cellRegion) ?? []
        letters = try c.decodeIfPresent([Double].self, forKey: .letters) ?? []
        headTop = try c.decodeIfPresent(Double.self, forKey: .headTop)
        hand = try? c.decodeIfPresent(HandFraming.self, forKey: .hand)
        chin = try c.decodeIfPresent(Double.self, forKey: .chin)
        crowd = try c.decodeIfPresent([Double].self, forKey: .crowd) ?? []
        outdone = try c.decodeIfPresent(Bool.self, forKey: .outdone) ?? false
        figure = try c.decodeIfPresent([Double].self, forKey: .figure) ?? []
        wholeHead = try c.decodeIfPresent([Double].self, forKey: .wholeHead) ?? []
        lying = try c.decodeIfPresent(Bool.self, forKey: .lying) ?? false
        texture = try c.decodeIfPresent(Bool.self, forKey: .texture) ?? false
    }
}

/// The author card at the end of a story: staff headshots and bios, an opinion writer's tagline, or a
/// wire story's names and news organization.
public struct AuthorCard: Codable, Hashable, Sendable {
    public struct Person: Codable, Hashable, Sendable {
        public var name: String
        public var bio: String
        /// Headshot address, or empty.
        public var img: String
        /// Author page on adn.com, or empty.
        public var page: String
        /// News organization, for wire stories.
        public var org: String

        public init(name: String, bio: String = "", img: String = "", page: String = "", org: String = "") {
            self.name = name
            self.bio = bio
            self.img = img
            self.page = page
            self.org = org
        }

        private enum CodingKeys: String, CodingKey { case name, bio, img, page, org }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
            bio = try c.decodeIfPresent(String.self, forKey: .bio) ?? ""
            img = try c.decodeIfPresent(String.self, forKey: .img) ?? ""
            page = try c.decodeIfPresent(String.self, forKey: .page) ?? ""
            org = try c.decodeIfPresent(String.self, forKey: .org) ?? ""
        }
    }

    public var label: String
    public var people: [Person]

    public init(label: String, people: [Person]) {
        self.label = label
        self.people = people
    }
}

/// The Rabbit Hole: stories to read next.
public struct Related: Codable, Hashable, Sendable {
    public struct Item: Codable, Hashable, Sendable {
        public var title: String
        /// "Anchorage · Nov. 24"
        public var meta: String
        public var href: String
        /// Why it's here: "link" (the reporter linked it), "topic", "section".
        public var why: String
        /// The story's id when the app has it, so it opens in the app; empty otherwise.
        public var id: String

        public init(title: String, meta: String = "", href: String = "", why: String = "", id: String = "") {
            self.title = title
            self.meta = meta
            self.href = href
            self.why = why
            self.id = id
        }

        private enum CodingKeys: String, CodingKey { case title, meta, href, why, id }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
            meta = try c.decodeIfPresent(String.self, forKey: .meta) ?? ""
            href = try c.decodeIfPresent(String.self, forKey: .href) ?? ""
            why = try c.decodeIfPresent(String.self, forKey: .why) ?? ""
            id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        }
    }

    public var head: String
    public var sub: String
    public var items: [Item]

    /// With the stories the phone has since got (`story`, by address without its last slash) in place of titles made
    /// from their addresses: a story's own headline, so its names are capitalized, and it opens in the app.
    public func with(_ story: (String) -> Story?) -> Related {
        var out = self
        for k in out.items.indices where out.items[k].id.isEmpty {
            guard let s = story(ADNFeed.trimmedLink(out.items[k].href)) else { continue }
            out.items[k].title = s.title
            out.items[k].id = s.id
        }
        return out
    }

    /// What The Rabbit Hole is, under its heading: more on this story, and where from (the owner, Dec. 29, 2026:
    /// it wasn't clear what it's for). With nothing more on the story, it says so and what these are instead.
    public var reason: String {
        let why = Set(items.map(\.why))
        if why.contains("link") && why.contains("topic") { return "More on this story: its links, and recent coverage" }
        if why.contains("link") { return "More on this story: earlier coverage it links to" }
        if why.contains("topic") { return "More on this story: recent coverage of the topic" }
        if !sub.isEmpty { return sub }
        if head.isEmpty { return "Also on adn.com today" }
        // adn.com's own heading for its list isn't ours (the owner: "'Keep reading' should be Rabbit Hole").
        return head == "Keep reading" ? "Stories to read next" : head
    }

    public init(head: String = "The Rabbit Hole", sub: String = "", items: [Item] = []) {
        self.head = head
        self.sub = sub
        self.items = items
    }

    private enum CodingKeys: String, CodingKey { case head, sub, items }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        head = try c.decodeIfPresent(String.self, forKey: .head) ?? "The Rabbit Hole"
        sub = try c.decodeIfPresent(String.self, forKey: .sub) ?? ""
        items = try c.decodeIfPresent([Item].self, forKey: .items) ?? []
    }
}

/// What the story engine writes: the morning edition, "more of today", and the stories The Rabbit Hole
/// links to (`editions.json`: a list of those three lists).
public struct Feed: Hashable, Sendable {
    public var morning: [Story]
    public var moreOfToday: [Story]
    public var rabbitHole: [Story]

    public init(morning: [Story], moreOfToday: [Story] = [], rabbitHole: [Story] = []) {
        self.morning = morning
        self.moreOfToday = moreOfToday
        self.rabbitHole = rabbitHole
    }

    public init(json: Data) throws {
        let lists = try JSONDecoder().decode([[Story]].self, from: json)
        self.init(morning: lists.first ?? [],
                  moreOfToday: lists.count > 1 ? lists[1] : [],
                  rabbitHole: lists.count > 2 ? lists[2] : [])
    }

    /// Every story the app has, each once.
    public var all: [Story] {
        var seen = Set<String>()
        return (morning + moreOfToday + rabbitHole).filter { seen.insert($0.id).inserted }
    }

    public func story(_ id: String) -> Story? { all.first { $0.id == id } }

    /// Its stories with the posts of these copies of them (`Story.taking(postsOf:)`).
    public func taking(postsOf copies: [Story]) -> Feed {
        let by: [String: Story] = Dictionary(copies.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        func with(_ s: Story) -> Story { by[s.id].map { s.taking(postsOf: $0) } ?? s }
        return Feed(morning: morning.map(with), moreOfToday: moreOfToday.map(with), rabbitHole: rabbitHole.map(with))
    }

    /// With adn.com's latest stories after the homepage's, so an edition has new stories to fill it once the
    /// reader has read most of the homepage's (Dec. 11, 2026): each one not already here goes in More of Today
    /// after the homepage's when it has a photo, else where The Rabbit Hole can open it. A story with neither
    /// text nor a photo is left out, and so is the Alaska Journal's reprint of an older story (`ADNFeed.reprint`,
    /// feedback #150–#153).
    public func adding(_ more: [Story]) -> Feed {
        var seen = Set(all.map(\.id))
        var feed = self
        // The homepage's feed leaves out a story's posts from X and Instagram; adn.com's latest stories have them.
        let posts: [Story] = more.filter(\.hasPosts)
        if !posts.isEmpty { feed = feed.taking(postsOf: posts) }
        for s in more where !(s.paras.isEmpty && s.imgs.isEmpty) && !ADNFeed.reprint(s.link) && seen.insert(s.id).inserted {
            if s.imgs.isEmpty { feed.rabbitHole.append(s) } else { feed.moreOfToday.append(s) }
        }
        return feed
    }
}
