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

    func testStaffWritersAreLookedUpWhenUnknownOrAMonthOld() {
        let card = AuthorCard(label: "About the authors", people: [
            .init(name: "Pat Example"), .init(name: "Lee Sample"), .init(name: "Kim Contributor"),
            .init(name: "A. Wire Writer", org: "The Example Press"),
        ])
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        let monthAgo = now.addingTimeInterval(-30 * 24 * 60 * 60)
        let checked: [String: Date] = [
            "pat example": now.addingTimeInterval(-3 * 24 * 60 * 60),
            "lee sample": now.addingTimeInterval(-40 * 24 * 60 * 60),
        ]
        // Pat checked three days ago: not yet. Lee forty days ago: again. Kim never. The wire writer never.
        XCTAssertEqual(AuthorPage.due(card, checked: checked, before: monthAgo), ["Lee Sample", "Kim Contributor"])
    }

    func testTheCardTakesWhatThePhoneKnows() {
        let card = AuthorCard(label: "About the authors", people: [
            .init(name: "Pat Example"),
            .init(name: "Kim Contributor", bio: "Kim Contributor is a made-up freelance writer."),
            .init(name: "A. Wire Writer", org: "The Example Press"),
        ])
        let known: [String: AuthorCard.Person] = [
            "pat example": .init(name: "Pat Example", bio: "Pat Example writes about rivers.",
                                 img: "https://www.adn.com/resizer/v2/x?auth=s&width=240&height=240&smart=true",
                                 page: "https://www.adn.com/author/pat-example/"),
            // Looked up, but no bio on the page: the feed's tagline stays.
            "kim contributor": .init(name: "Kim Contributor"),
        ]
        let out = AuthorPage.filled(card, known: known)
        XCTAssertEqual(out.people[0].bio, "Pat Example writes about rivers.")
        XCTAssertEqual(out.people[0].img, known["pat example"]?.img)
        XCTAssertEqual(out.people[0].page, "https://www.adn.com/author/pat-example/")
        XCTAssertEqual(out.people[1].bio, "Kim Contributor is a made-up freelance writer.")
        XCTAssertEqual(out.people[1].img, "")
        XCTAssertEqual(out.people[2], card.people[2])
        XCTAssertEqual(out.label, card.label)
    }
}
