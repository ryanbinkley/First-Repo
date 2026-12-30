import XCTest
@testable import EditionsCore

/// The feed reader, on a made-up feed shaped like adn.com's: CDATA everywhere, the story's own markup
/// escaped inside each paragraph (sometimes twice), photos as <img> with width and height, embeds,
/// separators and subheads. None of the text is real.
final class ADNFeedTests: XCTestCase {
    static func item(_ path: String, title: String, creator: String = "Pat Example", paras: [String],
                     imgs: [(at: Int, alt: String)] = [], media: Bool = false, description: String = "A made-up summary.",
                     date: String = "Fri, 04 Dec 2026 12:00:00 +0000") -> String {
        var html = ""
        var placed = 0
        func images(before k: Int) {
            for im in imgs where im.at == k {
                html += #"<img src="https://www.example.com/photo-\#(placed).jpg" alt="\#(im.alt)" height="1000" width="1500"/>"#
                placed += 1
            }
        }
        for (k, p) in paras.enumerated() {
            images(before: k)
            html += p
        }
        images(before: paras.count)
        let mediaXML = media
            ? #"<media:content type="image/jpeg" url="https://www.example.com/media.jpg"><media:description type="plain"><![CDATA[A made-up scene. (Sam Lens / ADN)]]></media:description><media:credit role="author">Sam Lens</media:credit></media:content>"#
            : ""
        return """
        <item><title><![CDATA[\(title)]]></title><link>https://www.adn.com/\(path)</link>\
        <dc:creator><![CDATA[\(creator)]]></dc:creator><description><![CDATA[\(description)]]></description>\
        <pubDate>\(date)</pubDate><content:encoded><![CDATA[\(html)]]></content:encoded>\(mediaXML)</item>
        """
    }

    static func rss(_ items: [String]) -> Data {
        Data("""
        <?xml version="1.0" encoding="UTF-8"?><rss xmlns:content="http://purl.org/rss/1.0/modules/content/" \
        xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:media="http://search.yahoo.com/mrss/" version="2.0">\
        <channel><title><![CDATA[Made-up feed]]></title><link>https://www.adn.com</link>\
        <description><![CDATA[Made-up]]></description>\(items.joined())</channel></rss>
        """.utf8)
    }

    static let plainParas = (1...8).map { "<p>Made-up paragraph \($0) with a few words in it.</p>" }

