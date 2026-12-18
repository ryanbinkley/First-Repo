import XCTest
@testable import EditionsCore

/// Framings set by hand (the owner, Dec. 6, 2026: reframing a photo in a feedback note rather than describing
/// it; later, editors as stories are published). Made-up photos only.
final class HandFramingTests: XCTestCase {
    let phone = ScreenSize(width: 420, height: 912)
    let wide = Photo(src: "demo:harbor", width: 2700, height: 1800, kind: .scene, roi: [0.2, 0.3, 0.8, 0.7])

    /// The same numbers as the art bank's framing page: zoom times the size that covers the screen, and the
    /// point of the photo in the middle of the window above the card (291 points down on this phone).
    func testItPlacesThePhotoAsTheArtBankPageDoes() {
        var p = wide
        p.hand = HandFraming(zoom: 0.79, focusX: 0.5, focusY: 0.5)
        let f = Framing.frame(p, on: phone)
        let s: Double = max(420.0 / 2700, 912.0 / 1800) * 0.79
        XCTAssertEqual(f.scale, s, accuracy: 1e-12)
        XCTAssertEqual(f.x, 210 - 0.5 * 2700 * s, accuracy: 1e-9)
        XCTAssertEqual(f.y, 291 - 0.5 * 1800 * s, accuracy: 1e-9)
        XCTAssertFalse(f.fillsScreen)
        XCTAssertEqual(Framing.openMiddle(phone, inStory: false), 291)
    }

    /// In a story, at the photo's break, the same point is in the middle of the open space above the caption:
    /// lower than on the edition (the owner: "The subject should stay more or less in the middle").
    func testInAStoryThePointMovesDownToTheMiddleOfTheOpenSpace() {
        var p = wide
        p.hand = HandFraming(zoom: 0.79, focusX: 0.5, focusY: 0.5)
        let f = Framing.frame(p, on: phone)
        let middle: Double = Framing.openMiddle(phone, inStory: true)
        XCTAssertEqual(middle, (56 + 712) / 2)
        XCTAssertEqual(f.storyY + 0.5 * f.height, middle, accuracy: 1e-9)
        XCTAssertGreaterThan(f.storyY, f.y + 90)
        XCTAssertEqual(f.placed(storyShare: 1).y, f.storyY)
    }

    /// Reframing starts from the framing on screen: taken as a hand framing, it's drawn the same.
    func testTheAutomaticFramingTakenByHandIsUnchanged() {
        for photo in [wide, Photo(src: "demo:portrait", width: 1067, height: 1600, kind: .subject,
                                  roi: [0.3, 0.15, 0.7, 0.45], anchorX: 0.5, anchorY: 0.28, mainX: 0.5, mainY: 0.28,
                                  solo: true)] {
            for screen in [phone, ScreenSize.mockup, ScreenSize(width: 375, height: 667)] {
                let auto = Framing.frame(photo, on: screen)
                var p = photo
                p.hand = Framing.handFraming(of: auto, on: screen, inStory: false)
                let f = Framing.frame(p, on: screen)
                let tag = "\(photo.src) on \(Int(screen.width))x\(Int(screen.height))"
                XCTAssertEqual(f.scale, auto.scale, accuracy: 1e-9, tag)
                XCTAssertEqual(f.x, auto.x, accuracy: 1e-6, tag)
                XCTAssertEqual(f.y, auto.y, accuracy: 1e-6, tag)
                XCTAssertEqual(f.fillsScreen, auto.fillsScreen, tag)
            }
        }
    }

    /// A drag moves the photo with the finger; a pinch zooms about the middle of the open space.
    func testADragMovesThePhotoAndAPinchZoomsIt() {
        var p = wide
        let start = HandFraming(zoom: 0.8, focusX: 0.5, focusY: 0.5)
        p.hand = start
        let before = Framing.frame(p, on: phone)
        p.hand = Framing.moved(start, dx: 30, dy: -20, p, on: phone)
        let after = Framing.frame(p, on: phone)
        XCTAssertEqual(after.x - before.x, 30, accuracy: 1e-9)
        XCTAssertEqual(after.y - before.y, -20, accuracy: 1e-9)

        let zoomed = Framing.zoomed(start, by: 1.25, p, on: phone)
        XCTAssertEqual(zoomed.zoom, 1.0, accuracy: 1e-12)
        XCTAssertEqual(zoomed.focusX, start.focusX)
        XCTAssertEqual(zoomed.focusY, start.focusY)
        p.hand = zoomed
        XCTAssertTrue(Framing.frame(p, on: phone).fillsScreen)
        // From half the size that shows the whole photo in the open space to four times the fill size.
        XCTAssertEqual(Framing.zoomed(start, by: 100, p, on: phone).zoom, HandFraming.most)
        let least = Framing.zoomed(start, by: 0.01, p, on: phone)
        p.hand = least
        let small = Framing.frame(p, on: phone)
        XCTAssertEqual(small.width, phone.width / 2, accuracy: 1e-9, "the wide photo: half the screen's width")
    }

