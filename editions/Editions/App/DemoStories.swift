import EditionsCore
import Foundation

/// Made-up stories for the first builds, until the app reads adn.com's feed. Each one shows a kind of photo
/// the framing handles. The pictures are drawn by `DemoPicture` (their sources start with "demo:"): a dashed
/// box marks each photo's region of interest and a dot its subject, so you can see how framing places them.
enum DemoStories {
    static let feed = Feed(morning: Array(all.prefix(8)), moreOfToday: Array(all.dropFirst(8)))

    private static let sections = ["Anchorage", "Alaska News", "Business", "Alaska Life", "Politics", "Sports",
                                   "Outdoors", "Opinions", "Nation/World", "Anchorage", "Alaska News", "Sports"]

    /// What each demo story's photos show, in turn.
    private static let shots: [(name: String, about: String)] = [
        ("scene", "a wide scene fills the screen"),
        ("solo", "one person, centered"),
        ("group", "a group, kept whole"),
        ("offcenter", "a subject near the edge"),
        ("portrait", "a tall photo"),
        ("wide", "a panorama"),
    ]

    static let all: [Story] = (1...12).map(story)

    static func photo(_ name: String, number: Int, caption: String) -> Photo {
        let src = "demo:\(number):\(name)"
        switch name {
        case "solo":
            return Photo(src: src, kind: .subject, roi: [0.42, 0.18, 0.58, 0.52], anchorX: 0.5, anchorY: 0.3,
                         mainX: 0.5, mainY: 0.3, solo: true, caption: caption, credit: "Demo photo")
        case "group":
            return Photo(src: src, kind: .subject, roi: [0.1, 0.2, 0.9, 0.6], anchorX: 0.5, anchorY: 0.35,
                         mainX: 0.3, mainY: 0.33, groupWidth: 0.8, caption: caption, credit: "Demo photo")
        case "offcenter":
            return Photo(src: src, kind: .subject, roi: [0.7, 0.25, 0.85, 0.5], anchorX: 0.78, anchorY: 0.35,
                         mainX: 0.78, mainY: 0.35, solo: true, caption: caption, credit: "Demo photo")
        case "portrait":
            return Photo(src: src, width: 1067, height: 1600, kind: .subject, roi: [0.3, 0.15, 0.7, 0.45],
                         anchorX: 0.5, anchorY: 0.28, mainX: 0.5, mainY: 0.28, solo: true, caption: caption,
                         credit: "Demo photo")
        case "wide":
            return Photo(src: src, width: 1600, height: 600, kind: .scene, roi: [0.2, 0.2, 0.8, 0.8],
                         caption: caption, credit: "Demo photo")
        default:
            return Photo(src: src, kind: .scene, roi: [0.049, 0.282, 0.97, 0.912], fill: true, caption: caption,
                         credit: "Demo photo")
        }
    }

    static func story(_ n: Int) -> Story {
        let lead = shots[(n - 1) % shots.count]
        let names = (0..<3).map { shots[(n - 1 + $0 * 2) % shots.count].name }
        var imgs: [Photo] = []
        for (k, name) in names.enumerated() {
            let about = shots.first(where: { $0.name == name })?.about ?? name
            imgs.append(photo(name, number: n * 10 + k, caption: "Demo photo \(k + 1) of 3: \(about)."))
        }
        var paras: [[Run]] = (1...9).map { k in
            switch k {
            case 1:
                return [Run("This is placeholder text for the first builds of ADN Editions. "),
                        Run("Real stories will come from adn.com", bold: true),
                        Run(" once the app reads its feed.")]
            case 4:
                return [Run("A subhead looks like this", subhead: true)]
            case 5:
                return [Run("Links in a story look like "), Run("this one", link: "https://www.adn.com/"),
                        Run(", and "), Run("italic text", italic: true), Run(" like this.")]
            default:
                return [Run("Paragraph \(k) of 9. Scroll on to read; between the passages, the next photo shows through. Reading two-thirds of a story counts as reading it, and takes it out of your Saved Edition.")]
            }
        }
        // For the UI test of posts (`-posts`): the ones X's and Instagram's own guides use as examples.
        if n == 1, ProcessInfo.processInfo.arguments.contains("-posts") {
            // With a video, for the test that plays one (POST_VIDEO, a post's address).
            let example = ProcessInfo.processInfo.environment["POST_VIDEO"] ?? "https://x.com/Interior/status/463440424141459456"
            paras[1].append(Run(SocialPost(site: .x, address: example,
                                           text: "Placeholder words for the post, until the live one comes.",
                                           name: "Demo Account", handle: "Interior", date: "May 5, 2014")))
            paras[2].append(Run(SocialPost(site: .instagram, address: "https://www.instagram.com/p/fA9uwTtkSN/")))
        }
        #if DEBUG
        // For the UI test of photos that come late (PhotoTest).
        if n == 1, PhotoTest.diary != nil {
            for k in PhotoTest.files.indices {
                imgs[k] = Photo(src: PhotoTest.original(k), width: 4000, height: 2666, kind: .scene,
                                caption: "Demo photo \(k + 1) of 3: a made-up photo that comes late.", credit: "Demo photo")
            }
        }
        #endif
        var related: [Related.Item] = []
        for k in [n % 12 + 1, (n + 4) % 12 + 1] {
            related.append(Related.Item(title: "Demo story \(k): \(shots[(k - 1) % shots.count].about)",
                                        meta: "Demo", why: "topic", id: "demo-\(k)"))
        }
        related.append(Related.Item(title: "More on adn.com", meta: "adn.com", href: "https://www.adn.com/",
                                    why: "section"))
        return Story(
            id: "demo-\(n)",
            kicker: sections[(n - 1) % sections.count],
            title: "Demo story \(n): \(lead.about)",
            dek: "Placeholder text. Real stories, photos and captions will come from adn.com.",
            byline: "Demo Writer",
            link: "https://www.adn.com/",
            mins: 2 + n % 4,
            tone: n == 7 ? "quiet" : "civic",
            imgs: imgs,
            paras: paras,
            breaks: [2, 5, 7],
            author: AuthorCard(label: "About the author", people: [
                AuthorCard.Person(name: "Demo Writer", bio: "A stand-in byline for the demo stories.")]),
            related: Related(sub: "Stories to read next", items: related),
            // From 20 minutes to two days before the app opened.
            published: launched.addingTimeInterval(-Double(n * n) * 1200))
    }

    private static let launched = Date()
}
