import Foundation

/// Staff writers' bios and headshots, read from a story's page on adn.com. Bios rarely change and only ADN's own
/// staff have them (the owner, Dec. 6, 2026), so the phone learns each writer's the first time it sees their
/// byline, keeps it, and checks again now and then (the app's `Authors`). The page carries the byline's details
/// from ADN's publishing system, in `Fusion.globalContent`'s `credits.by`: name, bio, headshot and author page.
public enum AuthorPage {
    /// The people in the page's byline, with their bio (empty for one who has none), a small square headshot and
    /// their author page; empty if the page has no byline details.
    public static func people(html: String) -> [AuthorCard.Person] {
        guard let start = html.range(of: "Fusion.globalContent="),
              let open = html.range(of: "{", range: start.upperBound..<html.endIndex),
              let end = html.range(of: "};Fusion.", range: open.lowerBound..<html.endIndex) else { return [] }
        let json = String(html[open.lowerBound..<end.lowerBound]) + "}"
        guard let object = try? JSONSerialization.jsonObject(with: Data(json.utf8)),
              let content = object as? [String: Any],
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
                                 img: headshot(b["image"]), page: page)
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

    /// The writers on a card the phone should look up: staff names (not a wire story's, which name their news
    /// organization) it doesn't know, or hasn't checked since `before`.
    public static func due(_ card: AuthorCard, checked: [String: Date], before: Date) -> [String] {
        card.people.filter { p in
            guard p.org.isEmpty else { return false }
            guard let when = checked[key(p.name)] else { return true }
            return when < before
        }.map(\.name)
    }

    /// The card with what the phone knows: a staff writer's bio, headshot and author page in place of the
    /// feed's (just the byline's name, or a contributor's tagline). Anyone it has no bio for stays as they are.
    public static func filled(_ card: AuthorCard, known: [String: AuthorCard.Person]) -> AuthorCard {
        var out = card
        for k in out.people.indices {
            guard let p = known[key(out.people[k].name)], !p.bio.isEmpty else { continue }
            out.people[k].bio = p.bio
            out.people[k].img = p.img
            out.people[k].page = p.page
        }
        return out
    }
}
