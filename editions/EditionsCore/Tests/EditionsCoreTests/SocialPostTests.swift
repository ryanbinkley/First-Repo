import XCTest
@testable import EditionsCore

/// Posts from X and Instagram in a story, on made-up ones in the markup adn.com's feeds have them in.
final class SocialPostTests: XCTestCase {
    /// Escaped, between two paragraphs, as the section feeds have them.
    static let x = #"&lt;blockquote class="twitter-tweet"&gt;&lt;p lang="en" dir="ltr"&gt;Made-up words &amp;amp; a line.&lt;br&gt;&lt;br&gt;Another!&lt;a href="https://x.com/hashtag/MadeUp?src=hash&amp;amp;ref_src=twsrc%5Etfw"&gt;#MadeUp&lt;/a&gt; &lt;a href="https://t.co/abc123"&gt;pic.twitter.com/abc123&lt;/a&gt;&lt;/p&gt;&amp;mdash; Pat Example — Team (@pat_example) &lt;a href="https://x.com/pat_example/status/1234567890123456789?ref_src=twsrc%5Etfw"&gt;December 4, 2026&lt;/a&gt;&lt;/blockquote&gt;"#
    static let instagram = #"&lt;blockquote class="instagram-media" data-instgrm-captioned data-instgrm-permalink="https://www.instagram.com/reel/MadeUp_-9/?utm_source=ig_embed&amp;amp;utm_campaign=loading" data-instgrm-version="14" style=" background:#FFF; border:0; width:calc(100% - 2px);"&gt;&lt;div style="padding:16px;"&gt; &lt;a href="https://www.instagram.com/reel/MadeUp_-9/?utm_source=ig_embed" target="_blank"&gt; &lt;svg width="50px"&gt;&lt;g&gt;&lt;/g&gt;&lt;/svg&gt; &lt;div&gt;View this post on Instagram&lt;/div&gt;&lt;/a&gt;&lt;p&gt;&lt;a href="https://www.instagram.com/reel/MadeUp_-9/"&gt;A post shared by Pat’s Made-Up Team (@pats.team)&lt;/a&gt;&lt;/p&gt;&lt;/div&gt;&lt;/blockquote&gt;"#
    static let script = #"&lt;script async src="https://platform.twitter.com/widgets.js"&gt;&lt;/script&gt;"#

    private func story(_ paras: [String], imgs: [(at: Int, alt: String)] = [], creator: String = "Pat Example",
                       path: String = "sports/2026/12/04/a-made-up-story/") throws -> Story {
        let data = ADNFeedTests.rss([ADNFeedTests.item(path, title: "A made-up story", creator: creator, paras: paras,
                                                       imgs: imgs)])
        return try XCTUnwrap(ADNFeed.stories(data, year: 2026).first)
    }

    private func posts(_ p: [Run]) -> [SocialPost] { p.compactMap(\.post) }

    func testAPostGoesWithTheParagraphBeforeIt() throws {
        let plain = try story(ADNFeedTests.plainParas, imgs: [(0, "One. (A / ADN)"), (3, "Two. (A / ADN)"), (6, "Three. (A / ADN)")])
        var paras = ADNFeedTests.plainParas
        paras[2] += Self.x + Self.script + Self.instagram
        let s = try story(paras, imgs: [(0, "One. (A / ADN)"), (3, "Two. (A / ADN)"), (6, "Three. (A / ADN)")])
        XCTAssertTrue(s.hasPosts)
        XCTAssertFalse(plain.hasPosts)
        // The paragraphs, the photos' breaks and the words are as they were.
        XCTAssertEqual(s.paras.map { ADNFeed.plain($0) }, plain.paras.map { ADNFeed.plain($0) })
        XCTAssertEqual(s.breaks, plain.breaks)
        XCTAssertEqual(s.wordCount, plain.wordCount)
        XCTAssertEqual(s.mins, plain.mins)
        XCTAssertEqual(s.cardDek, plain.cardDek)
        XCTAssertEqual(s.paras.map { posts($0).count }, [0, 0, 2, 0, 0, 0, 0, 0])

        let x = posts(s.paras[2])[0]
        XCTAssertEqual(x.site, .x)
        XCTAssertEqual(x.address, "https://x.com/pat_example/status/1234567890123456789")
        XCTAssertEqual(x.text, "Made-up words & a line.\n\nAnother! #MadeUp")
        XCTAssertEqual(x.name, "Pat Example — Team")
        XCTAssertEqual(x.handle, "pat_example")
        XCTAssertEqual(x.date, "December 4, 2026")
        let ig = posts(s.paras[2])[1]
        XCTAssertEqual(ig.site, .instagram)
        XCTAssertEqual(ig.address, "https://www.instagram.com/reel/MadeUp_-9/")
        XCTAssertEqual(ig.name, "Pat’s Made-Up Team")
        XCTAssertEqual(ig.handle, "pats.team")
        XCTAssertEqual(ig.text, "")

        XCTAssertEqual(ParagraphPart.parts(s.paras[2]), [.words(plain.paras[2]), .post(x), .post(ig)])
        XCTAssertEqual(ParagraphPart.parts(s.paras[0]), [.words(plain.paras[0])])
    }

