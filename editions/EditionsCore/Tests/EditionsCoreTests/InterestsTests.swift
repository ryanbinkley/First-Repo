import XCTest
@testable import EditionsCore

/// The onboarding engine: what a story is about, the first launch's sample, scores from ratings and editions
/// ranked by them. All stories here are made up.
final class InterestsTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func story(_ id: String, _ path: String, title: String = "A headline", text: String = "",
                       byline: String = "By Jane Doe", photo: Bool = true, tone: String = "civic",
                       daysOld: Double = 1) -> Story {
        Story(id: id, title: title, byline: byline, link: "https://www.adn.com/\(path)/2026/12/08/\(id)/",
              tone: tone, imgs: photo ? [Photo(src: "https://example.com/\(id).jpg")] : [],
              paras: text.isEmpty ? [] : [[Run(text)]], published: now.addingTimeInterval(-daysOld * 86400))
    }

    // MARK: - What a story is about

    func testTopicsComeFromTheSection() {
        XCTAssertEqual(StoryTraits(story("a", "politics")).topic, .politics)
        XCTAssertEqual(StoryTraits(story("b", "alaska-life/advice")).topic, .advice)
        XCTAssertEqual(StoryTraits(story("c", "outdoors-adventure/iditarod")).topic, .sports)
        XCTAssertEqual(StoryTraits(story("d", "outdoors-adventure")).topic, .outdoors)
        XCTAssertEqual(StoryTraits(story("e", "alaska-news/wildlife")).topic, .outdoors)
        XCTAssertEqual(StoryTraits(story("f", "alaska-news/crime-courts")).topic, .crime)
        XCTAssertEqual(StoryTraits(story("g", "opinions/editorials")).topic, .opinion)
        XCTAssertEqual(StoryTraits(story("h", "arts")).topic, .arts)
    }

    func testPlaces() {
        // Wire stories are Outside, whatever they name.
        let wire = StoryTraits(story("w", "nation-world", text: "In Juneau and Juneau.", byline: "Associated Press"))
        XCTAssertEqual(wire.place, .outside)
        XCTAssertTrue(wire.wire)
        // A place subsection.
        XCTAssertEqual(StoryTraits(story("a", "alaska-news/anchorage")).place, .anchorage)
        // The place named most in the headline, summary and opening.
        let matsu = story("m", "alaska-news", title: "Wasilla council votes",
                          text: "Palmer and Wasilla officials met in Anchorage.")
        XCTAssertEqual(StoryTraits(matsu).place, .matSu)
        // A tie, or nothing named: Alaska as a whole.
        XCTAssertEqual(StoryTraits(story("t", "alaska-news", text: "Bethel and Fairbanks.")).place, .statewide)
        XCTAssertEqual(StoryTraits(story("n", "alaska-news", text: "A statewide program.")).place, .statewide)
        // Politics is about Alaska as a whole, though the Legislature sits in Juneau.
        XCTAssertEqual(StoryTraits(story("p", "politics", text: "In Juneau, lawmakers in Juneau...")).place, .statewide)
        // Whole words only: a homeroom isn't Homer.
        XCTAssertEqual(StoryTraits(story("h", "alaska-news/education", text: "The homeroom teacher.")).place, .statewide)
    }

    /// The other sections a story is published to (from the story service): a more precise topic for one filed
    /// under plain Alaska news or a place, and a place for one with none in its address. Its own section's
    /// topic, when it has one, stays.
    func testOtherSectionsItsPublishedTo() {
        var s = story("a", "alaska-news/anchorage")
        s.sections = ["/alaska-news/anchorage", "/visual/photos", "/alaska-news/education"]
        XCTAssertEqual(StoryTraits(s).topic, .education)
        XCTAssertEqual(StoryTraits(s).place, .anchorage)
        var p = story("p", "politics", text: "Lawmakers in Juneau.")
        p.sections = ["/politics", "/alaska-news/mat-su"]
        XCTAssertEqual(StoryTraits(p).topic, .politics)
        XCTAssertEqual(StoryTraits(p).place, .matSu)
        var n = story("n", "alaska-news", text: "Bethel and Fairbanks.")
        XCTAssertEqual(StoryTraits(n).topic, .news)
        n.sections = ["/alaska-news", "/business-economy"]
        XCTAssertEqual(StoryTraits(n).topic, .business)
        XCTAssertEqual(StoryTraits(n).place, .statewide)
        // The story service's answer, read onto a story that has none of its own.
        let json = #"{"videos": {}, "topics": {"https://www.adn.com/alaska-news/2026/12/08/t/": "#
            + #"{"sections": ["/alaska-news", "/sports/high-school-sports", "no-slash"], "tags": ["Made-up series"]}, "#
            + #""https://www.adn.com/alaska-news/2026/12/08/u/": {"sections": [], "tags": []}}}"#
        let found = StoryTopics.parse(Data(json.utf8))
        XCTAssertEqual(Array(found.keys), ["https://www.adn.com/alaska-news/2026/12/08/t/"])
        let t = story("t", "alaska-news").with(found["https://www.adn.com/alaska-news/2026/12/08/t/"])
        XCTAssertEqual(t.sections, ["/alaska-news", "/sports/high-school-sports"])
        XCTAssertEqual(t.tags, ["Made-up series"])
        XCTAssertEqual(StoryTraits(t).topic, .sports)
        XCTAssertEqual(StoryTopics.parse(Data("not json".utf8)), [:])
        // Kept with the story.
        let back = try? JSONDecoder().decode(Story.self, from: JSONEncoder().encode(t))
        XCTAssertEqual(back?.sections, t.sections)
        XCTAssertEqual(back?.tags, t.tags)
    }

    // MARK: - Scores

    func testScoresShrinkWhileThereAreFewRatings() {
        var i = Interests()
        XCTAssertTrue(i.isEmpty)
        i.rate(story("s1", "sports"), .up, at: now, source: "onboarding")
        XCTAssertEqual(i.score(.sports), 0.5, accuracy: 1e-9)
        i.rate(story("s2", "sports"), .up, at: now, source: "onboarding")
        i.rate(story("s3", "sports"), .down, at: now, source: "story_end")
        XCTAssertEqual(i.score(.sports), 0.25, accuracy: 1e-9)
        XCTAssertEqual(i.count(.sports), 3)
        // Rating a story again replaces the first rating.
        i.rate(story("s3", "sports"), .up, at: now, source: "story_end")
        XCTAssertEqual(i.count(.sports), 3)
        XCTAssertEqual(i.score(.sports), 0.75, accuracy: 1e-9)
        XCTAssertEqual(i.rating(for: "s3"), .up)
        XCTAssertEqual(i.score(.politics), 0)
    }

    // MARK: - Ranking

    func testInterestsMoveStoriesUpAndKeepASlotForSomethingNew() {
        var i = Interests()
        for k in 1...3 { i.rate(story("r\(k)", "sports"), .up, at: now, source: "onboarding") }
        i.rate(story("r4", "politics"), .down, at: now, source: "onboarding")
        i.rate(story("r5", "politics"), .down, at: now, source: "onboarding")
        let pool: [Story] = [story("p1", "politics"), story("a1", "arts"), story("b1", "business-economy")]
            + (1...5).map { story("x\($0)", "sports") }
        let picks = i.pick(pool, count: 5)
        // What they rated up first, in the editors' order; the first sports story was 4th in the feed.
        XCTAssertEqual(picks.map(\.story.id), ["x1", "x2", "x3", "x4", "a1"])
        XCTAssertEqual(picks[0].why.rule, .interest)
        XCTAssertEqual(picks[0].why.rank, 4)
        XCTAssertEqual(picks[0].why.because, "you rated sports interesting")
        // The last slot: the editors' first story of a topic not rated up nor down (politics was rated down).
        XCTAssertEqual(picks[4].why.rule, .outside)
        XCTAssertFalse(picks.contains { $0.story.id == "p1" })
    }

    func testARatingDownSinksAStoryBelowTheUnrated() {
        var i = Interests()
        i.rate(story("r1", "politics"), .down, at: now, source: "onboarding")
        i.rate(story("r2", "politics"), .down, at: now, source: "onboarding")
        let pool: [Story] = [story("p1", "politics"), story("a1", "arts"), story("b1", "business-economy")]
        XCTAssertEqual(i.pick(pool, count: 2).map(\.story.id), ["a1", "b1"])
    }

    func testTheTopStoriesAndSavedOnesStayFirst() {
        var reader = Reader()
        let fresh: [Story] = (1...12).map { story("s\($0)", $0 == 12 ? "sports" : "politics") }
        reader.toggleSave("s10")
        var i = Interests()
        for k in 1...3 { i.rate(story("r\(k)", "sports"), .up, at: now, source: "onboarding") }
        let next = reader.nextEdition(all: fresh, fresh: fresh, interests: i, now: now)
        XCTAssertEqual(next.list.prefix(4).map(\.id), ["s1", "s2", "s3", "s10"])
        XCTAssertEqual(next.why[0].rule, .top)
        XCTAssertEqual(next.why[3].rule, .saved)
        XCTAssertEqual(next.list[4].id, "s12", "the sports story leads the rest")
        XCTAssertEqual(next.list.count, Reader.editionSize)
        // Without ratings, the feed's order, as before.
        let plain = reader.nextEdition(all: fresh, fresh: fresh, now: now)
        XCTAssertEqual(plain.list[4].id, "s4")
        XCTAssertEqual(plain.why[4].rule, .feed)
    }

    /// Dec. 11, 2026: the homepage's features from weeks before, low on its list, were ranked up past the day's
    /// news by the reader's interests ("there are old stories included in my edition"). They aren't now, while
    /// there's anything newer.
    func testInterestsDontRankUpAStoryMoreThanThreeDaysOld() {
        var i = Interests()
        for k in 1...3 { i.rate(story("r\(k)", "alaska-news/education"), .up, at: now, source: "onboarding") }
        let fresh: [Story] = (1...6).map { story("n\($0)", "nation-world", byline: "Associated Press") }
            + [story("old", "alaska-news/education", daysOld: 15), story("new", "alaska-news/education")]
        let next = Reader().nextEdition(all: fresh, fresh: fresh, size: 7, interests: i, now: now)
        XCTAssertEqual(next.list.count, 7)
        XCTAssertFalse(next.list.map(\.id).contains("old"))
        XCTAssertEqual(next.list[3].id, "new", "the new education story is ranked up")
        // With one more place than new stories, it fills the last one.
        let more = Reader().nextEdition(all: fresh, fresh: fresh, size: 8, interests: i, now: now)
        XCTAssertEqual(more.list.last?.id, "old")
        XCTAssertEqual(more.why.last?.rule, .older)
    }

    // MARK: - The first launch's sample

    private var pool: [Story] {
        [
            story("top1", "alaska-news/anchorage"),
            story("pol", "politics"),
            story("pol2", "politics"),
            story("crime", "alaska-news/crime-courts", tone: "quiet"),
            story("out-old", "outdoors-adventure", daysOld: 6),
            story("out", "outdoors-adventure"),
            story("spo-nophoto", "sports", photo: false),
            story("spo", "sports"),
            story("kenai", "alaska-news", text: "Soldotna and Homer residents."),
            story("op", "opinions"),
            story("biz", "business-economy"),
            story("nw", "nation-world", byline: "Associated Press"),
            story("arts", "arts"),
            story("adv", "alaska-life/advice"),
            story("edu", "alaska-news/education"),
        ]
    }

    func testTheSampleCoversEachKindOfStoryInOrder() {
        let picks = OnboardingSample.pick(from: pool, variant: .a, now: now, skip: 1)
        XCTAssertEqual(picks.map(\.story.id), ["pol", "out", "spo", "kenai", "op", "biz", "nw", "arts"])
        XCTAssertEqual(picks.map(\.slot), OnboardingSample.Slot.allCases.map { Optional($0) })
        // The other half of readers get an advice column last.
        XCTAssertEqual(OnboardingSample.pick(from: pool, variant: .b, now: now, skip: 1).last?.story.id, "adv")
    }

    func testAMissingKindIsFilledWithAnotherKind() {
        let noSports = pool.filter { !$0.link.contains("/sports/") }
        let picks = OnboardingSample.pick(from: noSports, variant: .a, now: now, skip: 1)
        XCTAssertEqual(picks.count, 8)
        XCTAssertFalse(picks.contains { $0.story.id == "crime" }, "no crime or tragedy")
        XCTAssertEqual(picks.last?.slot, nil)
        XCTAssertEqual(picks.last?.story.id, "adv", "a kind of story not yet in the sample")
    }

    func testVariantsAreStablePerPhone() {
        XCTAssertEqual(OnboardingSample.Variant.of("0f377a8f"), OnboardingSample.Variant.of("0f377a8f"))
        XCTAssertNotEqual(OnboardingSample.Variant.of("a"), OnboardingSample.Variant.of("b"))
    }

    // MARK: - The question at the end of stories

    func testTheQuestionAtStoryEndsGetsRarerAndStops() {
        var o = Onboarding(variant: .a)
        XCTAssertEqual(o.label, "1a")
        let s = story("q", "politics")
        XCTAssertFalse(o.asksAtEnd(of: s, now: now), "not before the first launch's ratings")
        o.finishedAt = now
        XCTAssertTrue(o.asksAtEnd(of: s, now: now.addingTimeInterval(86400)))
        for k in 1...3 { o.interests.rate(story("p\(k)", "politics"), .up, at: now, source: "story_end") }
        XCTAssertFalse(o.asksAtEnd(of: s, now: now.addingTimeInterval(86400)), "enough about politics")
        XCTAssertTrue(o.asksAtEnd(of: story("p1", "politics"), now: now.addingTimeInterval(86400)), "rated: shown")
        XCTAssertTrue(o.asksAtEnd(of: story("z", "sports"), now: now.addingTimeInterval(86400)))
        XCTAssertFalse(o.asksAtEnd(of: story("z", "sports"), now: now.addingTimeInterval(15 * 86400)), "after two weeks")
    }
}