    func testItems() throws {
        let data = Self.rss([Self.item("alaska-news/anchorage/2026/12/04/a-made-up-story/", title: "A made-up story",
                                       paras: Self.plainParas, media: true)])
        let items = try ADNFeed.items(data)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].title, "A made-up story")
        XCTAssertEqual(items[0].link, "https://www.adn.com/alaska-news/anchorage/2026/12/04/a-made-up-story/")
        XCTAssertEqual(items[0].creator, "Pat Example")
        XCTAssertEqual(items[0].mediaURL, "https://www.example.com/media.jpg")
        XCTAssertEqual(items[0].mediaCredit, "Sam Lens")
        XCTAssertTrue(items[0].encoded.hasPrefix("<p>Made-up paragraph 1"))
    }

    /// The card says when the story was published: the feed's pubDate.
    func testStoriesKeepWhenTheyWerePublished() throws {
        let data = Self.rss([Self.item("alaska-news/anchorage/2026/12/04/a-made-up-story/", title: "A made-up story",
                                       paras: Self.plainParas)])
        let story = try XCTUnwrap(ADNFeed.stories(data).first)
        XCTAssertEqual(story.published, ISO8601DateFormatter().date(from: "2026-12-04T12:00:00Z"))
        XCTAssertEqual(ADNFeed.date("Mon, 07 Dec 2026 23:27:46 +0000"),
                       ISO8601DateFormatter().date(from: "2026-12-07T23:27:46Z"))
        XCTAssertEqual(ADNFeed.date("Mon, 07 Dec 2026 15:27:46 -0800"),
                       ISO8601DateFormatter().date(from: "2026-12-07T23:27:46Z"))
        XCTAssertEqual(ADNFeed.date("Mon, 07 Dec 2026 23:27:46 GMT"),
                       ISO8601DateFormatter().date(from: "2026-12-07T23:27:46Z"))
        XCTAssertNil(ADNFeed.date(""))
        XCTAssertNil(ADNFeed.date("yesterday"))
        // Kept on the phone and read back; a story kept before it had the date reads as unknown.
        let back = try JSONDecoder().decode(Story.self, from: JSONEncoder().encode(story))
        XCTAssertEqual(back.published, story.published)
        let old = try JSONDecoder().decode(Story.self, from: Data(#"{"id":"a","title":"A"}"#.utf8))
        XCTAssertNil(old.published)
        XCTAssertNil(old.publishedLine())
    }

    /// As adn.com says it: minutes or hours ago within a day, then the date (AP style).
    func testThePublishedLine() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: -9 * 3600)!
        let now: Date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 9))!
        func line(_ secondsAgo: Double) -> String? {
            Story(id: "a", title: "A", published: now.addingTimeInterval(-secondsAgo)).publishedLine(now: now, calendar: calendar)
        }
        XCTAssertEqual(line(-30), "Published just now", "a clock a little behind")
        XCTAssertEqual(line(20), "Published just now")
        XCTAssertEqual(line(60), "Published 1 minute ago")
        XCTAssertEqual(line(59 * 60), "Published 59 minutes ago")
        XCTAssertEqual(line(3600), "Published 1 hour ago")
        XCTAssertEqual(line(3 * 3600 + 50 * 60), "Published 3 hours ago")
        XCTAssertEqual(line(23 * 3600 + 59 * 60), "Published 23 hours ago")
        XCTAssertEqual(line(24 * 3600), "Published Dec. 7")
        XCTAssertEqual(line(70 * 24 * 3600), "Published Sept. 29")
        XCTAssertEqual(line(80 * 24 * 3600), "Published Sept. 19")
        XCTAssertEqual(line(100 * 24 * 3600), "Published Aug. 30")
        XCTAssertEqual(line(200 * 24 * 3600), "Published May 22")
        XCTAssertEqual(line(400 * 24 * 3600), "Published Nov. 3, 2025")
    }

    /// The homepage feed's last build, from its channel.
    func testWhenTheFeedWasBuilt() throws {
        let rss = """
        <?xml version="1.0"?><rss version="2.0"><channel><title>T</title>
        <lastBuildDate>Thu, 17 Dec 2026 06:30:08 +0000</lastBuildDate>
        <item><title>A</title><link>https://www.adn.com/a/2026/12/16/a/</link></item></channel></rss>
        """
        let built = try XCTUnwrap(ADNFeed.builtAt(Data(rss.utf8)))
        XCTAssertEqual(built.timeIntervalSince1970, 1_797_489_008, accuracy: 1)
        XCTAssertNil(ADNFeed.builtAt(Data("<rss><channel></channel></rss>".utf8)))
    }

    /// A homepage feed adn.com has published well past (feedback #144–#146) has stopped; a quiet night hasn't.
    func testAStoppedHomepageFeed() {
        let built = Date(timeIntervalSince1970: 1_797_489_008)
        func story(_ hours: Double) -> Story {
            Story(id: "s\(hours)", title: "s", published: built.addingTimeInterval(hours * 3600))
        }
        // Stories two and a half days newer than the feed: stopped.
        XCTAssertTrue(ADNFeed.stopped(built: built, homepage: [], latest: [story(-30), story(62)]))
        // Nothing new for a few hours (a quiet night), or nothing published since: not stopped.
        XCTAssertFalse(ADNFeed.stopped(built: built, homepage: [], latest: [story(5)]))
        XCTAssertFalse(ADNFeed.stopped(built: built, homepage: [], latest: [story(-2)]))
        // No build date: the homepage's newest story stands in for it.
        XCTAssertTrue(ADNFeed.stopped(built: nil, homepage: [story(-1), story(0)], latest: [story(10)]))
        XCTAssertFalse(ADNFeed.stopped(built: nil, homepage: [story(0)], latest: [story(4)]))
        // Nothing to compare with: not stopped.
        XCTAssertFalse(ADNFeed.stopped(built: built, homepage: [], latest: []))
        XCTAssertFalse(ADNFeed.stopped(built: nil, homepage: [Story(id: "x", title: "x")], latest: [story(40)]))
    }

    func testNotRSS() {
        XCTAssertThrowsError(try ADNFeed.items(Data("<html><body>Not a feed</body></html>".utf8)))
        XCTAssertThrowsError(try ADNFeed.items(Data("not even xml".utf8)))
    }

    func testRunsFromEscapedMarkup() throws {
        let p = #"<p>A &lt;b&gt;bold&lt;/b&gt; word, an &lt;i&gt;italic&lt;/i&gt; one, &lt;a href="https://www.example.com/x"&gt;a link&lt;/a&gt; and Texas A&amp;amp;M.</p>"#
        let story = try ADNFeed.stories(Self.rss([Self.item("politics/2026/12/04/made-up/", title: "Made up", paras: [p])]))[0]
        XCTAssertEqual(story.paras.count, 1)
        let runs = story.paras[0]
        XCTAssertEqual(runs.map(\.text).joined(), "A bold word, an italic one, a link and Texas A&M.")
        XCTAssertEqual(runs.first { $0.bold }?.text, "bold")
        XCTAssertEqual(runs.first { $0.italic }?.text, "italic")
        XCTAssertEqual(runs.first { !$0.link.isEmpty }?.text, "a link")
        XCTAssertEqual(runs.first { !$0.link.isEmpty }?.link, "https://www.example.com/x")
    }

    func testRunsMergeAndTrim() {
        let runs = ADNFeed.runs("  One <span>two</span>\n   three<br/>four <b></b> ")
        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].text, "One two three four")
    }

    func testEmbedsSeparatorsAndSubheads() throws {
        let paras = [
            "<p>Before.</p>",
            #"<p>&lt;script src="https://www.example.com/form.js"&gt;&lt;/script&gt;</p>"#,
            "<p>---</p>",
            "<p>   </p>",
            "<h3>A made-up subhead</h3>",
            "<p>After.</p>",
        ]
        let story = try ADNFeed.stories(Self.rss([Self.item("alaska-news/2026/12/04/made-up/", title: "Made up", paras: paras)]))[0]
        XCTAssertEqual(story.paras.map { $0.map(\.text).joined() }, ["Before.", "A made-up subhead", "After."])
        XCTAssertTrue(story.paras[1].allSatisfy(\.subhead))
        XCTAssertFalse(story.paras[0].contains { $0.subhead })
    }

    func testPhotosCaptionsAndBreaks() throws {
        let imgs = [(at: 0, alt: "A made-up lead photo. (Sam Lens / ADN)"),
                    (at: 5, alt: "A second made-up photo."),
                    (at: 7, alt: "A third. (Wire Photo)"),
                    (at: 8, alt: "A fourth, left out.")]
        let story = try ADNFeed.stories(Self.rss([Self.item("sports/2026/12/04/made-up/", title: "Made up",
                                                            paras: Self.plainParas, imgs: imgs)]))[0]
        XCTAssertEqual(story.imgs.count, 3)
        XCTAssertEqual(story.imgs.map(\.at), [0, 5, 7])
        XCTAssertEqual(story.imgs[0].caption, "A made-up lead photo.")
        XCTAssertEqual(story.imgs[0].credit, "Sam Lens / ADN")
        XCTAssertEqual(story.imgs[1].credit, "")
        XCTAssertEqual(story.imgs[0].width, 1500)
        XCTAssertEqual(story.imgs[0].height, 1000)
        XCTAssertEqual(story.imgs[0].src, "https://www.example.com/photo-0.jpg")
        XCTAssertEqual(story.breaks, [3, 5, 7])
        XCTAssertEqual(story.tone, "lively")
        XCTAssertEqual(story.kicker, "Sports")
        XCTAssertEqual(story.mins, 1)
    }

    func testMediaPhotoWhenTheStoryHasNone() throws {
        let story = try ADNFeed.stories(Self.rss([Self.item("politics/2026/12/04/made-up/", title: "Made up",
                                                            paras: Self.plainParas, media: true)]))[0]
        XCTAssertEqual(story.imgs.count, 1)
        XCTAssertEqual(story.imgs[0].src, "https://www.example.com/media.jpg")
        XCTAssertEqual(story.imgs[0].caption, "A made-up scene.")
        XCTAssertEqual(story.imgs[0].credit, "Sam Lens / ADN", "the caption's own credit wins")
        XCTAssertEqual(story.breaks, [4])
    }

    func testBreaks() {
        XCTAssertEqual(ADNFeed.breaks([0], 10), [4])
        XCTAssertEqual(ADNFeed.breaks([0, 5], 10), [3, 5])
        XCTAssertEqual(ADNFeed.breaks([0, 3], 10), [2, 4])
        XCTAssertEqual(ADNFeed.breaks([0], 3), [2])
        XCTAssertEqual(ADNFeed.breaks([], 5), [])
        XCTAssertEqual(ADNFeed.breaks([0, 0, 0], 2), [1])
        XCTAssertEqual(ADNFeed.breaks([2, 9], 6), [2, 5])
    }

    func testAuthorCards() throws {
        let wire = ADNFeed.splitByline("Pat Example and Lee Sample, Associated Press")
        XCTAssertEqual(wire.names, ["Pat Example", "Lee Sample"])
        XCTAssertEqual(wire.outlet, "Associated Press")
        XCTAssertEqual(ADNFeed.splitByline("Anchorage Daily News").names, [])
        // Feedback #65: an editorial board is an author, with a bio the phone learns like a writer's.
        let board = ADNFeed.splitByline("Made-Up Daily News editorial board")
        XCTAssertEqual(board.names, ["Made-Up Daily News editorial board"])
        XCTAssertEqual(board.outlet, "")
        let editorial = try ADNFeed.stories(Self.rss([Self.item("opinions/editorials/2026/12/05/made-up/", title: "Made up",
                                                                creator: "Made-Up Daily News editorial board",
                                                                paras: Self.plainParas)]))[0]
        let card = try XCTUnwrap(editorial.author)
        XCTAssertEqual(AuthorPage.due(card, known: [:], story: "a", before: Date()), ["Made-Up Daily News editorial board"])

        let tagline = "<p>&lt;i&gt;Robin Made-Up is a made-up teacher in a made-up town .&lt;/i&gt;</p>"
        let opinion = try ADNFeed.stories(Self.rss([Self.item("opinions/2026/12/04/made-up/", title: "Made up",
                                                              creator: "Robin Made-Up",
                                                              paras: Self.plainParas + [tagline])]))[0]
        XCTAssertEqual(opinion.kicker, "Opinion")
        XCTAssertEqual(opinion.paras.count, 8, "the tagline moves into the author card")
        XCTAssertEqual(opinion.author?.people.first?.bio, "Robin Made-Up is a made-up teacher in a made-up town.")
        XCTAssertEqual(opinion.author?.label, "About the author")

        // Feedback #84: a tagline naming several contributors, the first after a title, is shared out among them
        // in the card, and isn't left at the end of the text; the paper's note after it stays.
        let shared = "<p><i>Capt.</i><i><b> Robin Made-Up</b></i><i>, of Made-Up Bay, is a made-up captain; </i>"
            + "<i><b>Lee Sample</b></i><i>, of Nowhere, is a made-up nurse;</i><i><b> </b></i><i>and </i>"
            + "<i><b>Pat Example</b></i><i>, of Somewhere, is a made-up pilot.</i></p>"
        let note = "<p><i>The made-up paper welcomes made-up viewpoints.</i></p>"
        let several = try ADNFeed.stories(Self.rss([Self.item("opinions/2026/12/04/made-up/", title: "Made up",
                                                              creator: "Robin Made-Up, Lee Sample and Pat Example",
                                                              paras: Self.plainParas + [shared, note])]))[0]
        XCTAssertEqual(several.paras.count, 9)
        XCTAssertEqual(several.paras.last.map(ADNFeed.plain), "The made-up paper welcomes made-up viewpoints.")
        XCTAssertEqual(several.author?.people.map(\.bio), [
            "Capt. Robin Made-Up, of Made-Up Bay, is a made-up captain.",
            "Lee Sample, of Nowhere, is a made-up nurse.",
            "Pat Example, of Somewhere, is a made-up pilot.",
        ])
        // Sentences, a title in the middle, and two named in one clause, who share it.
        XCTAssertEqual(ADNFeed.taglines("Robin Made-Up is a made-up captain. Dr. Lee Sample is a made-up nurse.",
                                        names: ["Lee Sample", "Robin Made-Up"]),
                       [1: "Robin Made-Up is a made-up captain.", 0: "Dr. Lee Sample is a made-up nurse."])
        XCTAssertEqual(ADNFeed.taglines("Robin Made-Up and Lee Sample are made-up teachers.",
                                        names: ["Robin Made-Up", "Lee Sample"]),
                       [0: "Robin Made-Up and Lee Sample are made-up teachers."])
        // Not a tagline: it doesn't start with a contributor.
        XCTAssertEqual(ADNFeed.taglines("A made-up note thanks Robin Made-Up for the photos.", names: ["Robin Made-Up"]), [:])

        let org = try ADNFeed.stories(Self.rss([Self.item("alaska-news/2026/12/04/made-up/", title: "Made up",
                                                          creator: "Anchorage Daily News", paras: Self.plainParas)]))[0]
        XCTAssertNil(org.author)
        XCTAssertEqual(org.byline, "Anchorage Daily News")

        let two = try ADNFeed.stories(Self.rss([Self.item("nation-world/2026/12/04/made-up/", title: "Made up",
                                                          creator: "Pat Example and Lee Sample, The Washington Post",
                                                          paras: Self.plainParas)]))[0]
        XCTAssertEqual(two.author?.label, "About the authors")
        XCTAssertEqual(two.author?.people.map(\.org), ["The Washington Post", "The Washington Post"])
    }

    func testTone() throws {
        let court = try ADNFeed.stories(Self.rss([Self.item("alaska-news/crime-courts/2026/12/04/made-up/", title: "Made up",
                                                            paras: Self.plainParas)]))[0]
        XCTAssertEqual(court.tone, "quiet")
        XCTAssertEqual(court.kicker, "Crime & Courts")
        let grim = ["<p>Made-up words: killed, fatal and a victim.</p>"]
        XCTAssertEqual(try ADNFeed.stories(Self.rss([Self.item("politics/2026/12/04/made-up/", title: "Made up",
                                                               paras: grim)]))[0].tone, "quiet")
        XCTAssertEqual(try ADNFeed.stories(Self.rss([Self.item("politics/2026/12/04/made-up/", title: "Made up",
                                                               paras: Self.plainParas)]))[0].tone, "civic")
    }

    func testLabels() {
        XCTAssertEqual(ADNFeed.label("alaska-news", "anchorage"), "Anchorage")
        XCTAssertEqual(ADNFeed.label("alaska-news", "education"), "Alaska")
        XCTAssertEqual(ADNFeed.label("alaska-life", ""), "Alaska Life")
        // Feedback #96: a letter to the editor is a Letter; an op-ed, Opinion.
        XCTAssertEqual(ADNFeed.label("opinions", "letters"), "Letter")
        XCTAssertEqual(ADNFeed.label("opinions", ""), "Opinion")
        XCTAssertEqual(ADNFeed.label("opinions", "editorials"), "Opinion")
        XCTAssertEqual(ADNFeed.sections("https://www.adn.com/politics/2026/12/04/x/").1, "")
        XCTAssertEqual(ADNFeed.sections("https://www.adn.com/sports/uaa-athletics/2026/12/04/x/").1, "uaa-athletics")
        XCTAssertEqual(ADNFeed.dateOf("https://www.adn.com/politics/2026/12/04/x/", year: 2026), "Dec. 4")
        XCTAssertEqual(ADNFeed.dateOf("https://www.adn.com/politics/2025/05/09/x/", year: 2026), "May 9, 2025")
        XCTAssertEqual(ADNFeed.slugTitle("https://www.adn.com/alaska-news/2025/05/09/heres-what-uaa-plans-for-anchorage"),
                       "Here's what UAA plans for Anchorage")
        // The old site put the slug before the date (feedback #31: the title was the day, "14").
        XCTAssertEqual(ADNFeed.slugTitle("https://www.adn.com/education/article/made-up-board-meets-again/2013/03/14"),
                       "Made up board meets again")
        XCTAssertEqual(ADNFeed.slugTitle("https://www.adn.com/education/2013/03/14"), "")
        XCTAssertEqual(ADNFeed.slugTitle("https://www.adn.com/alaska-news/2013/03/14/"), "")
        XCTAssertEqual(ADNFeed.slugTitle("/alaska-news/article/a-made-up-old-story/2013/03/14/"), "A made up old story")
        XCTAssertEqual(ADNFeed.linkWords(" a made-up earlier story, "), "A made-up earlier story")
        XCTAssertEqual(ADNFeed.linkWords("settled"), "")
    }

    func testHTMLEntities() {
        XCTAssertEqual(HTML.unescape("Tom &amp; Jerry &#8217;s &#x2014; &rsquo;&nbsp;&bogus;"), "Tom & Jerry ’s — ’\u{A0}&bogus;")
        XCTAssertEqual(HTML.unescapeAll("A&amp;amp;M"), "A&M")
        XCTAssertEqual(HTML.unescape("no entities"), "no entities")
    }

    func testEditionsAndTheRabbitHole() throws {
        var items: [String] = []
        // Story 0 links two stories in today's feed and one that isn't; stories 1 and 2 share its subject.
        let link = #"<p>See &lt;a href="https://www.adn.com/alaska-news/anchorage/2026/12/03/made-up-moose-count/?utm=x"&gt;this&lt;/a&gt;, &lt;a href="https://www.adn.com/alaska-news/2025/01/02/made-up-old-uaa-story/"&gt;that&lt;/a&gt; and &lt;a href="https://www.example.com/elsewhere"&gt;elsewhere&lt;/a&gt;.</p>"#
        items.append(Self.item("alaska-news/anchorage/2026/12/04/made-up-moose-moves/", title: "Made-up moose moves downtown",
                               paras: [link] + Self.plainParas, imgs: [(0, "Made up.")]))
        items.append(Self.item("alaska-news/anchorage/2026/12/03/made-up-moose-count/", title: "Made-up moose count rises",
                               paras: Self.plainParas, imgs: [(0, "Made up.")]))
        items.append(Self.item("alaska-news/anchorage/2026/12/02/made-up-moose-downtown/", title: "Made-up moose seen downtown again",
                               paras: Self.plainParas, imgs: [(0, "Made up.")]))
        // A story without a photo goes to "more of today", whatever its place in the feed.
        items.append(Self.item("business-economy/2026/12/04/made-up-no-photo/", title: "Made-up business story without a photo",
                               paras: Self.plainParas))
        for k in 0..<8 {
            items.append(Self.item("sports/2026/12/04/made-up-game-\(k)/", title: "Made-up game number \(k)",
                                   paras: Self.plainParas, imgs: [(0, "Made up.")]))
        }
        let stories = try ADNFeed.stories(Self.rss(items), year: 2026)
        XCTAssertEqual(stories.count, 12)
        XCTAssertEqual(stories[0].id, "https://www.adn.com/alaska-news/anchorage/2026/12/04/made-up-moose-moves/")

        let related = stories[0].related
        XCTAssertEqual(related.head, "Keep reading")
        XCTAssertEqual(related.items.count, 3)
        // The reporter's links first: the story's own subsection, then newest first.
        XCTAssertEqual(related.items[0].title, "Made-up moose count rises")
        XCTAssertEqual(related.items[0].id, stories[1].id, "a story in today's feed opens in the app")
        XCTAssertEqual(related.items[0].why, "link")
        XCTAssertEqual(related.items[0].meta, "Anchorage · Dec. 3")
        XCTAssertEqual(related.items[1].title, "Made up old UAA story")
        XCTAssertEqual(related.items[1].id, "")
        XCTAssertEqual(related.items[1].meta, "Alaska · Jan. 2, 2025")
        XCTAssertEqual(related.items[1].href, "https://www.adn.com/alaska-news/2025/01/02/made-up-old-uaa-story/")
        // Then the same subject in today's feed.
        XCTAssertEqual(related.items[2].title, "Made-up moose seen downtown again")
        XCTAssertEqual(related.items[2].why, "topic")

        // Nothing on the subject: the latest in the section.
        let game = stories[4].related
        XCTAssertTrue(game.items.allSatisfy { $0.why == "topic" }
                      || game.head == "Nothing more on this today. The latest in Sports")

        let feed = ADNFeed.feed(from: stories)
        XCTAssertEqual(feed.morning.count, Reader.editionSize)
        XCTAssertFalse(feed.morning.contains { $0.imgs.isEmpty })
        XCTAssertEqual(feed.morning.first?.id, stories[0].id)
        // A story without a photo isn't in either edition, but The Rabbit Hole can still open it.
        XCTAssertFalse(feed.moreOfToday.contains { $0.imgs.isEmpty })
        XCTAssertEqual(feed.rabbitHole.map(\.title).first, "Made-up business story without a photo")
        XCTAssertEqual(feed.morning.count + feed.moreOfToday.count + feed.rabbitHole.count, stories.count)
    }

    func testSectionFallback() throws {
        let items = [
            Self.item("arts/2026/12/04/made-up-quilt-show/", title: "Quilters gather", paras: Self.plainParas),
            Self.item("arts/2026/12/04/made-up-concert/", title: "Orchestra rehearses", paras: Self.plainParas),
            Self.item("politics/2026/12/04/made-up-vote/", title: "Assembly votes", paras: Self.plainParas),
        ]
        let stories = try ADNFeed.stories(Self.rss(items), year: 2026)
        XCTAssertEqual(stories[0].related.head, "Nothing more on this today. The latest in Things to Do")
        XCTAssertEqual(stories[0].related.items.map(\.title), ["Orchestra rehearses"])
        XCTAssertEqual(stories[0].related.items[0].why, "section")
    }

    /// #73 and #79: nothing on the story's subject in today's feed. The section's first three stories, on other
    /// things, were shown as "More in Alaska". Now the latest in the story's own subsection, saying so.
    func testWithNothingOnTheSubjectTheLatestInItsSubsection() throws {
        let items = [
            Self.item("alaska-news/crime-courts/2026/12/04/made-up-sentencing/", title: "Made-up coach sentenced",
                      paras: Self.plainParas),
            Self.item("alaska-news/anchorage/2026/12/04/made-up-lanes/", title: "Street lanes narrowed",
                      paras: Self.plainParas),
            Self.item("alaska-news/crime-courts/2026/12/03/made-up-trial/", title: "Jury picked for trial",
                      paras: Self.plainParas),
            Self.item("alaska-news/2026/12/04/made-up-rats/", title: "Islands rid of rats", paras: Self.plainParas),
        ]
        let stories = try ADNFeed.stories(Self.rss(items), year: 2026)
        let r = stories[0].related
        XCTAssertEqual(r.head, "Nothing more on this today. The latest in Crime & Courts")
        XCTAssertEqual(r.items.map(\.title), ["Jury picked for trial"], "not the section's other stories")
        XCTAssertEqual(r.items[0].why, "section")
        // A subsection with nothing else today: the section's.
        XCTAssertEqual(stories[1].related.head, "Nothing more on this today. The latest in Alaska")
    }

    // MARK: - Section feeds

    func testSectionFeedAddresses() throws {
        XCTAssertEqual(ADNFeed.sectionFeed("politics")?.absoluteString,
                       "https://www.adn.com/arc/outboundfeeds/editions/politics/")
        XCTAssertEqual(ADNFeed.sectionFeed("arts/film-tv")?.absoluteString,
                       "https://www.adn.com/arc/outboundfeeds/editions/arts/film-tv/")
        let items = [
            Self.item("alaska-news/anchorage/2026/12/04/made-up-a/", title: "A", paras: Self.plainParas),
            Self.item("politics/2026/12/04/made-up-b/", title: "B", paras: Self.plainParas),
            Self.item("visual/photos/2026/12/04/made-up-c/", title: "C", paras: Self.plainParas),
            Self.item("alaska-news/anchorage/2026/12/03/made-up-d/", title: "D", paras: Self.plainParas),
            Self.item("arts/film-tv/2026/12/04/made-up-e/", title: "E", paras: Self.plainParas),
        ]
        let stories = try ADNFeed.stories(Self.rss(items), year: 2026)
        // Each subsection once, the section when there's none, and no photo galleries.
        XCTAssertEqual(ADNFeed.sectionPaths(stories.map(\.link)), ["alaska-news/anchorage", "politics", "arts/film-tv"])
        XCTAssertEqual(ADNFeed.sampleSections(.a).last, "alaska-life")
        XCTAssertEqual(ADNFeed.sampleSections(.b).last, "alaska-life/advice")
        XCTAssertTrue(ADNFeed.sampleSections(.a).contains("outdoors-adventure"))
    }

    func testAddressDay() {
        let day = ADNFeed.addressDay("https://www.adn.com/alaska-news/anchorage/2026/12/04/made-up/")
        XCTAssertEqual(day.map { Int($0.timeIntervalSince1970) }, 1_796_385_600, "Dec. 4, 2026, noon UTC")
        XCTAssertNil(ADNFeed.addressDay("https://www.adn.com/about-us/"))
    }

    /// The section feeds give The Rabbit Hole weeks of each section's stories: the ones the reporter linked open
    /// in the app, and stories on the same subject from before today come up.
    func testTheRabbitHoleReachesIntoTheSectionFeeds() throws {
        let link = #"<p>See &lt;a href="https://www.adn.com/alaska-news/2026/11/20/made-up-ferry-schedule/"&gt;this&lt;/a&gt;.</p>"#
        let home = [
            Self.item("alaska-news/2026/12/04/made-up-ferry-route/", title: "Glacier ferry route cut for winter",
                      paras: [link] + Self.plainParas, imgs: [(0, "Made up.")]),
            Self.item("sports/2026/12/04/made-up-race/", title: "Sled dog race moves north",
                      paras: Self.plainParas, imgs: [(0, "Made up.")]),
        ]
        let section = [
            // In the homepage feed too: once.
            Self.item("alaska-news/2026/12/04/made-up-ferry-route/", title: "Glacier ferry route cut for winter",
                      paras: Self.plainParas, date: "Fri, 04 Dec 2026 12:00:00 +0000"),
            Self.item("alaska-news/2026/11/20/made-up-ferry-schedule/", title: "Winter schedule posted",
                      paras: Self.plainParas, date: "Fri, 20 Nov 2026 12:00:00 +0000"),
            Self.item("alaska-news/2026/11/25/made-up-ferry-glacier/", title: "Glacier ferry crews ready",
                      paras: Self.plainParas, date: "Wed, 25 Nov 2026 12:00:00 +0000"),
            Self.item("alaska-news/2026/12/01/made-up-bridge/", title: "Bridge paint dries",
                      paras: Self.plainParas, date: "Tue, 01 Dec 2026 12:00:00 +0000"),
        ]
        let items = try ADNFeed.items(Self.rss(home))
        let more = try ADNFeed.items(Self.rss(section))
        let (stories, extra) = ADNFeed.stories(from: items, more: more, year: 2026)
        XCTAssertEqual(stories.map(\.title), ["Glacier ferry route cut for winter", "Sled dog race moves north"])
        // The section feed's other stories, newest first.
        XCTAssertEqual(extra.map(\.title), ["Bridge paint dries", "Glacier ferry crews ready", "Winter schedule posted"])

        let r = stories[0].related
        XCTAssertEqual(r.head, "Keep reading")
        XCTAssertEqual(r.items.map(\.title), ["Winter schedule posted", "Glacier ferry crews ready"])
        XCTAssertEqual(r.items[0].why, "link")
        XCTAssertEqual(r.items[0].id, extra[2].id, "the linked story is in a section feed: it opens in the app")
        XCTAssertEqual(r.items[1].why, "topic")
        XCTAssertEqual(r.items[1].id, extra[1].id)
        XCTAssertEqual(r.items[1].meta, "Alaska · Nov. 25")
        // The section feeds' stories have their own Rabbit Hole.
        XCTAssertTrue(extra[1].related.items.contains { $0.id == stories[0].id })

        // Without the section feeds, the linked story opens on adn.com.
        let alone = try ADNFeed.stories(Self.rss(home), year: 2026)
        XCTAssertEqual(alone[0].related.items.first?.id, "")
    }

    /// With the section feeds, "nothing more on this" covers weeks, not today; the latest come newest first.
    func testNothingMoreLately() throws {
        let home = [Self.item("alaska-news/crime-courts/2026/12/04/made-up-sentencing/", title: "Coach sentenced",
                              paras: Self.plainParas)]
        let section = [
            Self.item("alaska-news/crime-courts/2026/11/30/made-up-appeal/", title: "Appeal filed",
                      paras: Self.plainParas, date: "Mon, 30 Nov 2026 12:00:00 +0000"),
            Self.item("alaska-news/crime-courts/2026/12/03/made-up-trial/", title: "Jury picked",
                      paras: Self.plainParas, date: "Thu, 03 Dec 2026 12:00:00 +0000"),
        ]
        let (stories, _) = ADNFeed.stories(from: try ADNFeed.items(Self.rss(home)),
                                           more: try ADNFeed.items(Self.rss(section)), year: 2026)
        XCTAssertEqual(stories[0].related.head, "Nothing more on this lately. The latest in Crime & Courts")
        XCTAssertEqual(stories[0].related.items.map(\.title), ["Jury picked", "Appeal filed"])
    }

    /// Words in headlines on every subject don't tie stories together; Alaska and Anchorage count for half.
    func testCommonHeadlineWords() throws {
        let items = [
            Self.item("alaska-news/anchorage/2026/12/04/made-up-plows/", title: "Anchorage plows clear Alaska roads",
                      paras: Self.plainParas),
            Self.item("arts/2026/12/04/made-up-choir/", title: "Anchorage choir sings across Alaska",
                      paras: Self.plainParas),
            Self.item("alaska-life/2026/12/04/made-up-garden/", title: "Your winter garden this year",
                      paras: Self.plainParas),
            Self.item("business-economy/2026/12/04/made-up-shops/", title: "Your favorite shops this year",
                      paras: Self.plainParas),
            Self.item("alaska-news/anchorage/2026/12/04/made-up-snow/", title: "Record snow buries Anchorage roads",
                      paras: Self.plainParas),
        ]
        let stories = try ADNFeed.stories(Self.rss(items), year: 2026)
        XCTAssertEqual(stories[0].related.items.map(\.title), ["Record snow buries Anchorage roads"],
                       "the subsection, roads, and Anchorage for half: not the choir")
        XCTAssertFalse(stories[2].related.items.contains { $0.why == "topic" },
                       "your, this and year say nothing of the subject")
    }

    func testAnchorageFirst() throws {
        let items = [
            Self.item("opinions/2026/12/04/made-up-column/", title: "A made-up column", paras: Self.plainParas,
                      imgs: [(0, "Made up.")]),
            Self.item("nation-world/2026/12/04/made-up-national/", title: "A made-up national story",
                      creator: "Pat Example, Associated Press", paras: Self.plainParas, imgs: [(0, "Made up.")]),
            Self.item("alaska-news/2026/12/04/made-up-wire-alaska/", title: "A made-up wire story from Alaska",
                      creator: "Lee Example, Associated Press", paras: Self.plainParas, imgs: [(0, "Made up.")]),
            Self.item("sports/2026/12/04/made-up-game/", title: "A made-up game", paras: Self.plainParas,
                      imgs: [(0, "Made up.")]),
            Self.item("alaska-news/anchorage/2026/12/04/made-up-assembly/", title: "A made-up Assembly story",
                      paras: Self.plainParas, imgs: [(0, "Made up.")]),
            Self.item("alaska-news/anchorage/2026/12/04/made-up-no-photo/", title: "A made-up story without a photo",
                      paras: Self.plainParas),
        ]
        let stories = try ADNFeed.stories(Self.rss(items), year: 2026)
        XCTAssertEqual(stories.map(ADNFeed.rank), [3, 2, 2, 1, 0, 0])
        let feed = ADNFeed.feed(from: stories, order: .anchorageFirst)
        XCTAssertEqual(feed.morning.map(\.title), ["A made-up Assembly story", "A made-up game",
                                                   "A made-up national story", "A made-up wire story from Alaska",
                                                   "A made-up column"])
        XCTAssertEqual(feed.moreOfToday.map(\.title), [])
        XCTAssertEqual(feed.rabbitHole.map(\.title), ["A made-up story without a photo"])
    }

    /// Feedback #150–#153: four stories in one edition built from adn.com's latest stories were the Alaska Journal's
    /// weekly issue, ADN stories from one to two weeks before reprinted under new addresses dated the issue's day.
    /// They're left out of editions built from the latest stories, and of the latest stories added after the
    /// homepage's; the editors' homepage keeps one if they put it there. Made-up stories.
    func testTheAlaskaJournalsReprintsAreLeftOut() throws {
        let items = [
            Self.item("alaska-journal/news/2026/12/21/made-up-reprint/", title: "A made-up reprint",
                      paras: Self.plainParas, imgs: [(0, "Made up.")]),
            Self.item("alaska-news/anchorage/2026/12/21/made-up-assembly/", title: "A made-up Assembly story",
                      paras: Self.plainParas, imgs: [(0, "Made up.")]),
            Self.item("alaska-journal/opinions/2026/12/21/made-up-journal-column/", title: "A made-up Journal column",
                      paras: Self.plainParas),
        ]
        let stories = try ADNFeed.stories(Self.rss(items), year: 2026)
        XCTAssertEqual(stories.map { ADNFeed.reprint($0.link) }, [true, false, true])
        let latest = ADNFeed.feed(from: stories, order: .anchorageFirst)
        XCTAssertEqual(latest.all.map(\.title), ["A made-up Assembly story"])
        let editors = ADNFeed.feed(from: stories, order: .editors)
        XCTAssertEqual(editors.morning.map(\.title), ["A made-up reprint", "A made-up Assembly story"])
        let home = Feed(morning: [stories[1]], moreOfToday: [], rabbitHole: [])
        XCTAssertEqual(home.adding(stories).all.map(\.title), ["A made-up Assembly story"])
    }

    func testTheEditorsOrder() throws {
        let items = [
            Self.item("opinions/2026/12/04/made-up-column/", title: "A made-up column", paras: Self.plainParas,
                      imgs: [(0, "Made up.")]),
            Self.item("alaska-news/anchorage/2026/12/04/made-up-no-photo/", title: "A made-up story without a photo",
                      paras: Self.plainParas),
            Self.item("visual/photos/2026/11/11/made-up-gallery/", title: "A made-up gallery the feed leaves empty",
                      paras: []),
            Self.item("nation-world/2026/12/04/made-up-national/", title: "A made-up national story",
                      creator: "Pat Example, Associated Press", paras: Self.plainParas, imgs: [(0, "Made up.")]),
            Self.item("alaska-news/anchorage/2026/12/04/made-up-assembly/", title: "A made-up Assembly story",
                      paras: Self.plainParas, imgs: [(0, "Made up.")]),
        ]
        let stories = try ADNFeed.stories(Self.rss(items), year: 2026)
        // The homepage editors' order, whatever the section; a story without a photo is in neither edition,
        // only where The Rabbit Hole can open it (feedback #41), and an empty story is left out.
        let feed = ADNFeed.feed(from: stories)
        XCTAssertEqual(feed.morning.map(\.title), ["A made-up column", "A made-up national story", "A made-up Assembly story"])
        XCTAssertEqual(feed.moreOfToday.map(\.title), [])
        XCTAssertEqual(feed.rabbitHole.map(\.title), ["A made-up story without a photo"])
        XCTAssertEqual(try ADNFeed.feed(Self.rss(items), year: 2026).morning.map(\.id), feed.morning.map(\.id))
    }

    func testTheHomepageFeedsSpacing() throws {
        // The homepage feed pads its CDATA with spaces.
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss xmlns:content="http://purl.org/rss/1.0/modules/content/" xmlns:dc="http://purl.org/dc/elements/1.1/" version="2.0">
        <channel><title><![CDATA[ Made-up paper ]]></title>
        <item>
        <title><![CDATA[ A made-up headline ]]></title>
        <link>https://www.adn.com/alaska-news/anchorage/2026/12/04/made-up-headline/</link>
        <dc:creator><![CDATA[ Pat Example ]]></dc:creator>
        <description><![CDATA[ A made-up summary.  ]]></description>
        <pubDate>Fri, 04 Dec 2026 20:00:00 +0000</pubDate>
        <content:encoded><![CDATA[ <img src="https://example.com/a.jpg" alt="A made-up caption. (Pat Example / ADN)" height="3000" width="4500"/><p>Made-up text.</p> ]]></content:encoded>
        </item></channel></rss>
        """
        let story = try XCTUnwrap(ADNFeed.stories(Data(xml.utf8), year: 2026).first)
        XCTAssertEqual(story.title, "A made-up headline")
        XCTAssertEqual(story.dek, "A made-up summary.")
        XCTAssertEqual(story.byline, "Pat Example")
        XCTAssertEqual(story.imgs.first?.caption, "A made-up caption.")
        XCTAssertEqual(story.imgs.first?.credit, "Pat Example / ADN")
    }

    func testBylinesWithoutLetters() throws {
        let items = [
            Self.item("alaska-news/2026/12/04/made-up-a/", title: "A", creator: "123 123", paras: Self.plainParas),
            Self.item("alaska-news/2026/12/04/made-up-b/", title: "B", creator: "Pat  Example and 42", paras: Self.plainParas),
        ]
        let stories = try ADNFeed.stories(Self.rss(items), year: 2026)
        XCTAssertEqual(stories[0].byline, "")
        XCTAssertNil(stories[0].author)
        XCTAssertEqual(stories[1].byline, "Pat Example and 42")
        XCTAssertEqual(stories[1].author?.people.map(\.name), ["Pat Example"])
    }

    // MARK: - The story service

    /// A made-up story as the story service writes it (`supabase/functions/story/convert.ts`, made from a
    /// made-up story in the content API's format).
    static let serviceItem = #"""
<item><title><![CDATA[Glacier ferry history & more]]></title><link>https://www.adn.com/alaska-news/2019/05/06/made-up-ferry-history/</link><guid isPermaLink="true">https://www.adn.com/alaska-news/2019/05/06/made-up-ferry-history/</guid><dc:creator><![CDATA[Sam Writer, Lee Reporter]]></dc:creator><description><![CDATA[A made-up summary.]]></description><pubDate>Mon, 06 May 2019 18:00:00 +0000</pubDate><content:encoded><![CDATA[<img src="https://www.adn.com/resizer/v2/INLINEPHOTO00000000000000.JPG?auth=abc123" alt="A made-up ferry at a dock. (Pat Example / ADN)" height="2000" width="3000"/><p>The made-up ferry &lt;a href=&quot;https://www.adn.com/alaska-news/2018/01/02/made-up-dock/&quot;&gt;docked&lt;/a&gt; at a &amp;amp; pier.</p><h3>&lt;b&gt;Glacier ferry route&lt;/b&gt;</h3><p>A second made-up paragraph about the glacier ferry route.</p><p>&lt;script src=&quot;https://example.com/embed.js&quot;&gt;&lt;/script&gt;</p><p>A third made-up paragraph with a few words in it.</p>]]></content:encoded><media:content type="image/jpeg" url="https://www.adn.com/resizer/v2/PROMOPHOTO000000000000000.JPG?auth=abc123"><media:description type="plain"><![CDATA[A made-up ferry. (Pat Example / ADN)]]></media:description><media:credit role="author" scheme="urn:ebu">Pat Example / ADN</media:credit></media:content></item>
"""#

    /// The sections and tags the story service writes as categories (adn.com's own feeds have none).
    func testCategoriesAreSectionsAndTags() throws {
        let item = Self.serviceItem.replacingOccurrences(
            of: "<content:encoded>",
            with: #"<category domain="section">/alaska-news</category><category domain="section">/politics</category>"#
                + #"<category domain="tag">Open &amp; shut</category><category>Made-up series</category>"#
                + #"<category domain="section">not-a-path</category><content:encoded>"#)
        let s = try XCTUnwrap(ADNFeed.stories(Self.rss([item]), year: 2026).first)
        XCTAssertEqual(s.sections, ["/alaska-news", "/politics"])
        XCTAssertEqual(s.tags, ["Open & shut", "Made-up series"])
        XCTAssertEqual(try XCTUnwrap(ADNFeed.stories(Self.rss([Self.serviceItem]), year: 2026).first).sections, [])
    }

    func testTheStoryServiceItemReadsLikeAFeedStory() throws {
        let stories = try ADNFeed.stories(Self.rss([Self.serviceItem]), year: 2026)
        let s = try XCTUnwrap(stories.first)
        XCTAssertEqual(s.id, "https://www.adn.com/alaska-news/2019/05/06/made-up-ferry-history/")
        XCTAssertEqual(s.title, "Glacier ferry history & more")
        XCTAssertEqual(s.dek, "A made-up summary.")
        XCTAssertEqual(s.kicker, "Alaska")
        XCTAssertEqual(s.published, Date(timeIntervalSince1970: 1_557_165_600))
        XCTAssertEqual(s.imgs.count, 1)
        XCTAssertEqual(s.imgs[0].src, "https://www.adn.com/resizer/v2/INLINEPHOTO00000000000000.JPG?auth=abc123")
        XCTAssertEqual(s.imgs[0].caption, "A made-up ferry at a dock.")
        XCTAssertEqual(s.imgs[0].credit, "Pat Example / ADN")
        XCTAssertEqual(s.imgs[0].width, 3000)
        // Paragraphs and the subhead; the embed is left out, as in the feeds.
        XCTAssertEqual(s.paras.count, 4)
        XCTAssertEqual(ADNFeed.plain(s.paras[0]), "The made-up ferry docked at a & pier.")
        XCTAssertEqual(s.paras[0].first { !$0.link.isEmpty }?.link, "https://www.adn.com/alaska-news/2018/01/02/made-up-dock/")
        XCTAssertTrue(s.paras[1].allSatisfy(\.subhead))
        XCTAssertEqual(ADNFeed.plain(s.paras[1]), "Glacier ferry route")
        XCTAssertFalse(s.paras[2].contains { $0.subhead })
    }

    func testStoriesFromTheStoryServiceFindTheirRabbitHoleOnTheShelf() throws {
        let home = [
            Self.item("alaska-news/2026/12/04/made-up-ferry-route/", title: "Glacier ferry route cut for winter",
                      paras: Self.plainParas, imgs: [(0, "Made up.")]),
        ]
        let section = [
            Self.item("alaska-news/2026/11/25/made-up-ferry-glacier/", title: "Glacier ferry crews ready",
                      paras: Self.plainParas, date: "Wed, 25 Nov 2026 12:00:00 +0000"),
        ]
        let shelf = ADNFeed.shelf(items: try ADNFeed.items(Self.rss(home)), more: try ADNFeed.items(Self.rss(section)))
        XCTAssertEqual(shelf.count, 2)
        // The same stories as without the shelf.
        let (stories, extra) = ADNFeed.stories(from: try ADNFeed.items(Self.rss(home)),
                                               more: try ADNFeed.items(Self.rss(section)), year: 2026)
        XCTAssertEqual(stories.map(\.title), ["Glacier ferry route cut for winter"])
        XCTAssertEqual(extra.map(\.title), ["Glacier ferry crews ready"])

        // From the service: one the shelf has (left out) and one it doesn't.
        let fetched = try ADNFeed.items(Self.rss([section[0], Self.serviceItem]))
        let found = ADNFeed.stories(from: fetched, shelf: shelf, year: 2026)
        XCTAssertEqual(found.map(\.title), ["Glacier ferry history & more"])
        let r = found[0].related
        XCTAssertEqual(r.items.first?.why, "link", "its own link first, though the app doesn't have it")
        XCTAssertEqual(r.items.first?.id, "")
        XCTAssertTrue(r.items.contains { $0.why == "topic" && $0.id == stories[0].id },
                      "the glacier ferry stories on the shelf come up")
        XCTAssertTrue(ADNFeed.stories(from: [], shelf: .empty, year: 2026).isEmpty)
    }

    func testStoryLinksForTheStoryService() {
        let runs: [Run] = [
            Run("a", link: "https://www.adn.com/alaska-news/2018/01/02/made-up-dock/?utm_source=x"),
            Run("b", link: "https://www.adn.com/alaska-news/2018/01/02/made-up-dock#top"),
            Run("c", link: "https://www.adn.com/politics/2026/12/01/made-up-vote"),
            Run("d", link: "https://www.adn.com/author/pat-example/"),
            Run("e", link: "https://www.example.com/news/2026/12/01/elsewhere/"),
            Run("f", link: "https://www.adn.com/about/2020/01/01/comment-guidelines/"),
            Run("g", link: "https://www.adn.com/alaska-news/2019/05/06/made-up-ferry-history/"),
            Run("plain text"),
        ]
        let story = Story(id: "https://www.adn.com/alaska-news/2019/05/06/made-up-ferry-history/", title: "",
                          link: "https://www.adn.com/alaska-news/2019/05/06/made-up-ferry-history/", paras: [runs])
        XCTAssertEqual(ADNFeed.storyLinks(story), [
            "https://www.adn.com/alaska-news/2018/01/02/made-up-dock/",
            "https://www.adn.com/politics/2026/12/01/made-up-vote/",
        ])
    }

    func testTheStoryServiceRequest() throws {
        let c = CDP.Config(url: URL(string: "https://example.supabase.co")!, key: "sb_publishable_test")
        let s = CDP.Session(accessToken: "access", refreshToken: "refresh", expiresAt: Date(timeIntervalSince1970: 0),
                            readerID: "reader")
        let r = CDP.linkedStories(c, s, addresses: ["https://www.adn.com/politics/2026/12/01/made-up-vote/"])
        XCTAssertEqual(r.httpMethod, "POST")
        XCTAssertEqual(r.url?.absoluteString, "https://example.supabase.co/functions/v1/story")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Authorization"), "Bearer access")
        XCTAssertEqual(r.value(forHTTPHeaderField: "apikey"), "sb_publishable_test")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(r.httpBody)) as? [String: [String]])
        XCTAssertEqual(body, ["urls": ["https://www.adn.com/politics/2026/12/01/made-up-vote/"]])
    }

    /// A feedback note goes to the relay, signed in as the phone's guest; the GitHub key isn't in the app.
    func testTheFeedbackRelayRequest() throws {
        let c = CDP.Config(url: URL(string: "https://example.supabase.co")!, key: "sb_publishable_test")
        let s = CDP.Session(accessToken: "access", refreshToken: "refresh", expiresAt: Date(timeIntervalSince1970: 0),
                            readerID: "reader")
        let json = Data(#"{"id": "2026-12-05-233012-ab12cd34", "note": "Made up"}"#.utf8)
        let r = CDP.feedback(c, s, json: json, screenshot: Data([0xff, 0xd8, 0xff]))
        XCTAssertEqual(r.httpMethod, "POST")
        XCTAssertEqual(r.url?.absoluteString, "https://example.supabase.co/functions/v1/feedback")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Authorization"), "Bearer access")
        XCTAssertEqual(r.value(forHTTPHeaderField: "apikey"), "sb_publishable_test")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(r.httpBody)) as? [String: Any])
        XCTAssertEqual(body["feedback"] as? String, String(decoding: json, as: UTF8.self))
        XCTAssertEqual(body["screenshot"] as? String, "/9j/")
        let none = CDP.feedback(c, s, json: json, screenshot: nil)
        let noShot = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(none.httpBody)) as? [String: Any])
        XCTAssertTrue(noShot["screenshot"] is NSNull)
    }
}
