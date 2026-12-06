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
    /// a little nearer than showing it, but showing it is preferred.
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

    // MARK: - The owner's notes on build 140 (feedback #24, #26–#29)

    /// Whether the screen's sides cut a span, with the photo at `f` moved by `d`.
    func cut(_ f: PhotoFrame, _ d: Double, _ x0: Double, _ x1: Double) -> Bool {
        let a: Double = f.x + d + x0 * f.width, b: Double = f.x + d + x1 * f.width
        return (a < -0.5 && b > 0.5) || (a < phone.width - 0.5 && b > phone.width + 0.5)
    }

    /// #28: two lines of big lettering, the longer wider than the screen at the framing's size. The photo is
    /// shown smaller so all of it can be read, rather than cutting a word in the middle.
    func testLetteringIsShownWholeRatherThanCut() {
        let plain = Photo(src: "demo:lettering", width: 2400, height: 1600, kind: .scene, roi: [0.05, 0.15, 0.8, 0.75],
                          anchorX: 0.42, anchorY: 0.45, mainX: 0.42, mainY: 0.45)
        var lettered = plain
        lettered.letters = [0.3, 0.77, 0.35, 0.97]
        let before = Framing.frame(plain, on: phone)
        XCTAssertTrue(cut(before, 0, 0.35, 0.97), "the made-up lettering was cut before")
        let f = Framing.frame(lettered, on: phone)
        XCTAssertLessThan(f.scale, before.scale)
        for d in [f.driftXMin, 0, f.driftXMax] {
            XCTAssertGreaterThanOrEqual(f.x + d + 0.3 * f.width, -0.5, "drift \(d)")
            XCTAssertLessThanOrEqual(f.x + d + 0.97 * f.width, phone.width + 0.5, "drift \(d)")
        }
        XCTAssertLessThanOrEqual(f.x, 1e-9)
        XCTAssertGreaterThanOrEqual(f.x + f.width, phone.width - 1e-6)
        let why = Framing.reasons(lettered, on: phone)
        XCTAssertTrue(why.contains { $0.hasPrefix("smaller, so the screen's sides don't cut the lettering") },
                      why.joined(separator: " | "))
    }

    /// #28: a line of lettering that fits beside the subject but is cut by the screen's side: the photo moves
    /// so it's all on the screen or all off it, and the drift keeps it so.
    func testALineOfLetteringIsOnTheScreenOrOffIt() {
        var sign = Photo(src: "demo:sign", width: 2400, height: 1600, kind: .scene, roi: [0.05, 0.15, 0.8, 0.75],
                         anchorX: 0.42, anchorY: 0.45, mainX: 0.42, mainY: 0.45)
        sign.letters = [0.58, 0.7]
        let f = Framing.frame(sign, on: phone)
        for d in [f.driftXMin, 0, f.driftXMax] {
            XCTAssertFalse(cut(f, d, 0.58, 0.7), "drift \(d)")
        }
        let why = Framing.reasons(sign, on: phone)
        XCTAssertTrue(why.contains("moved so the lettering isn't cut by the side of the screen"), why.joined(separator: " | "))
        // Lettering is ignored where there are people to keep whole: they decide.
        var people = sign
        people.letters = [0.3, 0.77, 0.35, 0.97]
        people.keep = [0.1, 0.3, 0.3, 0.9]
        people.keepLabel = "the people"
        XCTAssertEqual(Framing.frame(people, on: phone).scale, Framing.frame({ var p = people; p.letters = []; return p }(), on: phone).scale)
    }

    /// #29: a wide photo whose subject is low in it, shown from above the window to below the card. On the edition it's placed so the subject is above the card, not under it; in the
    /// story it's where it was, and it moves there as the story opens.
    func testOnTheEditionTheSubjectIsAboveTheCard() {
        let low = Photo(src: "demo:low", width: 3300, height: 2200, kind: .scene, roi: [0.12, 0.3, 0.9, 0.9],
                          anchorX: 0.4, anchorY: 0.8, mainX: 0.4, mainY: 0.8, keep: [0.32, 0.73, 0.47, 0.87],
                          keepLabel: "the main object")
        let edition = FrameLayout.edition(phone)
        let f = Framing.frame(low, on: phone)
        XCTAssertFalse(f.fillsScreen)
        XCTAssertLessThan(f.y + 0.87 * f.height, edition.cardTop, "the subject is above the edition's card")
        XCTAssertGreaterThan(f.storyY + 0.8 * f.height, edition.cardTop, "in the story it's lower, as before")
        // It still reaches from above the edition's window to below its card.
        XCTAssertLessThanOrEqual(f.y, edition.windowTop - 20 + 1e-6)
        XCTAssertGreaterThanOrEqual(f.y + f.height, edition.cardTop + 45 - 1e-6)
        XCTAssertEqual(f.placed(storyShare: 1).y, f.storyY, accuracy: 1e-9)
        XCTAssertEqual(f.storyY, Framing.frame(low, on: phone, layout: .story(phone)).y, accuracy: 1e-9)
        let why = Framing.reasons(low, on: phone)
        XCTAssertTrue(why.contains { $0.hasPrefix("on the edition, placed so what it's about is above the card") },
                      why.joined(separator: " | "))
    }

    /// #24: a map, chart, diagram or grid shown whole is on black, with no blurred copy and no faded edges;
    /// photos keep theirs.
    func testAGraphicShownWholeIsOnBlack() {
        let map = Framing.frame(Photo(src: "demo:map", width: 1760, height: 990, kind: .scene, whole: true), on: phone)
        XCTAssertTrue(map.whole)
        XCTAssertFalse(map.fillsScreen)
        let scene = Framing.frame(Photo(src: "demo:wide", width: 1600, height: 600, kind: .scene), on: phone)
        XCTAssertFalse(scene.whole)
        XCTAssertFalse(scene.fillsScreen)
    }

    /// #26 (the owner liked it): one person speaking, a close-up over half the photo's width: centered
    /// on their face.
    func testACloseUpIsCenteredOnTheFace() {
        let speaker = Photo(src: "demo:speaker", width: 7200, height: 4800, kind: .subject, roi: [0.16, 0, 0.83, 1],
                            anchorX: 0.5, anchorY: 0.4, mainX: 0.5, mainY: 0.4, solo: true)
        let f = Framing.frame(speaker, on: phone)
        XCTAssertEqual(f.x + 0.5 * f.width, phone.width / 2, accuracy: 1e-6)
    }

    /// #27 (the owner liked it): no one in focus, and the caption puts its subject at right:
    /// the person there is on the screen, whole, however the photo drifts.
    func testTheCaptionsSubjectAtTheSideIsOnTheScreen() {
        let bodies: [Detections.Thing] = [Detections.Thing(x: 0.12, y: 0.45, w: 0.09, h: 0.3),
                                          Detections.Thing(x: 0.4, y: 0.5, w: 0.1, h: 0.33),
                                          Detections.Thing(x: 0.62, y: 0.48, w: 0.08, h: 0.3),
                                          Detections.Thing(x: 0.89, y: 0.42, w: 0.1, h: 0.4)]
        let p = PhotoAnalysis.analyze(Photo(src: "https://example.com/gathering.jpg", width: 5800, height: 3870,
                                            caption: "A made-up lawmaker, right, spoke to the people gathered."),
                                      Detections(bodies: bodies))
        let f = Framing.frame(p, on: phone)
        for d in [f.driftXMin, 0, f.driftXMax] {
            XCTAssertGreaterThanOrEqual(f.x + d + 0.89 * f.width, -1e-6, "drift \(d)")
            XCTAssertLessThanOrEqual(f.x + d + 0.99 * f.width, phone.width + 1e-6, "drift \(d)")
        }
    }

    // MARK: - The owner's notes on build 144 (feedback #30)

    /// #30 (the owner liked it): a wide scene with no one in it, its region widened to keep its breadth. The
    /// story's framing, which zooms in more than the edition's; not filling the screen, over a blurred copy; and
    /// centered where the eye goes.
    func testAWideSceneKeepsItsBreadthAndIsCenteredWhereTheEyeGoes() {
        let scene = Photo(src: "demo:road", width: 5400, height: 3600, kind: .scene, roi: [0.11, 0.15, 0.87, 0.71],
                          anchorX: 0.56, anchorY: 0.44, mainX: 0.56, mainY: 0.44)
        let f = Framing.frame(scene, on: phone)
        let story = Framing.frame(scene, on: phone, layout: .story(phone))
        XCTAssertEqual(f.scale, story.scale, accuracy: 1e-9)
        XCTAssertGreaterThan(f.scale, Framing.frame(scene, on: phone, layout: .edition(phone)).scale)
        XCTAssertFalse(f.fillsScreen)
        XCTAssertFalse(f.whole)
        XCTAssertEqual(f.x + 0.56 * f.width, phone.width / 2, accuracy: 1e-6)
        let why = Framing.reasons(scene, on: phone)
        XCTAssertTrue(why.contains { $0.hasPrefix("the story's framing") }, why.joined(separator: " | "))
        XCTAssertTrue(why.contains("a scene: centered where the eye goes (x 0.56)"), why.joined(separator: " | "))
    }
}
