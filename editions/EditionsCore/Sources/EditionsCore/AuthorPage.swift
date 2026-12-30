import Foundation

/// Staff writers' bios and headshots, read from a story's page on adn.com. Bios rarely change and only ADN's own
/// staff have them (the owner, Dec. 6, 2026), so the phone learns each writer's the first time it sees their
/// byline, keeps it, and checks again now and then (the app's `Authors`). The page carries the byline's details
/// from ADN's publishing system, in `Fusion.globalContent`'s `credits.by`: name, bio, headshot and author page, and
/// for a writer from another newsroom, the byline as adn.com shows it ("Amy Example, The Example Times"), where the
/// feed has only the name.
public enum AuthorPage {
    /// What the phone knows of a writer.
    public struct Entry: Codable, Hashable, Sendable {
        public var person: AuthorCard.Person
        public var checked: Date
        /// The address of the story whose page it's from; nil for one kept before newsrooms were read.
        public var story: String?

        public init(person: AuthorCard.Person, checked: Date, story: String? = nil) {
            self.person = person
            self.checked = checked
            self.story = story
        }
    }

    /// The people in the page's byline, with their bio (empty for one who has none), a small square headshot and
    /// their author page; empty if the page has no byline details.
    public static func people(html: String) -> [AuthorCard.Person] {
        guard let content = FusionPage.content(html: html),
              let credits = content["credits"] as? [String: Any],
              let by = credits["by"] as? [[String: Any]] else { return [] }
        return by.compactMap(person)
    }

    static func person(_ b: [String: Any]) -> AuthorCard.Person? {
        let more = b["additional_properties"] as? [String: Any]
        let original: [String: Any] = more?["original"] as? [String: Any] ?? [:]
        var name: String = ((b["name"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { name = ((original["byline"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !name.isEmpty else { return nil }
        var bio: String = (b["description"] as? String) ?? ""
        if bio.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { bio = (original["bio"] as? String) ?? "" }
        var page: String = (b["url"] as? String) ?? ""
        if page.hasPrefix("/") { page = "https://www.adn.com" + page }
        return AuthorCard.Person(name: name, bio: HTML.unescape(bio).trimmingCharacters(in: .whitespacesAndNewlines),
                                 img: headshot(b["image"]), page: page,
                                 org: newsroom((original["byline"] as? String) ?? "", after: name))
    }

    /// The writer's newsroom, from the byline adn.com shows: what follows their name and a comma. Empty for ADN's
    /// own writers.
    static func newsroom(_ byline: String, after name: String) -> String {
        let by: String = ADNFeed.cleanByline(byline)
        guard let r = by.range(of: name, options: [.caseInsensitive, .anchored]) else { return "" }
        let rest: String = by[r.upperBound...].trimmingCharacters(in: .whitespaces)
        guard rest.hasPrefix(",") else { return "" }
        let room: String = rest.dropFirst().trimmingCharacters(in: .whitespaces)
        return ["adn", "anchorage daily news"].contains(room.lowercased()) ? "" : room
    }

    private static let unreserved = CharacterSet(charactersIn:
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")

    /// A 240-pixel square headshot from adn.com's resizer, cropped around the face as on the writer's author
    /// page (about 10 KB), with the signature the page gives it; the original if it gives none.
    static func headshot(_ image: Any?) -> String {
        guard let im = image as? [String: Any], let url = im["url"] as? String, !url.isEmpty else { return "" }
        guard let auth = im["auth"] as? [String: Any],
              let version = auth.keys.max(by: { (Int($0) ?? 0) < (Int($1) ?? 0) }),
              let signature = auth[version] as? String,
              let encoded = url.addingPercentEncoding(withAllowedCharacters: unreserved) else { return url }
        return "https://www.adn.com/resizer/v2/\(encoded)?auth=\(signature)&width=240&height=240&smart=true"
    }

    /// A name as the phone files it: lower case, with single spaces.
    public static func key(_ name: String) -> String {
        name.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The writers on a card the phone should look up, on the page of the story at `story`: staff names (not a wire
    /// story's, which name their news organization) it doesn't know, or hasn't checked since `before`. One found
    /// with no bio is looked up again on their next story: a story from another paper can have the name typed in,
    /// with nothing about them, and it kept the writer's bio off their own story the same day. Not a contributor
    /// whose bio is in the story.
    public static func due(_ card: AuthorCard, known: [String: Entry], story: String, before: Date) -> [String] {
        card.people.filter { p in
            guard p.org.isEmpty else { return false }
            guard let e = known[key(p.name)], let from = e.story else { return true }
            if e.person.bio.isEmpty, e.person.org.isEmpty, p.bio.isEmpty, from != story { return true }
            return e.checked < before
        }.map(\.name)
    }

    /// What the phone knows once the page of the story at `story` has been read for the writers `due`: the people
    /// `found` on it, and, with no bio, those not on it. A bio it has isn't lost to a page without one. A page with
    /// no byline details says nothing.
    public static func learned(_ known: [String: Entry], found: [AuthorCard.Person], due: [String], story: String,
                               at now: Date) -> [String: Entry] {
        guard !found.isEmpty else { return known }
        var out = known
        let missing: [AuthorCard.Person] = due.filter { name in !found.contains { key($0.name) == key(name) } }
            .map { AuthorCard.Person(name: $0) }
        for p in found + missing {
            if p.bio.isEmpty, let had = known[key(p.name)], !had.person.bio.isEmpty { continue }
            out[key(p.name)] = Entry(person: p, checked: now, story: story)
        }
        return out
    }

    /// The card with what the phone knows: a staff writer's bio, headshot and author page in place of the
    /// feed's (just the byline's name, or a contributor's tagline), and the newsroom of one from elsewhere. Anyone
    /// it has nothing for stays as they are.
    public static func filled(_ card: AuthorCard, known: [String: Entry]) -> AuthorCard {
        var out = card
        for k in out.people.indices {
            guard let p = known[key(out.people[k].name)]?.person else { continue }
            if out.people[k].org.isEmpty { out.people[k].org = p.org }
            guard !p.bio.isEmpty else { continue }
            out.people[k].bio = p.bio
            out.people[k].img = p.img
            out.people[k].page = p.page
        }
        return out
    }

    /// The byline as adn.com shows it, with the newsroom of a writer from elsewhere: the feed has only their name.
    /// Writers from one newsroom share it at the end; otherwise each has their own after their name.
    public static func byline(_ by: String, known: [String: Entry]) -> String {
        let (names, outlet) = ADNFeed.splitByline(by)
        guard outlet.isEmpty else { return by }
        let rooms: [String] = names.map { known[key($0)]?.person.org ?? "" }
        guard let first = rooms.first(where: { !$0.isEmpty }),
              !rooms.contains(where: { !$0.isEmpty && by.localizedCaseInsensitiveContains($0) }) else { return by }
        if rooms.allSatisfy({ $0 == first }) { return by + ", " + first }
        var out = by
        for (name, room) in zip(names, rooms) where !room.isEmpty {
            if let r = out.range(of: name) { out.replaceSubrange(r, with: "\(name) (\(room))") }
        }
        return out
    }
}
