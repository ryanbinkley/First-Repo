import XCTest
@testable import EditionsCore

/// The framing rules from the owner's feedback of Dec. 5, 2026, on made-up photos: maps and diagrams are shown
/// whole; people and animals aren't cut by the screen's sides; a scene is centered where the eye goes.
final class FramingRulesTests: XCTestCase {
    let phone = ScreenSize(width: 420, height: 912)

    /// Feedback #8.
    func testAMapIsShownWhole() {
        let sizes: [(Double, Double)] = [(1760, 990), (900, 1600)]
        for (w, h) in sizes {
            let map = Photo(src: "demo:map", width: w, height: h, kind: .scene, whole: true)
            let f = Framing.frame(map, on: phone)
            XCTAssertEqual(f.scale, min(phone.width / w, phone.height / h), accuracy: 1e-9)
            XCTAssertGreaterThanOrEqual(f.x, -1e-9)
            XCTAssertLessThanOrEqual(f.x + f.width, phone.width + 1e-9)
            XCTAssertGreaterThanOrEqual(f.y, -1e-9)
            XCTAssertLessThanOrEqual(f.y + f.height, phone.height + 1e-9)
            XCTAssertEqual([f.driftXMin, f.driftXMax, f.driftYMin, f.driftYMax], [0, 0, 0, 0])
        }
        let why = Framing.reasons(Photo(src: "demo:map", width: 1760, height: 990, whole: true), on: phone)
        XCTAssertTrue(why.contains("a map, chart or diagram: the whole of it is shown"), why.joined(separator: " | "))
    }

    /// Feedback #5: a person and a dog across 60% of a wide photo, which the screen's sides cut before.
    func testPeopleAndAnimalsAreNotCutByTheSides() {
        let roi: [Double] = [0.03, 0.12, 0.81, 0.76]
        let plain = Photo(src: "demo:walk", width: 1012, height: 714, kind: .scene, roi: roi, anchorX: 0.42, anchorY: 0.39)
        var photo = plain
        photo.keep = [0.15, 0.3, 0.75, 0.95]
        photo.keepLabel = "the person and the dog"
        let before = Framing.frame(plain, on: phone)
        let f = Framing.frame(photo, on: phone)
        XCTAssertLessThan(f.scale, before.scale)
        let drifts: [Double] = [f.driftXMin, 0, f.driftXMax]
        for d in drifts {
            XCTAssertGreaterThanOrEqual(f.x + d + 0.15 * f.width, -1e-6)
            XCTAssertLessThanOrEqual(f.x + d + 0.75 * f.width, phone.width + 1e-6)
        }
        // It still covers the screen's width.
        XCTAssertLessThanOrEqual(f.x, 1e-9)
        XCTAssertGreaterThanOrEqual(f.x + f.width, phone.width - 1e-6)
        let why = Framing.reasons(photo, on: phone)
        XCTAssertTrue(why.contains { $0.hasPrefix("smaller, so the screen's sides don't cut the person and the dog") },
                      why.joined(separator: " | "))
    }

    /// Feedback #4: one person centered, their dogs off to one side. The photo moves to show the dogs too.
    func testThePersonsDogsAreShownToo() {
        var photo = Photo(src: "demo:skijor", width: 3024, height: 4032, kind: .subject, roi: [0.31, 0.32, 0.5, 0.49],
                          anchorX: 0.4, anchorY: 0.39, mainX: 0.4, mainY: 0.39, solo: true)
        let before = Framing.frame(photo, on: phone)
        XCTAssertGreaterThan(before.x + 0.85 * before.width, phone.width, "the made-up dogs start off the screen")
        photo.keep = [0.3, 0.35, 0.85, 0.9]
        photo.keepLabel = "the person and the dogs"
        let f = Framing.frame(photo, on: phone)
        XCTAssertGreaterThanOrEqual(f.x + 0.3 * f.width, -1e-6)
        XCTAssertLessThanOrEqual(f.x + 0.85 * f.width, phone.width + 1e-6)
        // The person's face is still on the screen, and the photo still fills it.
        XCTAssertGreaterThan(f.x + 0.4 * f.width, 0)
        XCTAssertTrue(f.fillsScreen)
    }

    /// Feedback #6: a scene is centered where the eye goes, not on the middle of its region.
    func testASceneIsCenteredWhereTheEyeGoes() {
        let plane = Photo(src: "demo:plane", width: 1760, height: 1320, kind: .scene, roi: [0.23, 0.28, 1, 0.86],
                          anchorX: 0.67, anchorY: 0.57, mainX: 0.67, mainY: 0.57)
        let f = Framing.frame(plane, on: phone)
        XCTAssertEqual(f.x + 0.67 * f.width, phone.width / 2, accuracy: 1e-6)
    }

    /// Feedback #7 (the owner liked it): the main animal, where the eye goes, in the middle.
    func testTheMainAnimalStaysInTheMiddle() {
        let walrus = Photo(src: "demo:walrus", width: 1760, height: 1320, kind: .scene, roi: [0.11, 0.14, 0.89, 0.72],
                           anchorX: 0.48, anchorY: 0.43, mainX: 0.48, mainY: 0.43)
        let f = Framing.frame(walrus, on: phone)
        XCTAssertEqual(f.x + 0.48 * f.width, phone.width / 2, accuracy: 1e-6)
    }

