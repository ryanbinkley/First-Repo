import XCTest
@testable import EditionsCore

/// The story service's gallery photos (feedback #100), on a made-up answer.
final class GalleryTests: XCTestCase {
    func testTheServicesGalleryPhotosAreRead() {
        let answer = """
        {"videos": {}, "photos": {
          "https://www.adn.com/visual/photos/2026/03/04/in-photos-a-made-up-day/": [
            {"src": "https://www.adn.com/resizer/v2/A.JPG?auth=x", "caption": "A made-up parade. (Pat Example / ADN)",
             "credit": "Pat Example / ADN", "width": 3000, "height": 2000},
            {"src": "https://www.adn.com/resizer/v2/B.JPG?auth=x", "caption": "Made-up dancers.", "credit": "", "width": 0,
             "height": 0},
            {"src": "http://example.com/not-secure.jpg", "caption": "Left out."}
          ],
          "https://www.adn.com/a/2026/03/04/one-photo/": [{"src": "https://www.adn.com/resizer/v2/C.JPG", "caption": ""}]
        }}
        """
        let found = Gallery.parse(Data(answer.utf8))
        XCTAssertEqual(found.count, 1, "one photo is no gallery")
        let list = found["https://www.adn.com/visual/photos/2026/03/04/in-photos-a-made-up-day/"] ?? []
        XCTAssertEqual(list.count, 2)
        XCTAssertEqual(list[0].caption, "A made-up parade.")
        XCTAssertEqual(list[0].credit, "Pat Example / ADN")
        XCTAssertEqual(list[0].width, 3000)
        XCTAssertEqual(list[1].width, 1600, "size unknown: the feeds' guess")
        XCTAssertTrue(Gallery.parse(Data("{\"videos\": {}}".utf8)).isEmpty, "an answer from before galleries")
        XCTAssertTrue(Gallery.parse(Data("not json".utf8)).isEmpty)
    }
}