    /// The story service has a post in a paragraph of its own, with its script; and a story can open with one.
    func testPostsInAParagraphAndAtTheStart() throws {
        let s = try story(["<p>" + Self.x + Self.script + "</p>"] + ADNFeedTests.plainParas + ["<p>" + Self.instagram + "</p>"])
        XCTAssertEqual(s.paras.count, 8)
        XCTAssertEqual(s.paras[0].first?.post?.site, .x)
        XCTAssertEqual(ADNFeed.plain(s.paras[0]), "Made-up paragraph 1 with a few words in it.")
        XCTAssertEqual(s.paras[7].last?.post?.site, .instagram)
        // Other embeds are still left out, and an ordinary quote isn't a post.
        let t = try story(ADNFeedTests.plainParas + ["<p>" + Self.script + "</p>", "<blockquote><p>Said so.</p></blockquote>"])
        XCTAssertFalse(t.hasPosts)
        XCTAssertEqual(t.paras.count, 9)
        XCTAssertEqual(try story([Self.x]).paras.map { posts($0).count }, [1])
    }

    /// The last paragraph's a line about the author: it goes to the author card, and the post after it stays.
    func testAPostAfterTheAuthorsLineStays() throws {
        let s = try story(ADNFeedTests.plainParas + ["<p>&lt;i&gt;Pat Example is a made-up writer.&lt;/i&gt;</p>" + Self.x])
        XCTAssertEqual(s.author?.people.first?.bio, "Pat Example is a made-up writer.")
        XCTAssertEqual(s.paras.count, 8)
        XCTAssertEqual(posts(s.paras[7]).count, 1)
    }