    /// Feedback #3: with no people, an object that stands out (a truck far off on the right) is the focus, and
    /// stays whole on the screen.
    func testAnObjectThatStandsOutIsOnTheScreen() {
        let truck = Detections.Thing(x: 0.74, y: 0.55, w: 0.14, h: 0.1, confidence: 0.9)
        let p = PhotoAnalysis.analyze(Photo(src: "https://example.com/t.jpg", width: 1760, height: 1174),
                                      Detections(objects: [truck]))
        XCTAssertEqual(p.anchorX!, 0.81, accuracy: 1e-9)
        let f = Framing.frame(p, on: phone)
        let drifts: [Double] = [f.driftXMin, 0, f.driftXMax]
        for d in drifts {
            XCTAssertGreaterThanOrEqual(f.x + d + 0.74 * f.width, -1e-6)
            XCTAssertLessThanOrEqual(f.x + d + 0.88 * f.width, phone.width + 1e-6)
        }
        // Before, the middle of the photo's region was on the screen, and the truck wasn't.
        let middle = Framing.frame(Photo(src: "demo:t", width: 1760, height: 1174), on: phone)
        XCTAssertGreaterThan(middle.x + 0.74 * middle.width, phone.width)
    }

    /// #9: a group too wide for the screen, centered on its main person: the next person's head isn't cut
    /// in half by the side of the screen, and the drift doesn't cut it either.
    func testNoHeadIsCutInHalf() {
        let photo = Photo(src: "demo:group", width: 1650, height: 1100, kind: .subject, roi: [0.2, 0.1, 0.75, 0.6],
                          anchorX: 0.45, anchorY: 0.3, mainX: 0.3, mainY: 0.3, groupWidth: 0.5,
                          heads: [0.24, 0.36, 0.45, 0.6])
        let f = Framing.frame(photo, on: phone)
        let drifts: [Double] = [f.driftXMin, 0, f.driftXMax]
        for d in drifts {
            for h in photo.headSpans {
                let a: Double = f.x + d + h.x0 * f.width, b: Double = f.x + d + h.x1 * f.width
                let cut: Bool = (a < -0.5 && b > 0.5) || (a < phone.width - 0.5 && b > phone.width + 0.5)
                XCTAssertFalse(cut, "head \(h) at drift \(d): \(a)–\(b)")
            }
        }
        // The main person is still on the screen.
        XCTAssertGreaterThan(f.x + 0.24 * f.width, 0)
        XCTAssertLessThan(f.x + 0.36 * f.width, phone.width)
        let why = Framing.reasons(photo, on: phone)
        XCTAssertTrue(why.contains("moved so no one's head is cut by the side of the screen"), why.joined(separator: " | "))
    }

    /// #20: centered on the player, the screen's left side cut a head behind him. Pushing it off the screen is
    /// a little nearer than showing it, but showing it is preferred ("could be slightly more to the left").
    func testACutHeadIsShownRatherThanPushedOff() {
        let photo = Photo(src: "demo:rink", width: 5100, height: 3400, kind: .subject, roi: [0.2, 0.18, 0.41, 0.44],
                          anchorX: 0.305, anchorY: 0.29, mainX: 0.305, mainY: 0.29, solo: true,
                          heads: [0.115, 0.18, 0.27, 0.35])
        let f = Framing.frame(photo, on: phone)
        XCTAssertTrue(f.fillsScreen)
        XCTAssertGreaterThanOrEqual(f.x + 0.115 * f.width, -0.5, "the head behind is on the screen")
        XCTAssertLessThanOrEqual(f.x + 0.18 * f.width, phone.width)
        XCTAssertGreaterThanOrEqual(f.x + 0.27 * f.width, 0, "and so is the player's")
        XCTAssertLessThanOrEqual(f.x + 0.35 * f.width, phone.width)
        // Much farther, it's pushed off instead.
        var far = photo
        far.anchorX = 0.31
        far.mainX = 0.31
        far.heads = [0.11, 0.17, 0.27, 0.35]
        let g = Framing.frame(far, on: phone)
        XCTAssertLessThanOrEqual(g.x + 0.17 * g.width, 0.5, "pushed off the screen")
    }

    /// #14 and #18: in a story, a photo too small to reach from above the window to below the card is
    /// centered on the screen; on the edition it stays above the card. A photo that fills the screen is where
    /// it was.
    func testASmallPhotoIsCenteredInAStory() {
        let map = Photo(src: "demo:map", width: 1760, height: 990, kind: .scene, whole: true)
        let f = Framing.frame(map, on: phone)
        XCTAssertEqual(f.storyY, (phone.height - f.height) / 2, accuracy: 1e-9)
        XCTAssertEqual(f.placed(storyShare: 0).y, f.y)
        XCTAssertEqual(f.placed(storyShare: 1).y, f.storyY, accuracy: 1e-9)
        XCTAssertEqual(f.placed(storyShare: 0.5).y, (f.y + f.storyY) / 2, accuracy: 1e-9)
        XCTAssertLessThan(f.y + f.height, Motion.cardTop(phone), "on the edition, above the card")

        let cover = Photo(src: "demo:cover", width: 600, height: 933, kind: .scene, whole: true)
        let c = Framing.frame(cover, on: phone)
        XCTAssertEqual(c.storyY, (phone.height - c.height) / 2, accuracy: 1e-9)

        let fills = Framing.frame(Photo(src: "demo:fill", width: 1600, height: 1067, kind: .scene, fill: true), on: phone)
        XCTAssertTrue(fills.fillsScreen)
        XCTAssertEqual(fills.storyY, fills.y)
    }
}
