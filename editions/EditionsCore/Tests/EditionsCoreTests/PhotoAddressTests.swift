import XCTest
@testable import EditionsCore

/// Feedback #187, on made-up pages and photos: a photo is asked for at the size the app needs, with the signature
/// adn.com's pages carry, not as the original the feeds link.
final class PhotoAddressTests: XCTestCase {
    private let original = "https://cloudfront-us-east-1.images.arcpublishing.com/adn/MADEUPPHOTO0000000000000AA.JPG"
    private let signature = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
    private let other = "fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210"

    func testAnOriginalIsAskedForAtASize() {
        XCTAssertEqual(PhotoAddress.file(original), "MADEUPPHOTO0000000000000AA.JPG")
        XCTAssertEqual(PhotoAddress.sized(original, side: 2600, signature: signature),
                       "https://www.adn.com/resizer/v2/MADEUPPHOTO0000000000000AA.JPG?auth=\(signature)&width=2600")
        // A tall photo: its height is its longest side.
        XCTAssertEqual(PhotoAddress.sized(original, side: 640, shape: .init(tall: true, longest: 4000), signature: signature),
                       "https://www.adn.com/resizer/v2/MADEUPPHOTO0000000000000AA.JPG?auth=\(signature)&height=640")
        // Without its signature there's only the original.
        XCTAssertNil(PhotoAddress.sized(original, side: 2600))
    }

    func testASmallPhotoIsntEnlarged() {
        let small = PhotoAddress.Shape(Photo(src: original, width: 900, height: 1200))
        XCTAssertEqual(small, .init(tall: true, longest: 1200))
        XCTAssertEqual(PhotoAddress.sized(original, side: 2600, shape: small, signature: signature)?.hasSuffix("&height=1200"), true)
        XCTAssertEqual(PhotoAddress.sized(original, side: 640, shape: small, signature: signature)?.hasSuffix("&height=640"), true)
        // A photo whose size the feed doesn't give isn't held to the app's stand-in for it.
        XCTAssertEqual(PhotoAddress.Shape(Photo(src: original)), .init())
    }

    func testThePhotosOfTheStoryServiceGetASize() {
        let served = "https://www.adn.com/resizer/v2/MADEUPPHOTO0000000000000AA.JPG?auth=\(signature)"
        XCTAssertEqual(PhotoAddress.sized(served, side: 2600), served + "&width=2600")
        // The end card's scenery and the writers' headshots name theirs.
        XCTAssertNil(PhotoAddress.sized(served + "&width=1600", side: 2600))
        XCTAssertNil(PhotoAddress.sized(served + "&width=240&height=240&smart=true", side: 640))
    }

    func testPicturesFromElsewhereStayAsTheyAre() {
        for src in ["demo:10:scene", "https://images.example.com/adn/a.jpg", "", "https://www.adn.com/a.jpg",
                    "https://cloudfront-us-east-1.images.arcpublishing.com/other/A.JPG",
                    "https://cloudfront-us-east-1.images.arcpublishing.com/adn/more/A.JPG",
                    "https://www.adn.com/resizer/v2/A.JPG"] {
            XCTAssertNil(PhotoAddress.file(src), src)
            XCTAssertNil(PhotoAddress.sized(src, side: 2600, signature: signature), src)
        }
    }

    func testAPagesSignaturesAreRead() {
        let lead = #"{"type":"image","auth":{"1":"\#(signature)"},"url":"\#(original)"}"#
        let second = original.replacingOccurrences(of: "AA.JPG", with: "BB.jpg")
        let inside = #"{"type":"image","auth":{"1":"\#(signature)","2":"\#(other)"},"url":"\#(second)"}"#
        // A story's page: its lead photo and those in its text. The newest signature counts.
        let story = #"<script>Fusion.globalContent={"promo_items":{"basic":\#(lead)},"content_elements":[{"type":"text"},\#(inside)]};Fusion.globalContentConfig={};</script>"#
        XCTAssertEqual(PhotoAddress.signatures(html: story),
                       ["MADEUPPHOTO0000000000000AA.JPG": signature, "MADEUPPHOTO0000000000000BB.jpg": other])
        // The homepage: lists of stories, with their lead photos.
        let home = #"<script>Fusion.globalContent={};Fusion.contentCache={"list":{"a":{"data":{"content_elements":[{"promo_items":{"basic":\#(lead)}}]}}}};Fusion.layout="x";</script>"#
        XCTAssertEqual(PhotoAddress.signatures(html: home), ["MADEUPPHOTO0000000000000AA.JPG": signature])
    }

    func testAPageWithoutThemGivesNone() {
        XCTAssertEqual(PhotoAddress.signatures(html: "<html><body>Nothing here.</body></html>"), [:])
        // Not a signature, or not one of adn.com's photos.
        let odd = #"Fusion.globalContent={"a":{"auth":{"1":"x&y=1"},"url":"\#(original)"},"b":{"auth":{"1":"\#(signature)"},"url":"https://images.example.com/adn/A.JPG"}};Fusion.b={};"#
        XCTAssertEqual(PhotoAddress.signatures(html: odd), [:])
    }
}
