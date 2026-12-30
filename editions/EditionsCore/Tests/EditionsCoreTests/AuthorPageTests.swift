import XCTest
@testable import EditionsCore

/// Writers' bios and headshots read from a story's page, on a made-up page shaped like adn.com's: the byline's
/// details in `Fusion.globalContent`'s `credits.by`. None of the names, bios or addresses are real.
final class AuthorPageTests: XCTestCase {
    static let page = #"""
    <!DOCTYPE html><html><head><title>A made-up story</title></head><body><div id="fusion-app"></div>
    <script>window.Fusion=window.Fusion||{};Fusion.arcSite="example";Fusion.globalContent={"_id":"STORY1","headlines":{"basic":"A made-up story"},"credits":{"by":[{"_id":"pat-example","type":"author","name":"Pat Example","description":"Pat Example writes about rivers &amp; roads for the paper.","image":{"url":"https://images.example.com/pat example.png","auth":{"1":"oldsig","2":"newsig"}},"url":"/author/pat-example/","additional_properties":{"original":{"byline":"Pat Example","bio":"An older bio."}}},{"_id":"lee-sample","type":"author","name":"","description":"","image":{"url":""},"additional_properties":{"original":{"byline":"Lee Sample","bio":"Lee Sample covers the city."}}},{"_id":"kim","type":"author","name":"Kim Contributor","additional_properties":{"original":{}}}]}};Fusion.globalContentConfig={"source":"example"};</script>
    </body></html>
    """#

    func testThePagesBylineIsRead() {
        let people = AuthorPage.people(html: Self.page)
        XCTAssertEqual(people.map(\.name), ["Pat Example", "Lee Sample", "Kim Contributor"])
        XCTAssertEqual(people[0].bio, "Pat Example writes about rivers & roads for the paper.")
        XCTAssertEqual(people[0].page, "https://www.adn.com/author/pat-example/")
        // No name of its own: the original byline; no bio of its own: the original bio.
        XCTAssertEqual(people[1].bio, "Lee Sample covers the city.")
        XCTAssertEqual(people[1].img, "")
        XCTAssertEqual(people[1].page, "")
        XCTAssertEqual(people[2].bio, "")
    }

    func testTheHeadshotIsASmallSquareWithTheNewestSignature() {
        let people = AuthorPage.people(html: Self.page)
        XCTAssertEqual(people[0].img,
                       "https://www.adn.com/resizer/v2/https%3A%2F%2Fimages.example.com%2Fpat%20example.png?auth=newsig&width=240&height=240&smart=true")
        // Without a signature, the original.
        XCTAssertEqual(AuthorPage.headshot(["url": "https://images.example.com/a.jpg"]), "https://images.example.com/a.jpg")
        XCTAssertEqual(AuthorPage.headshot(nil), "")
    }

    func testAPageWithoutBylineDetailsHasNoOne() {
        XCTAssertEqual(AuthorPage.people(html: "<html><body>No script here.</body></html>"), [])
        XCTAssertEqual(AuthorPage.people(html: #"<script>Fusion.globalContent={"credits":{}};Fusion.arcSite="x";</script>"#), [])
        XCTAssertEqual(AuthorPage.people(html: #"<script>Fusion.globalContent={"credits":{"by":[{"name":"#), [])
    }

    func testNamesAreFiledWithoutCaseOrExtraSpaces() {
        XCTAssertEqual(AuthorPage.key("  Pat   Example "), "pat example")
        XCTAssertEqual(AuthorPage.key("PAT EXAMPLE"), AuthorPage.key("Pat Example"))
    }

    func testAWritersNewsroomIsReadFromTheBylineAdnShows() {
        func person(_ name: String, _ byline: String) -> AuthorCard.Person? {
            AuthorPage.person(["name": name, "additional_properties": ["original": ["byline": byline]]])
        }
        XCTAssertEqual(person("Amy Example", "Amy Example, The Example Times ")?.org, "The Example Times")
        XCTAssertEqual(person("Amy Example", "Amy Example")?.org, "")
        XCTAssertEqual(person("Amy Example", "Amy Examples, The Example Times")?.org, "", "another name")
        XCTAssertEqual(person("Amy Example", "Amy Example, Anchorage Daily News")?.org, "", "ADN's own")
        XCTAssertEqual(person("Amy Example", "")?.org, "")
    }

    func testTheBylineHasTheNewsroom() {
        func entry(_ name: String, _ org: String) -> AuthorPage.Entry {
            .init(person: .init(name: name, org: org), checked: Date(timeIntervalSince1970: 0), story: "a")
        }
        let known: [String: AuthorPage.Entry] = [
            "amy example": entry("Amy Example", "The Example Times"), "lee sample": entry("Lee Sample", "The Example Times"),
            "pat example": entry("Pat Example", ""), "sam other": entry("Sam Other", "Other Radio"),
        ]
        XCTAssertEqual(AuthorPage.byline("Amy Example", known: known), "Amy Example, The Example Times")
        XCTAssertEqual(AuthorPage.byline("Pat Example", known: known), "Pat Example")
        XCTAssertEqual(AuthorPage.byline("Nobody Known", known: known), "Nobody Known")
        XCTAssertEqual(AuthorPage.byline("", known: known), "")
        XCTAssertEqual(AuthorPage.byline("Amy Example and Lee Sample", known: known),
                       "Amy Example and Lee Sample, The Example Times")
        XCTAssertEqual(AuthorPage.byline("Amy Example, Pat Example and Sam Other", known: known),
                       "Amy Example (The Example Times), Pat Example and Sam Other (Other Radio)")
        // The feed's byline names it already.
        XCTAssertEqual(AuthorPage.byline("Amy Example, Associated Press", known: known), "Amy Example, Associated Press")
        XCTAssertEqual(AuthorPage.byline("Amy Example, The Example Times", known: known), "Amy Example, The Example Times")
    }

    func testStaffWritersAreLookedUpWhenUnknownOrAMonthOld() {
        let card = AuthorCard(label: "About the authors", people: [
            .init(name: "Pat Example"), .init(name: "Lee Sample"), .init(name: "Kim Contributor"),
            .init(name: "Amy Example"), .init(name: "A. Wire Writer", org: "The Example Press"),
        ])
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        let day: TimeInterval = 24 * 60 * 60
        let known: [String: AuthorPage.Entry] = [
            "pat example": .init(person: .init(name: "Pat Example", bio: "A bio."), checked: now - 3 * day, story: "a"),
            "lee sample": .init(person: .init(name: "Lee Sample", bio: "A bio."), checked: now - 40 * day, story: "a"),
            // Kept before newsrooms were read.
            "amy example": .init(person: .init(name: "Amy Example", bio: "A bio."), checked: now - 3 * day),
        ]
        // Pat checked three days ago: not yet. Lee forty days ago: again. Kim never. The wire writer never.
        XCTAssertEqual(AuthorPage.due(card, known: known, story: "b", before: now - 30 * day),
                       ["Lee Sample", "Kim Contributor", "Amy Example"])
    }

    /// A story from another paper has the writer's name typed in, with nothing about them; hours later their own
    /// story showed no bio, for a month.
    func testAWriterFoundWithNoBioIsLookedUpAgainOnTheirNextStory() {
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        let monthAgo = now - 30 * 24 * 60 * 60
        let card = AuthorCard(label: "About the author", people: [.init(name: "Pat Example")])
        let blank = [AuthorCard.Person(name: "Pat Example")]
        var known: [String: AuthorPage.Entry] = AuthorPage.learned([:], found: blank, due: ["Pat Example"],
                                                                   story: "reprint", at: now)
        XCTAssertEqual(AuthorPage.due(card, known: known, story: "reprint", before: monthAgo), [], "not the same page again")
        XCTAssertEqual(AuthorPage.due(card, known: known, story: "own", before: monthAgo), ["Pat Example"])
        // A contributor whose bio is in the story isn't looked up each time.
        let told = AuthorCard(label: "About the author", people: [.init(name: "Pat Example", bio: "Pat is made up.")])
        XCTAssertEqual(AuthorPage.due(told, known: known, story: "own", before: monthAgo), [])

        known = AuthorPage.learned(known, found: [.init(name: "Pat Example", bio: "A bio.")], due: ["Pat Example"],
                                   story: "own", at: now)
        XCTAssertEqual(AuthorPage.filled(card, known: known).people[0].bio, "A bio.")
        XCTAssertEqual(AuthorPage.due(card, known: known, story: "third", before: monthAgo), [])
        // A page without it doesn't lose it, and one that couldn't be read says nothing.
        XCTAssertEqual(AuthorPage.learned(known, found: blank, due: ["Pat Example"], story: "reprint", at: now), known)
        XCTAssertEqual(AuthorPage.learned(known, found: [], due: ["Lee Sample"], story: "x", at: now), known)
        // In the byline but not on the page: no bio, until their next story.
        let missing = AuthorPage.learned([:], found: [.init(name: "Pat Example and Lee Sample")],
                                         due: ["Pat Example", "Lee Sample"], story: "x", at: now)
        XCTAssertEqual(missing["lee sample"]?.person.bio, "")
        XCTAssertEqual(missing["lee sample"]?.story, "x")
    }

    /// What's kept on the phone from an earlier build is read, and looked up again.
    func testAnEarlierBuildsWritersAreRead() throws {
        let old = #"{"pat example":{"person":{"name":"Pat Example","bio":"A bio.","img":"","page":"","org":""},"checked":700000000}}"#
        let known = try JSONDecoder().decode([String: AuthorPage.Entry].self, from: Data(old.utf8))
        XCTAssertEqual(known["pat example"]?.person.bio, "A bio.")
        XCTAssertNil(known["pat example"]?.story)
    }

    func testTheCardTakesWhatThePhoneKnows() {
        let card = AuthorCard(label: "About the authors", people: [
            .init(name: "Pat Example"),
            .init(name: "Kim Contributor", bio: "Kim Contributor is a made-up freelance writer."),
            .init(name: "A. Wire Writer", org: "The Example Press"),
            .init(name: "Amy Example"),
        ])
        let when = Date(timeIntervalSince1970: 0)
        let known: [String: AuthorPage.Entry] = [
            "pat example": .init(person: .init(name: "Pat Example", bio: "Pat Example writes about rivers.",
                                               img: "https://www.adn.com/resizer/v2/x?auth=s&width=240&height=240&smart=true",
                                               page: "https://www.adn.com/author/pat-example/"), checked: when),
            // Looked up, but no bio on the page: the feed's tagline stays.
            "kim contributor": .init(person: .init(name: "Kim Contributor"), checked: when),
            "amy example": .init(person: .init(name: "Amy Example", org: "The Example Times"), checked: when),
        ]
        let out = AuthorPage.filled(card, known: known)
        XCTAssertEqual(out.people[0].bio, "Pat Example writes about rivers.")
        XCTAssertEqual(out.people[0].img, known["pat example"]?.person.img)
        XCTAssertEqual(out.people[0].page, "https://www.adn.com/author/pat-example/")
        XCTAssertEqual(out.people[1].bio, "Kim Contributor is a made-up freelance writer.")
        XCTAssertEqual(out.people[1].img, "")
        XCTAssertEqual(out.people[2], card.people[2])
        XCTAssertEqual(out.people[3].org, "The Example Times", "with no bio, the card names the newsroom")
        XCTAssertEqual(out.label, card.label)
    }
}
