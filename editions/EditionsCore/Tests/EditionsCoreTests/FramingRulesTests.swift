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

    /// #140: three people in a row, a little too wide for the screen, were centered on the main person, the
    /// third off the screen; the owner zoomed out from 75% to 52% and centered them. A group a little too wide is
    /// shown smaller, so it takes no more than `groupRoom` of the width, centered on it; one much too wide is
    /// still centered on its main person (made-up numbers).
    func testAGroupALittleTooWideIsShownSmallerCenteredOnIt() {
        let row = Photo(src: "demo:row", width: 6000, height: 4000, kind: .subject, roi: [0.05, 0.1, 0.65, 0.4],
                        anchorX: 0.33, anchorY: 0.2, mainX: 0.14, mainY: 0.2, groupWidth: 0.42)
        let f = Framing.frame(row, on: phone)
        XCTAssertLessThanOrEqual(0.42 * f.width, phone.width * Framing.groupWide, "the group fits on the screen")
        XCTAssertEqual(f.x + 0.33 * f.width, phone.width / 2, accuracy: 1, "centered on the group")
        let why = Framing.reasons(row, on: phone)
        XCTAssertTrue(why.contains("the group fits on the screen: centered on the group"), why.joined(separator: " | "))
        // Much too wide: centered on the main person, as before.
        var wide = row
        wide.groupWidth = 0.9
        wide.anchorX = 0.5
        wide.mainX = 0.35
        wide.roi = [0.05, 0.1, 0.95, 0.4]
        let g = Framing.frame(wide, on: phone)
        XCTAssertEqual(g.x + 0.35 * g.width, phone.width / 2, accuracy: 1, "on the main person")
        XCTAssertGreaterThan(0.9 * g.width, phone.width * Framing.groupWide)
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

        // A texture with people kept whole fills the screen and is where it was.
        let fills = Framing.frame(Photo(src: "demo:fill", width: 1600, height: 1067, kind: .scene, fill: true,
                                        keep: [0.4, 0.3, 0.6, 0.7], keepLabel: "two dogs"), on: phone)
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
    /// story it's lower, in the open space above the caption (Dec. 6, 2026), and it moves there as the story opens.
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
        // In the story it covers the open space, from the top of the screen down to the caption.
        let open = Framing.storyOpening(phone)
        XCTAssertLessThanOrEqual(f.storyY, open.top + 1e-6)
        XCTAssertGreaterThanOrEqual(f.storyY + f.height, open.bottom - 1e-6)
        XCTAssertGreaterThanOrEqual(f.storyY, Framing.frame(low, on: phone, layout: .story(phone)).y - 1e-6)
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

    // MARK: - The owner's notes on build 153 (feedback #37, #43, #44, #46–#50)

    typealias Face = Detections.Face
    typealias Thing = Detections.Thing

    /// A made-up eye map, `n` by `n`: a soft spot at each (x, y) of the given width, height and strength.
    func eyeMap(_ spots: [(x: Double, y: Double, w: Double, h: Double, v: Double)], n: Int = 34) -> [Double] {
        var map = [Double](repeating: 0, count: n * n)
        for r in 0..<n {
            for c in 0..<n {
                let x: Double = (Double(c) + 0.5) / Double(n), y: Double = (Double(r) + 0.5) / Double(n)
                for s in spots {
                    let dx: Double = (x - s.x) / s.w, dy: Double = (y - s.y) / s.h
                    map[r * n + c] += s.v * exp(-(dx * dx + dy * dy))
                }
            }
        }
        return map
    }

    /// #37: no one found in focus; the eye map has two hot spots, one around a badly blurred figure in the
    /// background. The photo is centered on the other one, where the subject is.
    func testABlurredFigureBehindDoesntDrawTheEye() {
        let map = eyeMap([(0.22, 0.29, 0.07, 0.08, 0.6), (0.60, 0.52, 0.07, 0.08, 0.5)])
        let behind = Face(x: 0.17, y: 0.28, w: 0.033, h: 0.05, sharpness: 40)
        let body = Thing(x: 0.12, y: 0.25, w: 0.14, h: 0.35)
        let photo = Photo(src: "demo:rink", width: 5800, height: 3900, caption: "A made-up player celebrates a goal.")
        let p = PhotoAnalysis.analyze(photo, Detections(faces: [behind], saliency: map, columns: 34, rows: 34, bodies: [body]))
        XCTAssertEqual(p.kind, .scene)
        XCTAssertEqual(p.anchorX!, 0.6, accuracy: 0.01)
        XCTAssertTrue(p.why.contains { $0.hasPrefix("a person out of focus (a badly blurred face) is in the background") },
                      p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        XCTAssertEqual(f.x + 0.6 * f.width, phone.width / 2, accuracy: 2, "the subject's hot spot in the middle")
        // Before, the eye's middle fell between the two, and the subject was off the screen.
        let sharp = PhotoAnalysis.analyze(photo, Detections(faces: [Face(x: 0.17, y: 0.28, w: 0.033, h: 0.05, sharpness: 300)],
                                                           saliency: map, columns: 34, rows: 34, bodies: [body]))
        XCTAssertLessThan(sharp.anchorX!, 0.4)
    }

    /// #43 and #44: one person, a close-up, the photo shown from above the window to below the card. Their head
    /// was close to the top of the screen; now the photo moves down so its top is at least `headroom` down,
    /// in the story and on the edition, and their face is still above the card.
    func testThereIsRoomAboveTheMainPersonsHead() throws {
        let face = Face(x: 0.44, y: 0.19, w: 0.17, h: 0.25, sharpness: 850)
        let body = Thing(x: 0.1, y: 0.035, w: 0.75, h: 0.965)
        let photo = Photo(src: "demo:speaker", width: 3900, height: 2600, caption: "A made-up senator speaks.")
        let p = PhotoAnalysis.analyze(photo, Detections(faces: [face], bodies: [body]))
        XCTAssertEqual(try XCTUnwrap(p.headTop), 0.035, accuracy: 1e-9, "the top of their body, which takes in their hair")
        let line: Double = Framing.headroom * phone.height
        let f = Framing.frame(p, on: phone)
        XCTAssertFalse(f.fillsScreen)
        XCTAssertEqual(f.storyY + 0.035 * f.height, line, accuracy: 0.5)
        XCTAssertEqual(f.y + 0.035 * f.height, line, accuracy: 0.5)
        XCTAssertLessThan(f.storyY + p.mainY! * f.height, FrameLayout.story(phone).cardTop)
        XCTAssertLessThan(f.y + p.mainY! * f.height, FrameLayout.edition(phone).cardTop)
        var plain = p
        plain.headTop = nil
        XCTAssertLessThan(Framing.frame(plain, on: phone).y + 0.035 * f.height, line - 60, "it was much higher")
        let why = Framing.reasons(p, on: phone)
        XCTAssertTrue(why.contains { $0.hasPrefix("moved down") && $0.contains("room above the person's head") },
                      why.joined(separator: " | "))

        // A tad more, where there was some.
        let other = PhotoAnalysis.analyze(Photo(src: "demo:other", width: 5500, height: 3700),
                                          Detections(faces: [Face(x: 0.25, y: 0.13, w: 0.16, h: 0.25, sharpness: 900)],
                                                     bodies: [Thing(x: 0.17, y: 0.09, w: 0.6, h: 0.9)]))
        XCTAssertEqual(try XCTUnwrap(other.headTop), 0.09, accuracy: 1e-9)
        let g = Framing.frame(other, on: phone)
        XCTAssertEqual(g.storyY + 0.09 * g.height, line, accuracy: 0.5)

        // With no body found, half a face above the face; a head that reaches the photo's own top edge has the
        // edge for its top (#80).
        XCTAssertEqual(try XCTUnwrap(PhotoAnalysis.headTop(face, [])), 0.19 - 0.45 * 0.25, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(PhotoAnalysis.headTop(Face(x: 0.4, y: 0.02, w: 0.2, h: 0.3),
                                                            [Thing(x: 0.2, y: 0, w: 0.6, h: 1)])), 0)
    }

    /// #80, a head cut off: a head-and-shoulders portrait between plain bars, the head reaching
    /// the picture's top. The face finder's box started low on the forehead, so half a face above it was above
    /// the photo, and the head was taken as already cut: no room was made above it, and the photo was placed
    /// with its top, and the head's, above the screen, under the masthead. Now the photo's top edge is the
    /// head's top: in the story it comes down to the headroom line; on the edition, as far as puts his face in the
    /// middle of the space above the card (#177), on the screen either way, the chin above the card.
    func testAHeadThatReachesThePhotosTopIsNotCutOff() throws {
        let face = Face(x: 0.36, y: 0.14, w: 0.25, h: 0.46, sharpness: 900)
        let photo = Photo(src: "demo:headshot", width: 1600, height: 900,
                          caption: "Pat Example was named director on Tuesday.")
        let p = PhotoAnalysis.analyze(photo, Detections(faces: [face], padding: [0.28, 0, 0.72, 1]))
        XCTAssertEqual(try XCTUnwrap(p.headTop), 0, accuracy: 1e-9)
        let line: Double = Framing.headroom * phone.height
        let f = Framing.frame(p, on: phone)
        XCTAssertFalse(f.fillsScreen)
        XCTAssertGreaterThanOrEqual(f.y, 30, "on the edition, the top of the photo and of the head on the screen")
        XCTAssertGreaterThanOrEqual(f.storyY, line - 0.5, "and in the story")
        let chin: Double = try XCTUnwrap(p.chin)
        XCTAssertLessThanOrEqual(f.y + chin * f.height, FrameLayout.edition(phone).cardTop - 14 + 0.5,
                                 "the chin above the card")
        let why = Framing.reasons(p, on: phone)
        XCTAssertTrue(why.contains { $0.hasPrefix("moved down") && $0.contains("where their head reaches") },
                      why.joined(separator: " | "))
        // Before, the photo's top was above the screen.
        var before = p
        before.headTop = nil
        XCTAssertLessThan(Framing.frame(before, on: phone).y, 0)
    }

    /// #177: a close-up, a face in a hood that reaches the photo's top. The room above the head put the photo so
    /// low that the face was by the card, with a band of the blurred copy above it. Now, on the edition, the face is
    /// in the middle of the space above the card, at the same size, and the photo's top is still on the screen. In
    /// the story it's where it was, in the middle of the bigger space there.
    func testACloseUpsFaceIsInTheMiddleAboveTheCard() throws {
        let face = Face(x: 0.31, y: 0.32, w: 0.25, h: 0.42, sharpness: 2000)
        let body = Thing(x: 0.02, y: 0.005, w: 0.96, h: 0.995)
        let p = PhotoAnalysis.analyze(Photo(src: "demo:hood", width: 3900, height: 2600, caption: "Pat Example on a cold day."),
                                      Detections(faces: [face], bodies: [body]))
        XCTAssertEqual(try XCTUnwrap(p.headTop), 0, accuracy: 1e-9)
        XCTAssertTrue(p.solo)
        let edition = FrameLayout.edition(phone)
        let room: Double = edition.cardTop - 14 - edition.windowTop
        let f = Framing.frame(p, on: phone)
        let middle: Double = (f.y + face.midY * f.height - edition.windowTop) / room
        XCTAssertEqual(middle, 0.55, accuracy: 0.03, "the face in the middle of the space above the card")
        XCTAssertGreaterThan(f.y, 20, "the top of the photo, and of the hood, on the screen")
        let line: Double = Framing.headroom * phone.height
        XCTAssertLessThan(f.y, line - 40, "it was at the headroom line, the face low")
        XCTAssertGreaterThanOrEqual(f.storyY, line - 0.5, "in the story, all of the room")
        let open = Framing.storyOpening(phone)
        XCTAssertEqual(f.storyY + face.midY * f.height, (open.top + open.bottom) / 2, accuracy: 30)

        // A face so large that centering it would put the top of the head off the screen: the head isn't cut (#80).
        let huge = PhotoAnalysis.analyze(Photo(src: "demo:huge", width: 1200, height: 1800),
                                         Detections(faces: [Face(x: 0.22, y: 0.35, w: 0.56, h: 0.373, sharpness: 2000)],
                                                    bodies: [Thing(x: 0, y: 0.05, w: 1, h: 0.95)]))
        let k = Framing.frame(huge, on: phone)
        let head: Double = try XCTUnwrap(huge.headTop)
        XCTAssertLessThan(edition.windowTop + Framing.faceLowest * room + (head - huge.mainY!) * k.height,
                          Framing.headLeast * phone.height - 1, "centered, the head's top would be higher")
        XCTAssertEqual(k.y + head * k.height, Framing.headLeast * phone.height, accuracy: 0.5)

        // A head and shoulders farther off keeps all of its room (#43).
        let far = PhotoAnalysis.analyze(Photo(src: "demo:speaker", width: 3900, height: 2600),
                                        Detections(faces: [Face(x: 0.44, y: 0.19, w: 0.17, h: 0.25, sharpness: 850)],
                                                   bodies: [Thing(x: 0.1, y: 0.035, w: 0.75, h: 0.965)]))
        let g = Framing.frame(far, on: phone)
        XCTAssertEqual(g.y + 0.035 * g.height, line, accuracy: 0.5)
    }

    /// The owner's own framings (Dec. 6, 2026): a small subject low in a wide photo. Filling the screen would put
    /// it under the card, so the photo is zoomed out to 85% of that and pushed up, with the subject in the window.
    /// In the story, at its break, it moves down to the open space above the caption.
    func testASubjectLowInThePhotoIsZoomedOutAndAboveTheCard() {
        let photo = Photo(src: "demo:low-boat", width: 3000, height: 2000, kind: .scene, roi: [0.4, 0.6, 0.55, 0.8],
                          anchorX: 0.47, anchorY: 0.7)
        let f = Framing.frame(photo, on: phone)
        XCTAssertFalse(f.fillsScreen)
        let cover: Double = max(phone.width / photo.width, phone.height / photo.height)
        XCTAssertEqual(f.scale, cover * Framing.band, accuracy: 1e-9)
        let edition = FrameLayout.edition(phone)
        XCTAssertGreaterThanOrEqual(f.y + 0.6 * f.height, edition.windowTop - 1e-6, "the subject is in the window")
        XCTAssertLessThanOrEqual(f.y + 0.8 * f.height, edition.cardTop - 14 + 1e-6)
        XCTAssertEqual(f.y + f.height, edition.cardTop + 45, accuracy: 1e-6, "pushed up as far as it goes")
        let why = Framing.reasons(photo, on: phone)
        XCTAssertTrue(why.contains { $0.hasPrefix("at the size that fills the screen, the region couldn't sit wholly above the card") },
                      why.joined(separator: " | "))
        // In the story: lower, still covering the open space, and the subject is in it.
        let open = Framing.storyOpening(phone)
        XCTAssertGreaterThan(f.storyY, f.y + 100)
        XCTAssertLessThanOrEqual(f.storyY, open.top + 1e-6)
        XCTAssertGreaterThanOrEqual(f.storyY + f.height, open.bottom - 1e-6)
        XCTAssertLessThan(f.storyY + 0.8 * f.height, open.bottom)
        XCTAssertTrue(why.contains { $0.hasPrefix("in the story, moved down so what it's about is in the middle of the open space") },
                      why.joined(separator: " | "))
    }

    /// Feedback #125 and #148: the owner zoomed two textures (detail spread evenly, no one found to frame on) out
    /// from filling the screen, to 84% and 93%, and moved where the eye goes down into the middle of the open space.
    /// A texture with no one to keep is shown at `Framing.textureZoom`; in a story it comes down from the top of the
    /// open space, until its bottom is at the bottom of the screen. Made-up numbers, not the photos.
    func testATextureIsALittleSmallerAndComesDownInAStory() {
        let open = Framing.storyOpening(phone)
        let middle: Double = (open.top + open.bottom) / 2
        let high = Photo(src: "demo:arena", width: 1600, height: 1067, kind: .scene, roi: [0.2, 0.1, 0.8, 0.5], fill: true)
        let f = Framing.frame(high, on: phone)
        let cover = max(phone.width / 1600, phone.height / 1067)
        XCTAssertEqual(f.scale, cover * Framing.textureZoom, accuracy: 1e-9)
        XCTAssertFalse(f.fillsScreen)
        XCTAssertGreaterThanOrEqual(f.width, phone.width)
        // What it's about is high in the photo: the photo comes down as far as it may, its bottom at the screen's.
        XCTAssertGreaterThan(f.storyY, open.top)
        XCTAssertEqual(f.storyY + f.height, phone.height, accuracy: 1e-6)
        let eye = f.storyY + 0.3 * f.height
        XCTAssertLessThan(abs(eye - middle), abs(open.top + 0.3 * f.height - middle), "closer to the middle than at the top")
        XCTAssertTrue(Framing.reasons(high, on: phone).contains { $0.hasPrefix("a texture: shown at 88% of the fill zoom") })
        // With someone to keep whole, a texture fills the screen and is made smaller only as they need (feedback #71).
        let kept = Photo(src: "demo:sled", width: 1600, height: 1067, kind: .scene, roi: [0.2, 0.1, 0.8, 0.5], fill: true,
                         keep: [0.45, 0.25, 0.55, 0.4], keepLabel: "two dogs")
        XCTAssertEqual(Framing.frame(kept, on: phone).scale, cover, accuracy: 1e-9)
    }

    /// The owner, Dec. 6, 2026: their framings put the subject in the middle of the space above the edition's
    /// card; in a story the open space reaches down to the caption, and the subject moves down to stay in its
    /// middle. The photo covers the open space; one made smaller than it is wholly in it.
    func testInAStoryTheSubjectIsInTheMiddleOfTheOpenSpace() {
        let open = Framing.storyOpening(phone)
        XCTAssertEqual(open.top, 56)
        XCTAssertEqual(open.bottom, phone.height - 110 - 90)
        let middle: Double = (open.top + open.bottom) / 2
        // A wide scene with what it's about across its middle.
        let wide = Photo(src: "demo:ridge", width: 4000, height: 2000, kind: .scene, roi: [0.1, 0.3, 0.9, 0.7])
        let f = Framing.frame(wide, on: phone)
        XCTAssertFalse(f.fillsScreen)
        XCTAssertEqual(f.storyY + 0.5 * f.height, middle, accuracy: 1e-6)
        XCTAssertLessThanOrEqual(f.storyY, open.top)
        XCTAssertGreaterThanOrEqual(f.storyY + f.height, open.bottom)
        XCTAssertLessThan(f.y + 0.5 * f.height, middle - 50, "on the edition it's higher, in the window above the card")
        // A team photo made smaller so no one is cut by the screen's sides: wholly in the open space, the team in
        // its middle.
        let team = Photo(src: "demo:team", width: 3000, height: 2000, kind: .subject, roi: [0.1, 0.35, 0.9, 0.65],
                         anchorX: 0.5, anchorY: 0.45, mainX: 0.5, mainY: 0.45, groupWidth: 0.8,
                         keep: [0.05, 0.3, 0.95, 0.9], keepLabel: "the team")
        let g = Framing.frame(team, on: phone)
        XCTAssertLessThan(g.height, open.bottom - open.top)
        XCTAssertEqual(g.storyY + 0.5 * g.height, middle, accuracy: 1e-6)
        XCTAssertGreaterThanOrEqual(g.storyY, open.top)
        XCTAssertLessThanOrEqual(g.storyY + g.height, open.bottom)
        // A texture with no one to keep (feedback #148) is a little smaller than the screen and comes down so its
        // middle is in the middle of the open space, still covering it.
        let texture = Photo(src: "demo:crowd", width: 1600, height: 1067, kind: .scene, fill: true)
        let t = Framing.frame(texture, on: phone)
        XCTAssertFalse(t.fillsScreen)
        XCTAssertEqual(t.storyY + 0.5 * t.height, middle, accuracy: 1e-6)
        XCTAssertGreaterThanOrEqual(t.storyY + t.height, open.bottom - 1e-6)
        XCTAssertLessThanOrEqual(t.storyY + t.height, phone.height + 1e-6)
    }

    /// #49 (the owner liked it): one person standing, small in a photo that fills the screen. Centered on their
    /// face, kept whole, and with room enough above their head: as it was.
    func testAPersonStandingFillsTheScreenAsBefore() {
        let face = Face(x: 0.37, y: 0.3, w: 0.04, h: 0.055, sharpness: 130)
        let body = Thing(x: 0.28, y: 0.27, w: 0.2, h: 0.55)
        let p = PhotoAnalysis.analyze(Photo(src: "demo:standing", width: 2800, height: 2000,
                                            caption: "This photo provided by a made-up family shows a made-up soldier."),
                                      Detections(faces: [face], bodies: [body]))
        XCTAssertTrue(p.solo)
        XCTAssertNil(PhotoAnalysis.captionShows(p.caption), "the photo shows them: they show nothing")
        let f = Framing.frame(p, on: phone)
        XCTAssertTrue(f.fillsScreen)
        XCTAssertEqual(f.y, 0, accuracy: 1e-9)
        XCTAssertEqual(f.x + 0.39 * f.width, phone.width / 2, accuracy: 1e-6)
        XCTAssertGreaterThanOrEqual(f.x + 0.28 * f.width, 0)
        XCTAssertLessThanOrEqual(f.x + 0.48 * f.width, phone.width)
        let why = Framing.reasons(p, on: phone)
        XCTAssertFalse(why.contains { $0.hasPrefix("moved down") }, why.joined(separator: " | "))
    }

    /// #170: students walking away from the camera, too many to keep whole. The photo was centered where the eye
    /// goes, and the screen's side cut one of them in half; the owner moved it so four were whole, in the middle.
    /// Made-up numbers, not the photo.
    func testACrowdIsCenteredOnThePeopleWhoFitWhole() {
        let map = eyeMap([(0.47, 0.35, 0.1, 0.1, 0.7)])
        let people: [(Double, Double, Double)] = [(0.08, 0.12, 0.45), (0.35, 0.1, 0.5), (0.46, 0.08, 0.42), (0.53, 0.1, 0.62),
                                                  (0.62, 0.1, 0.4), (0.76, 0.1, 0.56), (0.9, 0.1, 0.7)]
        let bodies: [Thing] = people.map { Thing(x: $0.0, y: 0.9 - $0.2, w: $0.1, h: $0.2) }
        let photo = Photo(src: "demo:hallway", width: 3000, height: 2000)
        let p = PhotoAnalysis.analyze(photo, Detections(saliency: map, columns: 34, rows: 34, bodies: bodies))
        XCTAssertEqual(p.kind, .scene)
        XCTAssertTrue(p.why.contains { $0.contains("a crowd, they can't all be kept whole") }, p.why.joined(separator: " | "))
        XCTAssertEqual(p.crowdSpans.count, 6, "not the one the photo's own edge cuts")
        let f = Framing.frame(p, on: phone)
        XCTAssertEqual(f.x + (0.35 + 0.72) / 2 * f.width, phone.width / 2, accuracy: 1e-6, "the four in the middle")
        for d in [f.driftXMin, 0, f.driftXMax] {
            for b in people[1...4] {
                XCTAssertGreaterThanOrEqual(f.x + d + b.0 * f.width, 0, "drift \(d)")
                XCTAssertLessThanOrEqual(f.x + d + (b.0 + b.1) * f.width, phone.width, "drift \(d)")
            }
        }
        let why = Framing.reasons(p, on: phone)
        XCTAssertTrue(why.contains { $0.hasPrefix("a crowd: centered instead on the 4 people") }, why.joined(separator: " | "))
        // The size is the scene's, as before.
        var plain = p
        plain.crowd = []
        XCTAssertEqual(f.scale, Framing.frame(plain, on: phone).scale, accuracy: 1e-9)
        // Where the eye goes stays on the screen, even if more people fit somewhere else.
        XCTAssertNil(Framing.crowdBox([(0.7, 0.8), (0.82, 0.9)], room: 0.4, eye: 0.2, reach: 0.2))
        // Of two places for as many people, the one nearer to where the eye goes.
        let two = Framing.crowdBox([(0.1, 0.2), (0.22, 0.3), (0.6, 0.7), (0.72, 0.8)], room: 0.3, eye: 0.6, reach: 0.5)
        XCTAssertEqual(two?.x0, 0.6)
        XCTAssertEqual(two?.count, 2)
    }

    /// #171: a big truck low in a wide winter scene. On the edition the scene was centered in the space above the
    /// card, and the truck sat low, close to the card; the owner moved it up into the middle. A small object stays
    /// with its setting, and in the story nothing changes. Made-up numbers, not the photo.
    func testABigMainObjectIsCenteredAboveTheEditionsCard() {
        let map = eyeMap([(0.55, 0.45, 0.2, 0.2, 0.7)])
        func framed(_ o: Thing) -> (photo: Photo, frame: PhotoFrame) {
            let p = PhotoAnalysis.analyze(Photo(src: "demo:truck", width: 3200, height: 1900),
                                          Detections(saliency: map, columns: 34, rows: 34, objects: [o]))
            return (p, Framing.frame(p, on: phone))
        }
        let edition = FrameLayout.edition(phone)
        let middle: Double = (edition.windowTop + edition.cardTop - 14) / 2
        let big = framed(Thing(x: 0.5, y: 0.38, w: 0.33, h: 0.44, confidence: 0.6))
        XCTAssertEqual(big.photo.keepLabel, Photo.mainObject)
        XCTAssertFalse(big.frame.fillsScreen)
        XCTAssertEqual(big.frame.y + 0.6 * big.frame.height, middle, accuracy: 1e-6)
        XCTAssertGreaterThanOrEqual(big.frame.y + big.frame.height, edition.cardTop + Framing.objectBelow - 1e-6)
        let why = Framing.reasons(big.photo, on: phone)
        XCTAssertTrue(why.contains { $0.contains("the main object, a big one, centered up and down") }, why.joined(separator: " | "))
        // Without the rule (the same photo, what stands out not its focus): lower, and the same in the story.
        var before = big.photo
        before.keepLabel = "what stands out"
        let b = Framing.frame(before, on: phone)
        XCTAssertLessThan(big.frame.y, b.y - 20)
        XCTAssertEqual(big.frame.storyY, b.storyY, accuracy: 1e-6)
        XCTAssertEqual(big.frame.x, b.x, accuracy: 1e-6)
        XCTAssertEqual(big.frame.scale, b.scale, accuracy: 1e-9)
        // One about a fifth of the photo's height stays where its scene puts it.
        let small = framed(Thing(x: 0.55, y: 0.5, w: 0.2, h: 0.2, confidence: 0.6))
        XCTAssertEqual(small.photo.keepLabel, Photo.mainObject)
        XCTAssertNil(Framing.objectMiddle(small.photo))
        // Very low in the photo: up only as far as the photo still ends below the card's top.
        let low = framed(Thing(x: 0.5, y: 0.55, w: 0.33, h: 0.42, confidence: 0.6))
        XCTAssertEqual(low.frame.y + low.frame.height, edition.cardTop + Framing.objectBelow, accuracy: 1e-6)
    }

    /// #46: a person with dogs, only one of which the animal finder found; the eye map shows where the rest
    /// are. The dog found is kept whole with the person, and the photo is centered on all of them.
    func testAPersonWithDogsIsCenteredOnThemAll() {
        let map = eyeMap([(0.41, 0.39, 0.06, 0.07, 0.7), (0.58, 0.66, 0.10, 0.06, 0.7)])
        let face = Face(x: 0.38, y: 0.37, w: 0.045, h: 0.034, sharpness: 600)
        let body = Thing(x: 0.28, y: 0.35, w: 0.21, h: 0.45)
        let dog = Thing(x: 0.34, y: 0.66, w: 0.18, h: 0.15, label: "Dog")
        let p = PhotoAnalysis.analyze(Photo(src: "demo:dogs", width: 3000, height: 4000),
                                      Detections(faces: [face], saliency: map, columns: 34, rows: 34, bodies: [body],
                                                 animals: [dog]))
        XCTAssertEqual(p.keepLabel, "the person and the dog", "a dog is measured against dogs, not the person's height")
        XCTAssertFalse(p.solo)
        XCTAssertEqual(p.anchorX!, 0.493, accuracy: 0.01)
        XCTAssertTrue(p.why.contains { $0.hasPrefix("a person with animals: centered on them all") }, p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        XCTAssertTrue(f.fillsScreen)
        XCTAssertEqual(f.x + p.anchorX! * f.width, phone.width / 2, accuracy: 1e-6)
        for d in [f.driftXMin, 0, f.driftXMax] {
            XCTAssertGreaterThanOrEqual(f.x + d + 0.28 * f.width, 0, "drift \(d)")
            XCTAssertLessThanOrEqual(f.x + d + 0.7 * f.width, phone.width, "drift \(d)")
        }
    }

    /// #47: no face found; a person standing and a dog beside them, far shorter. Both are kept whole: the photo
    /// is shown smaller so the screen's sides cut neither.
    func testADogBesideAPersonIsKeptWholeToo() {
        let person = Thing(x: 0.115, y: 0.08, w: 0.2, h: 0.92)
        let dog = Thing(x: 0.44, y: 0.61, w: 0.21, h: 0.16, label: "Dog")
        let p = PhotoAnalysis.analyze(Photo(src: "demo:sniff", width: 1000, height: 700),
                                      Detections(bodies: [person], animals: [dog]))
        XCTAssertEqual(p.keepLabel, "the person and the dog")
        XCTAssertEqual(p.keep[2], 0.65, accuracy: 1e-9)
        let f = Framing.frame(p, on: phone)
        for d in [f.driftXMin, 0, f.driftXMax] {
            XCTAssertGreaterThanOrEqual(f.x + d + 0.115 * f.width, -1e-6, "drift \(d)")
            XCTAssertLessThanOrEqual(f.x + d + 0.65 * f.width, phone.width + 1e-6, "drift \(d)")
        }
        let why = Framing.reasons(p, on: phone)
        XCTAssertTrue(why.contains { $0.hasPrefix("smaller, so the screen's sides don't cut the person and the dog") },
                      why.joined(separator: " | "))
    }

    /// #48: a dog by a sign, with bits of lettering here and there. Not a map, chart or diagram: the dog is kept
    /// whole and the photo framed as a photo.
    func testADogByASignIsntAMap() {
        let dog = Thing(x: 0.67, y: 0.67, w: 0.12, h: 0.21, label: "Dog")
        let spots: [(Double, Double)] = [(0.03, 0.29), (0.08, 0.33), (0.08, 0.35), (0.47, 0.36), (0.47, 0.4)]
        let words: [Thing] = spots.map { Thing(x: $0.0, y: $0.1, w: 0.1, h: 0.015) }
        let p = PhotoAnalysis.analyze(Photo(src: "demo:sign", width: 3000, height: 4000), Detections(animals: [dog], text: words))
        XCTAssertFalse(p.whole)
        XCTAssertEqual(p.keepLabel, "the dog")
        XCTAssertFalse(p.why.contains { $0.contains("a map, chart or diagram") }, p.why.joined(separator: " | "))
        // With no one to keep, the same lettering still makes a map.
        XCTAssertTrue(PhotoAnalysis.analyze(Photo(src: "demo:sign", width: 3000, height: 4000), Detections(text: words)).whole)
    }

    /// #50: one person, a close-up, showing something they hold up, the caption says. The photo is centered
    /// between their face and the middle of all of them, so more of what they hold is on the screen.
    func testAPersonShowingSomethingShowsItToo() {
        let face = Face(x: 0.62, y: 0.16, w: 0.13, h: 0.2, sharpness: 120)
        let body = Thing(x: 0.03, y: 0.05, w: 0.92, h: 0.95)
        let caption = "Pat Example shows a quilt her mother made, at a made-up home."
        XCTAssertEqual(PhotoAnalysis.captionShows(caption), "shows")
        let p = PhotoAnalysis.analyze(Photo(src: "demo:quilt", width: 6000, height: 4000, caption: caption),
                                      Detections(faces: [face], bodies: [body]))
        XCTAssertTrue(p.solo)
        XCTAssertEqual(p.mainX!, (0.685 + 0.49) / 2, accuracy: 1e-9)
        let f = Framing.frame(p, on: phone)
        XCTAssertEqual(f.x + p.mainX! * f.width, phone.width / 2, accuracy: 1e-6)
        XCTAssertGreaterThanOrEqual(f.x + 0.6 * f.width, 0, "their face is still on the screen")
        XCTAssertLessThanOrEqual(f.x + 0.77 * f.width, phone.width)
        XCTAssertTrue(p.why.contains { $0.hasPrefix("the caption says the person shows something") }, p.why.joined(separator: " | "))
        // Not when they're only speaking.
        let speaking = PhotoAnalysis.analyze(Photo(src: "demo:quilt", width: 6000, height: 4000,
                                                   caption: "Pat Example speaks at a made-up home."),
                                             Detections(faces: [face], bodies: [body]))
        XCTAssertEqual(speaking.mainX!, 0.685, accuracy: 1e-9)
    }

    // MARK: - The owner's notes on builds 197 and 199 (feedback #85, #87, #89, #92, #95)

    /// #92 and #95: a tall patch the text finder took for type, which the text reader read nothing in (a dish's
    /// texture, made up here), made the photo "a cover, poster or graphic", shown whole and small. It isn't lettering.
    /// With a line read in it, it's still large type.
    func testATallPatchTheReaderReadsNothingInIsntType() {
        let photo = Photo(src: "demo:dish", width: 6000, height: 4000)
        let patch = Thing(x: 0.22, y: 0, w: 0.59, h: 0.79)
        let platter = Thing(x: 0.14, y: 0.37, w: 0.78, h: 0.46, confidence: 0.73)
        let plates = Thing(x: 0.28, y: 0, w: 0.37, h: 0.24, confidence: 0.34)
        let p = PhotoAnalysis.analyze(photo, Detections(objects: [platter, plates], text: [patch]))
        XCTAssertFalse(p.whole)
        XCTAssertFalse(Framing.frame(p, on: phone).whole)
        XCTAssertTrue(p.why.contains("1 patch taken for text that the text reader couldn't read, or read only small print in: not lettering"),
                      p.why.joined(separator: " | "))
        XCTAssertFalse(p.why.contains { $0.hasPrefix("large type across it") }, p.why.joined(separator: " | "))
        let read = Thing(x: 0.3, y: 0.1, w: 0.45, h: 0.12)
        let cover = PhotoAnalysis.analyze(photo, Detections(objects: [platter, plates], text: [patch], lines: [read]))
        XCTAssertTrue(cover.whole)
        XCTAssertTrue(cover.why.contains { $0.hasPrefix("large type across it") }, cover.why.joined(separator: " | "))
    }

    /// #168: a tall patch with only small print read in it (labels on things on a shelf, made up here) isn't large type
    /// either: a photo, not a cover shown whole.
    func testATallPatchWithSmallPrintIsntType() {
        let patch = Thing(x: 0.3, y: 0.05, w: 0.35, h: 0.7)
        let labels: [Thing] = [0.2, 0.35, 0.5, 0.62].map { Thing(x: 0.42, y: $0, w: 0.02, h: 0.055) }
        let shelf = Thing(x: 0.32, y: 0.1, w: 0.34, h: 0.6, confidence: 0.6)
        let p = PhotoAnalysis.analyze(Photo(src: "demo:shelf", width: 6000, height: 4000),
                                      Detections(objects: [shelf], text: [patch], lines: labels))
        XCTAssertFalse(p.whole, p.why.joined(separator: " | "))
        // The same patch no taller than a big line of type stays lettering, whatever the reader made of it.
        let line = Thing(x: 0.1, y: 0.3, w: 0.7, h: 0.2)
        XCTAssertTrue(PhotoAnalysis.analyze(Photo(src: "demo:shelf", width: 6000, height: 4000),
                                            Detections(objects: [shelf], text: [line], lines: labels)).whole)
    }

    /// #89: five patches of "text" over four ninths of a made-up photo of an outdoor event made it a map; the two
    /// tall ones (a building's columns) had nothing in them the reader could read. Three small ones aren't a map.
    func testPatchesTheReaderReadsNothingInDontMakeAMap() {
        let photo = Photo(src: "demo:event", width: 5800, height: 3950)
        let small: [Thing] = [Thing(x: 0.54, y: 0.03, w: 0.02, h: 0.03), Thing(x: 0.24, y: 0.67, w: 0.06, h: 0.04),
                              Thing(x: 0.8, y: 0.8, w: 0.05, h: 0.03)]
        let tall: [Thing] = [Thing(x: 0.41, y: 0.17, w: 0.24, h: 0.09), Thing(x: 0.41, y: 0.28, w: 0.22, h: 0.12)]
        let p = PhotoAnalysis.analyze(photo, Detections(text: small + tall))
        XCTAssertFalse(p.whole, p.why.joined(separator: " | "))
        XCTAssertTrue(p.why.contains("2 patches taken for text that the text reader couldn't read, or read only small print in: not lettering"),
                      p.why.joined(separator: " | "))
        // Read, they're lettering again, and the five pieces over four ninths are a map.
        let map = PhotoAnalysis.analyze(photo, Detections(text: small + tall, lines: tall))
        XCTAssertTrue(map.whole, map.why.joined(separator: " | "))
    }

    /// #89 and #95: detail all over a photo makes it a texture, which fills the screen; but with an object that
    /// stands out (a speaker, an animal) it isn't one: it's zoomed out, so there's
    /// setting around the focus.
    func testATextureWithAFocusDoesntFillTheScreen() {
        let photo = Photo(src: "demo:seafloor", width: 1620, height: 1080)
        let even: [Double] = Array(repeating: 0.5, count: 24)
        let animal = Thing(x: 0.37, y: 0.28, w: 0.31, h: 0.25, confidence: 0.45)
        let plain = PhotoAnalysis.analyze(photo, Detections(edges: even))
        XCTAssertTrue(plain.fill)
        let p = PhotoAnalysis.analyze(photo, Detections(edges: even, objects: [animal]))
        XCTAssertFalse(p.fill)
        XCTAssertEqual(p.keepLabel, "the main object")
        XCTAssertTrue(p.why.contains("with a focus, not a texture: it doesn't fill the screen"), p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        XCTAssertFalse(f.fillsScreen)
        XCTAssertLessThan(f.scale, Framing.frame(plain, on: phone).scale)
    }

    /// #85: the caption names two people and only one face is found (the other's is hidden). The object
    /// that stands out around the face takes in both, and is kept on the screen. A film's title in quotes isn't
    /// a third name.
    func testTheCaptionNamesTwoAndOneFaceIsFound() {
        let caption = "A made-up still of Pat Example (left) and Lee Sample from the film “The Long Made-Up Night.”"
        XCTAssertEqual(PhotoAnalysis.captionNames(caption).map(\.name), ["Pat Example", "Lee Sample"])
        let face = Face(x: 0.56, y: 0.28, w: 0.08, h: 0.14, sharpness: 600)
        let body = Thing(x: 0.44, y: 0.17, w: 0.32, h: 0.77)
        let both = Thing(x: 0.16, y: 0.19, w: 0.62, h: 0.81, confidence: 0.8)
        let photo = Photo(src: "demo:pair", width: 4600, height: 2600, caption: caption)
        let p = PhotoAnalysis.analyze(photo, Detections(faces: [face], bodies: [body], objects: [both]))
        XCTAssertEqual(p.keep[0], 0.16, accuracy: 1e-9)
        XCTAssertEqual(p.keep[2], 0.78, accuracy: 1e-9)
        XCTAssertEqual(p.keepLabel, "the people the caption names")
        XCTAssertTrue(p.why.contains { $0.hasPrefix("the caption names 2 people and 1 face is found") }, p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        for d in [f.driftXMin, 0, f.driftXMax] {
            XCTAssertGreaterThanOrEqual(f.x + d + 0.16 * f.width, -1e-6, "drift \(d)")
            XCTAssertLessThanOrEqual(f.x + d + 0.78 * f.width, phone.width + 1e-6, "drift \(d)")
        }
        // Before, centered on the face, the other person was off the screen.
        let before = PhotoAnalysis.analyze(photo, Detections(faces: [face], bodies: [body]))
        let g = Framing.frame(before, on: phone)
        XCTAssertLessThan(g.x + 0.16 * g.width, 0)
        // A caption that names one person doesn't widen it.
        let one = PhotoAnalysis.analyze(Photo(src: "demo:pair", width: 4600, height: 2600,
                                              caption: "Pat Example looks out over a made-up bay."),
                                        Detections(faces: [face], bodies: [body], objects: [both]))
        XCTAssertEqual(one.keep[0], 0.44, accuracy: 0.05)
    }

    /// #87: a photo made smaller than the story's open space (so no one is cut by the screen's sides), its
    /// subject at its top. Putting the subject in the middle left the photo low, just over the caption; the owner
    /// wanted it higher and more centered. It's centered in the open space, leaning a quarter of the way toward the
    /// subject in the middle.
    func testASmallPhotoInAStoryIsCenteredInTheOpenSpace() {
        let photo = Photo(src: "demo:award", width: 4000, height: 3000, kind: .subject, roi: [0.65, 0, 0.92, 0.36],
                          anchorX: 0.78, anchorY: 0.14, mainX: 0.78, mainY: 0.14, solo: true,
                          keep: [0.04, 0.04, 0.88, 0.92], keepLabel: "the people")
        let f = Framing.frame(photo, on: phone)
        let open = Framing.storyOpening(phone)
        XCTAssertLessThan(f.height, open.bottom - open.top)
        let middle: Double = (open.top + open.bottom) / 2
        let centered: Double = middle - f.height / 2
        let subjectInMiddle: Double = middle - 0.18 * f.height
        XCTAssertEqual(f.storyY, centered + Framing.storyLean * (subjectInMiddle - centered), accuracy: 1e-6)
        XCTAssertLessThan(f.storyY, subjectInMiddle - 50, "higher than with the subject in the middle")
        XCTAssertGreaterThanOrEqual(f.storyY, open.top)
        XCTAssertLessThanOrEqual(f.storyY + f.height, open.bottom)
    }

    // MARK: - The owner's reframings on build 260 (feedback #126, #127)

    /// #126: three people in a scene (made up here), one face sharp, and two more faces: one cut by the photo's
    /// right side, one low in a corner (someone in the foreground). Counting those made five faces, a crowd,
    /// framed as a scene and zoomed out to keep all of them. They're at the picture's edges, not a crowd: the
    /// sharp face is the subject, and the two people standing with them are kept whole.
    func testFacesAtThePhotosEdgesDontMakeACrowd() {
        let photo = Photo(src: "demo:gathering", width: 5000, height: 3300)
        let faces: [Face] = [Face(x: 0.5, y: 0.23, w: 0.055, h: 0.08, sharpness: 510),
                             Face(x: 0.37, y: 0.27, w: 0.043, h: 0.065, sharpness: 230),
                             Face(x: 0.95, y: 0.18, w: 0.045, h: 0.07, sharpness: 240),
                             Face(x: 0.66, y: 0.29, w: 0.042, h: 0.064, sharpness: 110),
                             Face(x: -0.002, y: 0.88, w: 0.06, h: 0.09, sharpness: 140)]
        let bodies: [Thing] = [Thing(x: 0.62, y: 0.26, w: 0.13, h: 0.57), Thing(x: 0.31, y: 0.25, w: 0.14, h: 0.47)]
        let p = PhotoAnalysis.analyze(photo, Detections(faces: faces, bodies: bodies))
        XCTAssertEqual(p.kind, .subject, p.why.joined(separator: " | "))
        XCTAssertFalse(p.why.contains { $0.contains("a crowd") }, p.why.joined(separator: " | "))
        XCTAssertTrue(p.why.contains { $0.contains("left out: cut by the photo's side") }, p.why.joined(separator: " | "))
        XCTAssertLessThan(p.roi[2], 0.9, "the face at the right side isn't in the group")
        XCTAssertEqual(p.keep[0], 0.31, accuracy: 0.01)
        XCTAssertEqual(p.keep[2], 0.75, accuracy: 0.01)
        let f = Framing.frame(p, on: phone)
        let cover: Double = max(phone.width / 5000, phone.height / 3300)
        XCTAssertGreaterThan(f.scale / cover, 0.6, "not zoomed out for the faces at the edges")
        // Five faces well inside the photo are still a crowd.
        let inside: [Face] = (0..<5).map { Face(x: 0.15 + Double($0) * 0.15, y: 0.3, w: 0.05, h: 0.075, sharpness: 300) }
        XCTAssertTrue(PhotoAnalysis.analyze(photo, Detections(faces: inside)).why.contains { $0.contains("a crowd") })
    }

    /// #127: one person in focus (made up here) between two people whose faces aren't found, turned away. Keeping
    /// those two whole zoomed the photo out to about a third of the fill size; the owner cut them and kept the
    /// person in focus. A caption that names more people than there are faces still keeps them whole (#85).
    func testPeopleWhoseFacesArentFoundBesideTheSubjectArentKeptWhole() {
        let photo = Photo(src: "demo:workshop", width: 5400, height: 3600)
        let face = Face(x: 0.43, y: 0.09, w: 0.07, h: 0.11, sharpness: 540)
        let bodies: [Thing] = [Thing(x: 0.36, y: 0.05, w: 0.2, h: 0.89), Thing(x: 0.05, y: 0, w: 0.3, h: 1),
                               Thing(x: 0.58, y: 0.01, w: 0.25, h: 0.88)]
        let p = PhotoAnalysis.analyze(photo, Detections(faces: [face], bodies: bodies))
        XCTAssertTrue(p.why.contains("2 people whose face isn't found, beside the person in focus: not kept whole"),
                      p.why.joined(separator: " | "))
        XCTAssertEqual(p.keepLabel, "the person")
        XCTAssertGreaterThan(p.keep[0], 0.3)
        XCTAssertLessThan(p.keep[2], 0.6)
        let f = Framing.frame(p, on: phone)
        let cover: Double = max(phone.width / 5400, phone.height / 3600)
        XCTAssertGreaterThan(f.scale / cover, 0.6)
        let named = Photo(src: "demo:workshop", width: 5400, height: 3600,
                          caption: "Pat Example, Lee Sample and Kim Madeup at a made-up workshop.")
        let n = PhotoAnalysis.analyze(named, Detections(faces: [face], bodies: bodies))
        XCTAssertLessThan(n.keep[0], 0.1, n.why.joined(separator: " | "))
        XCTAssertGreaterThan(n.keep[2], 0.8)
    }

    /// #179: a person sitting (made up here), low in the photo. In the story their head and shoulders were in the
    /// middle of the open space, the rest of them down to the caption; the owner moved the photo up until the middle
    /// of all of them was, the photo's bottom edge above the caption.
    func testOnePersonIsCenteredWholeInAStory() throws {
        let photo = Photo(src: "demo:chair", width: 3900, height: 2600, caption: "Pat Example, photographed on May 6.")
        let face = Face(x: 0.5, y: 0.46, w: 0.08, h: 0.12, sharpness: 900)
        let body = Thing(x: 0.2, y: 0.4, w: 0.52, h: 0.6)
        let p = PhotoAnalysis.analyze(photo, Detections(faces: [face], bodies: [body]))
        XCTAssertEqual(p.figure.count, 2)
        XCTAssertEqual(p.figure[0], 0.4, accuracy: 0.01)
        XCTAssertEqual(p.figure[1], 1, accuracy: 0.01)
        let f = Framing.frame(p, on: phone)
        XCTAssertFalse(f.fillsScreen)
        let open = Framing.storyOpening(phone)
        XCTAssertEqual(f.storyY + 0.7 * f.height, (open.top + open.bottom) / 2, accuracy: 20, "the middle of them")
        XCTAssertGreaterThanOrEqual(f.storyY + 0.4 * f.height, Framing.headroom * phone.height, "with room above their head")
        XCTAssertGreaterThanOrEqual(f.storyY + f.height, open.bottom - Framing.storyAbove - 0.5)
        XCTAssertGreaterThanOrEqual(f.storyY, f.y, "as the story opens it only moves down")
        XCTAssertTrue(Framing.reasons(p, on: phone).contains { $0.hasPrefix("in the story, all of the person") })
        // Before, only their head and shoulders were centered, and the rest of them was down to the caption.
        var before = p
        before.figure = []
        XCTAssertGreaterThan(Framing.frame(before, on: phone).storyY, f.storyY + 50)
        // Two people are framed as they were.
        let two = [face, Face(x: 0.3, y: 0.46, w: 0.08, h: 0.12, sharpness: 900)]
        XCTAssertEqual(PhotoAnalysis.analyze(photo, Detections(faces: two, bodies: [body])).figure, [])
    }

    /// #178: a close-up (made up here). The whole of the head, from the hair to the chin, goes in the middle of the
    /// open space in the story: the photo comes lower than the room above the head needs, by no more than `closeDrop`.
    func testACloseUpsWholeHeadIsCenteredInAStory() throws {
        let photo = Photo(src: "demo:closeup", width: 4800, height: 3200, caption: "Pat Example speaks on Monday.")
        let face = Face(x: 0.3, y: 0.25, w: 0.26, h: 0.39, sharpness: 800)
        let body = Thing(x: 0, y: 0.03, w: 0.75, h: 0.97)
        let p = PhotoAnalysis.analyze(photo, Detections(faces: [face], bodies: [body]))
        let f = Framing.frame(p, on: phone)
        let open = Framing.storyOpening(phone)
        let line: Double = Framing.headroom * phone.height
        XCTAssertGreaterThan(f.storyY + 0.03 * f.height, line + 10, "lower than the room above the head needs")
        XCTAssertLessThanOrEqual(f.storyY, Framing.closeDrop * phone.height + 0.5)
        XCTAssertEqual(f.storyY + 0.385 * f.height, (open.top + open.bottom) / 2, accuracy: 25, "the middle of the head")
        XCTAssertLessThan(f.storyY + 0.74 * f.height, open.bottom, "the chin above the caption")
        XCTAssertTrue(Framing.reasons(p, on: phone).contains { $0.hasPrefix("in the story, a close-up: the whole") })
        // Farther off, the head is a small part of the space, and the person too tall for it: as it was.
        let far = Face(x: 0.45, y: 0.12, w: 0.08, h: 0.12, sharpness: 800)
        let q = PhotoAnalysis.analyze(photo, Detections(faces: [far], bodies: [Thing(x: 0.4, y: 0.05, w: 0.2, h: 0.95)]))
        XCTAssertNil(Framing.storyPerson(q, height: 700, on: phone))
    }

    /// Notes and photos kept from before a person's figure, and a head's width, were kept still read.
    func testPhotosFromBeforeTheFigureStillRead() throws {
        let p = try JSONDecoder().decode(Photo.self, from: Data(#"{"src":"demo:1"}"#.utf8))
        XCTAssertEqual(p.figure, [])
        let f = try JSONDecoder().decode(Face.self, from: Data(#"{"x":0.1,"y":0.1,"w":0.2,"h":0.2,"confidence":1,"sharpness":9}"#.utf8))
        XCTAssertNil(f.head)
        XCTAssertEqual(p.wholeHead, [])
    }

    /// #178: a head turned to the side (made up here). Centered on the face, the screen's side cut the back of it; the
    /// whole head is centered instead. One that's all on the screen anyway stays centered on the face.
    func testTheScreensSideDoesntCutTheBackOfAHead() throws {
        let photo = Photo(src: "demo:turned", width: 4800, height: 3200, caption: "Pat Example speaks on Monday.")
        let body = Thing(x: 0, y: 0.03, w: 0.75, h: 0.97)
        func x(_ head: [Double]?) -> (left: Double, right: Double, middle: Double, why: [String]) {
            let face = Face(x: 0.3, y: 0.25, w: 0.26, h: 0.39, sharpness: 800, head: head)
            let p = PhotoAnalysis.analyze(photo, Detections(faces: [face], bodies: [body]))
            let f = Framing.frame(p, on: phone)
            return (f.x + 0.18 * f.width, f.x + 0.58 * f.width, f.x + 0.43 * f.width, Framing.reasons(p, on: phone))
        }
        let before = x(nil), after = x([0.18, 0.58]), narrow = x([0.27, 0.58])
        XCTAssertEqual(before.middle, phone.width / 2, accuracy: 0.5)
        XCTAssertLessThan(before.left, 0, "the back of the head was off the screen")
        XCTAssertGreaterThan(after.left, 0)
        XCTAssertEqual((after.left + after.right) / 2, phone.width / 2, accuracy: 0.5)
        XCTAssertTrue(after.why.contains { $0.hasPrefix("centered on the whole of the person's head") }, after.why.joined(separator: " | "))
        XCTAssertEqual(narrow.middle, phone.width / 2, accuracy: 0.5, "all on the screen: centered on the face")
    }

    /// The width of a head from the outline of the people in a photo (a made-up one, 100 by 100).
    func testTheWidthOfAHead() throws {
        let face = Face(x: 0.4, y: 0.3, w: 0.2, h: 0.3)
        var mask = [UInt8](repeating: 0, count: 10_000)
        for y in 22..<55 { for x in 32..<62 { mask[y * 100 + x] = 255 } }
        for y in 45..<55 { for x in 24..<32 { mask[y * 100 + x] = 255 } }  // a shoulder beside the jaw
        for y in 60..<100 { for x in 10..<90 { mask[y * 100 + x] = 255 } }
        let span = try XCTUnwrap(PhotoAnalysis.headSpan(mask: mask, columns: 100, rows: 100, face: face))
        XCTAssertEqual(span[0], 0.32, accuracy: 1e-9, "the shoulders, below, don't count")
        XCTAssertEqual(span[1], 0.62, accuracy: 1e-9)
        for x in 62..<100 { mask[40 * 100 + x] = 255 }
        XCTAssertNil(PhotoAnalysis.headSpan(mask: mask, columns: 100, rows: 100, face: face), "someone beside them")
        XCTAssertNil(PhotoAnalysis.headSpan(mask: [UInt8](repeating: 0, count: 10_000), columns: 100, rows: 100, face: face))
        XCTAssertNil(PhotoAnalysis.headSpan(mask: [], columns: 0, rows: 0, face: face))
    }
}