    func testAPostWithAnInstagramLinkInItsWordsIsFromX() {
        let quote = #"<blockquote class="twitter-tweet"><p>See <a href="https://www.instagram.com/p/abc/">it</a> and <a href="https://x.com/other/status/11">this</a></p>&mdash; Pat (@pat) <a href="https://twitter.com/pat/status/22">Dec. 4</a></blockquote>"#
        XCTAssertEqual(SocialPost(quote: quote)?.address, "https://x.com/pat/status/22")
        XCTAssertNil(SocialPost(quote: #"<blockquote class="twitter-tweet"><p>No address</p></blockquote>"#))
        XCTAssertNil(SocialPost(quote: #"<blockquote class="instagram-media"><a href="https://example.com/">x</a></blockquote>"#))
    }

    /// The homepage's feed leaves posts out: its story takes them from the same story in another feed, after the same words.
    /// Testers' "See stories with posts": posts from both sites first, then the newest.
    func testTheNewestStoriesWithPosts() throws {
        func made(_ day: Int, _ posts: String) throws -> Story {
            var paras = ADNFeedTests.plainParas
            paras[2] += posts
            var s = try story(paras, path: "sports/2026/12/0\(day)/story-\(day)/")
            s.published = Date(timeIntervalSince1970: Double(day) * 86400)
            return s
        }
        let all = [try made(1, Self.x + Self.instagram), try made(4, Self.x), try made(5, ""), try made(3, Self.instagram + Self.x),
                   try made(2, Self.instagram)]
        XCTAssertEqual(ADNFeed.withPosts(all, limit: 9).map(\.id), [3, 0, 1, 4].map { all[$0].id })
        XCTAssertEqual(ADNFeed.withPosts(all).count, 3)
        XCTAssertTrue(ADNFeed.withPosts([all[2]]).isEmpty)
    }

    func testAStoryTakesItsPostsFromAnotherFeed() throws {
        let path = "sports/2026/12/04/a-made-up-story/"
        var paras = ADNFeedTests.plainParas
        paras[2] += Self.x
        paras[5] += Self.instagram
        let whole = try story(paras)
        let bare = try story(Array(ADNFeedTests.plainParas.dropFirst()))
        let filled = bare.taking(postsOf: whole)
        XCTAssertEqual(filled.paras.map { posts($0).count }, [0, 1, 0, 0, 1, 0, 0])
        XCTAssertEqual(filled.taking(postsOf: whole), filled)
        XCTAssertEqual(whole.taking(postsOf: bare), whole)

        // adn.com's latest stories after the homepage's.
        let feed = Feed(morning: [bare]).adding([whole])
        XCTAssertEqual(feed.morning.map(\.hasPosts), [true])
        XCTAssertTrue(feed.moreOfToday.isEmpty)

        // And the section feeds.
        let home = try ADNFeed.items(ADNFeedTests.rss([ADNFeedTests.item(path, title: "A made-up story", paras: ADNFeedTests.plainParas)]))
        let section = try ADNFeed.items(ADNFeedTests.rss([ADNFeedTests.item(path, title: "A made-up story", paras: paras)]))
        let made = ADNFeed.stories(from: home, more: section, year: 2026)
        XCTAssertEqual(made.stories.map { $0.paras.map { posts($0).count } }, [[0, 0, 1, 0, 0, 1, 0, 0]])
        XCTAssertTrue(made.extra.isEmpty)
    }

    /// Kept on the phone and shared with the reader's other devices; a kind of post this build doesn't know is left out.
    func testPostsAreKeptWithTheStory() throws {
        var paras = ADNFeedTests.plainParas
        paras[2] += Self.x
        let s = try story(paras)
        XCTAssertEqual(try JSONDecoder().decode(Story.self, from: JSONEncoder().encode(s)), s)
        let runs = try JSONDecoder().decode([Run].self, from: Data(#"[{"t":"Words"},{"t":"","post":{"site":"other","address":"https://example.com"}}]"#.utf8))
        XCTAssertEqual(runs, [Run("Words"), Run("")])
        // As it was written before there were posts.
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(Run("Words")), as: UTF8.self).contains("post"))
    }

    func testThePageAsksForThePostAndNoTracking() {
        let x = SocialPost(site: .x, address: "https://x.com/pat/status/22").page
        XCTAssertTrue(x.contains(#"<a href="https://x.com/pat/status/22">"#))
        XCTAssertTrue(x.contains(#"data-dnt="true""#))
        XCTAssertTrue(x.contains("https://platform.twitter.com/widgets.js"))
        let ig = SocialPost(site: .instagram, address: "https://www.instagram.com/p/abc/").page
        XCTAssertTrue(ig.contains(#"data-instgrm-permalink="https://www.instagram.com/p/abc/""#))
        XCTAssertTrue(ig.contains("https://www.instagram.com/embed.js"))
        XCTAssertFalse(ig.contains("twitter.com/widgets"))
    }

    /// The script that runs in X's frame reaches the web page as it was meant: its patterns keep their backslashes, and it
    /// calls the app by the right name.
    func testTheVideoScriptIsWhole() {
        XCTAssertTrue(SocialPost.videoScript.contains(#"/\/(\d+)x(\d+)\//.exec("#))
        XCTAssertTrue(SocialPost.videoScript.contains("messageHandlers.postVideo.postMessage("))
    }
}