    /// Zoomed all the way out, past the whole photo on the screen (the owner, Dec. 17, 2026: "it wont always
    /// let me zoom all the way out ... It's constrained by the screen dimensions"): a tall photo, whole on the
    /// screen, went under the card; now it can be shown whole in the open space, and smaller.
    func testATallPhotoZoomsOutPastTheScreen() {
        var p = Photo(src: "demo:tall", width: 1000, height: 2000, kind: .subject, roi: [0.3, 0.2, 0.7, 0.5])
        let cover: Double = max(420.0 / 1000, 912.0 / 2000)
        let least = Framing.zoomed(HandFraming(zoom: 1, focusX: 0.5, focusY: 0.5), by: 0.01, p, on: phone)
        let story = Framing.storyOpening(phone), e = FrameLayout.edition(phone)
        let open: Double = min(story.bottom - story.top, e.cardTop - 14 - e.windowTop)
        XCTAssertEqual(least.zoom * cover * 2000, open / 2, accuracy: 1e-6, "half the open space's height")
        let screenWhole: Double = min(420.0 / 1000, 912.0 / 2000) / cover
        XCTAssertLessThan(least.zoom, screenWhole * 0.6)
        p.hand = least
        XCTAssertFalse(Framing.frame(p, on: phone).fillsScreen)
    }

    /// The owner, Dec. 17, 2026: "Need to be able to move the zoomed out photo anywhere". A photo smaller than
    /// the screen moves with the finger, sideways too (it used to stay in the middle), and up and down past
    /// where the layout held it, and past the screen's edges (feedback #138).
    func testAZoomedOutPhotoMovesAnywhereOnTheScreen() {
        var p = wide
        let start = HandFraming(zoom: 0.25, focusX: 0.5, focusY: 0.5)
        p.hand = start
        let before = Framing.frame(p, on: phone)
        XCTAssertLessThan(before.width, phone.width)
        p.hand = Framing.moved(start, dx: -30, dy: 300, p, on: phone)
        let after = Framing.frame(p, on: phone)
        XCTAssertEqual(after.x - before.x, -30, accuracy: 1e-9, "sideways, with the finger")
        XCTAssertEqual(after.y - before.y, 300, accuracy: 1e-9, "down, over where the card is")
        // Past the corners, until a quarter of it is left on the screen (feedback #138): the bottom right, then
        // the top left.
        let corner = Framing.settled(Framing.moved(start, dx: 5000, dy: 5000, p, on: phone), p, on: phone,
                                     inStory: false)
        XCTAssertEqual(corner.free, true)
        p.hand = corner
        let f = Framing.frame(p, on: phone)
        XCTAssertEqual(f.x, phone.width - 0.25 * f.width, accuracy: 1e-6)
        XCTAssertEqual(f.y, phone.height - 0.25 * f.height, accuracy: 1e-6)
        p.hand = Framing.moved(start, dx: -5000, dy: -5000, p, on: phone)
        let g = Framing.frame(p, on: phone)
        XCTAssertEqual(g.x + g.width, 0.25 * g.width, accuracy: 1e-6)
        XCTAssertEqual(g.y + g.height, 0.25 * g.height, accuracy: 1e-6)
        // Settled, back the other way moves at once.
        p.hand = Framing.moved(corner, dx: -10, dy: -10, p, on: phone)
        XCTAssertEqual(Framing.frame(p, on: phone).x, f.x - 10, accuracy: 1e-6)
        XCTAssertEqual(Framing.frame(p, on: phone).y, f.y - 10, accuracy: 1e-6)
    }

    /// Feedback #138: a photo can be moved anywhere, past the screen's edges too. Dragged past the screen's edge,
    /// it goes on until a quarter of the screen's width of it is left; settled, it stays there, and a drag back
    /// moves it at once.
    func testAPhotoDraggedPastTheEdgeGoesOffIt() {
        var p = wide
        let start = HandFraming(zoom: 1, focusX: 0.5, focusY: 0.5)
        let far = Framing.moved(start, dx: 5000, dy: 0, p, on: phone)
        p.hand = far
        let f = Framing.frame(p, on: phone)
        XCTAssertEqual(f.x, 0.75 * phone.width, accuracy: 1e-9, "a quarter of the screen's width of it left")
        XCTAssertFalse(f.fillsScreen)
        let settled = Framing.settled(far, p, on: phone, inStory: false)
        XCTAssertEqual(settled.free, true)
        p.hand = settled
        XCTAssertEqual(Framing.frame(p, on: phone).x, f.x, accuracy: 1e-9)
        // Back the other way, it moves at once.
        p.hand = Framing.moved(settled, dx: -10, dy: 0, p, on: phone)
        XCTAssertEqual(Framing.frame(p, on: phone).x, f.x - 10, accuracy: 1e-9)
    }

    /// Moved and left inside the screen's edges, a framing is like any other: it isn't marked as past them.
    func testAPhotoMovedWithinTheEdgesIsntFree() {
        var p = wide
        let start = HandFraming(zoom: 1.4, focusX: 0.5, focusY: 0.5)
        p.hand = start
        let settled = Framing.settled(Framing.moved(start, dx: 20, dy: 0, p, on: phone), p, on: phone,
                                      inStory: false)
        XCTAssertNil(settled.free)
    }

    /// Framings not put past the screen's edges by hand (from before, from the art bank, read back from a
    /// frame) still cover the screen when the photo does: a point near the photo's edge stops at the screen's.
    func testAFramingNotDraggedPastTheEdgeStillCoversTheScreen() {
        var p = wide
        p.hand = HandFraming(zoom: 1, focusX: 0, focusY: 0.5)
        let f = Framing.frame(p, on: phone)
        XCTAssertEqual(f.x, 0, accuracy: 1e-9)
        XCTAssertTrue(f.fillsScreen)
        p.hand = HandFraming(zoom: 1, focusX: 0, focusY: 0.5, free: true)
        XCTAssertEqual(Framing.frame(p, on: phone).x, phone.width / 2, accuracy: 1e-9, "put there by hand")
    }

    /// Reframed in a story, the point at the open space's middle there is the one at the window's middle on
    /// the edition.
    func testReframedInAStoryItsTheSameFramingOnTheEdition() {
        var p = wide
        p.hand = HandFraming(zoom: 0.8, focusX: 0.4, focusY: 0.55)
        let f = Framing.frame(p, on: phone)
        let inStory = Framing.handFraming(of: f, on: phone, inStory: true)
        let onEdition = Framing.handFraming(of: f, on: phone, inStory: false)
        XCTAssertEqual(inStory.zoom, 0.8, accuracy: 1e-9)
        XCTAssertEqual(inStory.focusX, 0.4, accuracy: 1e-9)
        XCTAssertEqual(inStory.focusY, 0.55, accuracy: 1e-9)
        XCTAssertEqual(onEdition.focusY, 0.55, accuracy: 1e-9)
    }

    /// A hand framing replaces the automatic one everywhere: a grid's portrait isn't cut out on the edition,
    /// the reasons say so, and it's kept with the photo.
    func testAHandFramingIsUsedAndKept() throws {
        var grid = Photo(src: "demo:grid", width: 2000, height: 1000, kind: .subject, roi: [0.1, 0.1, 0.4, 0.9],
                         cell: [0, 0, 0.5, 1], cellRegion: [0.1, 0.1, 0.4, 0.9])
        XCTAssertNotNil(Framing.editionFrame(grid, on: phone))
        grid.hand = HandFraming(zoom: 0.9, focusX: 0.3, focusY: 0.5)
        XCTAssertNil(Framing.editionFrame(grid, on: phone))
        XCTAssertEqual(Framing.shown(grid, on: phone), Framing.frame(grid, on: phone))
        let why = Framing.reasons(grid, on: phone)
        XCTAssertEqual(why.count, 1)
        XCTAssertTrue(why[0].hasPrefix("framed by hand: zoom 90% of the size that fills the screen"), why[0])
        let data = try JSONEncoder().encode(grid)
        XCTAssertEqual(try JSONDecoder().decode(Photo.self, from: data).hand, grid.hand)
        XCTAssertNil(try JSONDecoder().decode(Photo.self, from: Data("{\"src\":\"x\"}".utf8)).hand)
    }

    /// A photo with plain bars in its file: the hand framing is of the picture inside them, as the automatic
    /// one is.
    func testAPhotoWithBarsIsReframedInsideThem() {
        var p = Photo(src: "demo:bars", width: 2000, height: 2000, kind: .scene, content: [0, 0.2, 1, 0.8])
        let auto = Framing.frame(p, on: phone)
        p.hand = Framing.handFraming(of: auto, on: phone, inStory: false)
        let f = Framing.frame(p, on: phone)
        XCTAssertEqual(f.crop, [0, 0.2, 1, 0.8])
        XCTAssertEqual(f.scale, auto.scale, accuracy: 1e-9)
        XCTAssertEqual(f.height / f.width, 0.6, accuracy: 1e-9)
    }
}
