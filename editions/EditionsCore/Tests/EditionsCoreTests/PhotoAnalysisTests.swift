import XCTest
@testable import EditionsCore

/// The phone's photo analysis (a port of the mockup's analyze3.py and editions.py's caption rule), on made-up
/// detections: no photos.
final class PhotoAnalysisTests: XCTestCase {
    typealias Face = Detections.Face
    typealias Thing = Detections.Thing

    private func photo(_ caption: String = "") -> Photo {
        Photo(src: "https://example.com/a.jpg", caption: caption)
    }

    func testNoFacesNoMapKeepsTheMiddle() {
        let p = PhotoAnalysis.analyze(photo(), Detections())
        XCTAssertEqual(p.kind, .scene)
        XCTAssertEqual(p.roi, [0.15, 0.15, 0.85, 0.85])
        XCTAssertEqual(p.why.first, "no faces")
        XCTAssertTrue(p.why.contains { $0.contains("middle 70%") })
    }

    func testOnePersonInFocus() {
        let face = Face(x: 0.45, y: 0.2, w: 0.1, h: 0.15)
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: [face]))
        XCTAssertEqual(p.kind, .subject)
        XCTAssertTrue(p.solo)
        XCTAssertEqual(p.anchorX!, 0.5, accuracy: 1e-9)
        XCTAssertEqual(p.anchorY!, 0.275, accuracy: 1e-9)
        // Head and shoulders, padded: x 0.45 - 0.07 - 0.04, y 0.2 - 0.075 - 0.04, to x 0.62 + 0.04, y 0.53 + 0.04.
        let expected: [Double] = [0.34, 0.085, 0.66, 0.57]
        for (a, b) in zip(p.roi, expected) { XCTAssertEqual(a, b, accuracy: 1e-9) }
        XCTAssertTrue(p.why.contains("one person in focus: centered on their face"))
    }

    func testBlurredAndBehindFacesStayOutOfTheGroup() {
        let main = Face(x: 0.4, y: 0.2, w: 0.1, h: 0.15, sharpness: 100)
        let blurred = Face(x: 0.7, y: 0.2, w: 0.1, h: 0.15, sharpness: 20)
        let behind = Face(x: 0.52, y: 0.15, w: 0.07, h: 0.1, sharpness: 90)
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: [blurred, main, behind]))
        XCTAssertTrue(p.solo)
        XCTAssertEqual(p.anchorX!, 0.45, accuracy: 1e-9)
        XCTAssertTrue(p.why[0].contains("left out: blurred, behind them"), p.why[0])
    }

    func testAGroupSideBySide() {
        let a = Face(x: 0.2, y: 0.2, w: 0.1, h: 0.15, sharpness: 100)
        let b = Face(x: 0.6, y: 0.24, w: 0.09, h: 0.14, sharpness: 80)
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: [b, a]))
        XCTAssertEqual(p.kind, .subject)
        XCTAssertFalse(p.solo)
        XCTAssertEqual(p.anchorX!, (0.2 + 0.69) / 2, accuracy: 1e-9)
        XCTAssertEqual(p.groupWidth, 0.49, accuracy: 1e-9)
        // The main person: the bigger, sharper face.
        XCTAssertEqual(p.mainX!, 0.25, accuracy: 1e-9)
    }

    func testTheCaptionPicksTheMainPersonOnlyInATie() {
        let left = Face(x: 0.2, y: 0.2, w: 0.09, h: 0.14, sharpness: 90)
        let right = Face(x: 0.6, y: 0.2, w: 0.1, h: 0.15, sharpness: 100)
        let named = PhotoAnalysis.analyze(photo("Jane Doe, left, talks with John Roe on Monday."),
                                          Detections(faces: [left, right]))
        XCTAssertEqual(named.mainX!, 0.245, accuracy: 1e-9)
        XCTAssertTrue(named.why.last!.contains("at left: they're the main person"))

        // A place given after "with" is someone else's.
        let other = PhotoAnalysis.analyze(photo("Jane Doe talks with John Roe, left, on Monday."),
                                          Detections(faces: [left, right]))
        XCTAssertEqual(other.mainX!, 0.65, accuracy: 1e-9)

        // The photo's main subject is clearly bigger: it wins.
        let big = Face(x: 0.6, y: 0.2, w: 0.14, h: 0.2, sharpness: 100)
        let small = Face(x: 0.2, y: 0.2, w: 0.09, h: 0.14, sharpness: 100)
        let wins = PhotoAnalysis.analyze(photo("Jane Doe, left, talks with John Roe."), Detections(faces: [small, big]))
        XCTAssertEqual(wins.mainX!, 0.67, accuracy: 1e-9)
        XCTAssertTrue(wins.why.last!.contains("clearly bigger"))
    }

    func testCaptionPlaces() {
        XCTAssertEqual(PhotoAnalysis.captionPlace("Brooke Rollins, left, is joined by Robert Kennedy."), "left")
        XCTAssertEqual(PhotoAnalysis.captionPlace("Mary Peltola (far right) speaks."), "far right")
        XCTAssertNil(PhotoAnalysis.captionPlace("Anthony Porter leads a group including Edgar Vera (left)."))
        XCTAssertNil(PhotoAnalysis.captionPlace("A moose crosses the road."))
    }

    func testSmallFacesLowFacesAndCrowdsAreScenes() {
        let tiny = PhotoAnalysis.analyze(photo(), Detections(faces: [Face(x: 0.5, y: 0.3, w: 0.02, h: 0.03)]))
        XCTAssertEqual(tiny.kind, .scene)
        XCTAssertTrue(tiny.why[0].contains("too small"))

        let low = PhotoAnalysis.analyze(photo(), Detections(faces: [Face(x: 0.5, y: 0.8, w: 0.1, h: 0.15)]))
        XCTAssertEqual(low.kind, .scene)
        XCTAssertTrue(low.why[0].contains("low in the frame"))

        let crowd = (0..<6).map { Face(x: 0.1 + Double($0) * 0.13, y: 0.3, w: 0.06, h: 0.09) }
        let many = PhotoAnalysis.analyze(photo(), Detections(faces: crowd))
        XCTAssertEqual(many.kind, .scene)
        XCTAssertTrue(many.why[0].contains("a crowd"))
    }

    func testASceneKeepsWhereTheEyeGoesAtItsBreadth() {
        // A 10 by 10 map, bright around column 8, row 3.
        var map = [Double](repeating: 0.1, count: 100)
        for y in 2...4 { for x in 7...9 { map[y * 10 + x] = 1 } }
        let p = PhotoAnalysis.analyze(photo(), Detections(saliency: map, columns: 10, rows: 10))
        XCTAssertEqual(p.kind, .scene)
        // At least 70% of the width (against the right edge) and half the height, padded.
        XCTAssertEqual(p.roi[2], 1, accuracy: 1e-9)
        XCTAssertEqual(p.roi[0], 0.26, accuracy: 1e-9)
        XCTAssertGreaterThanOrEqual(p.roi[3] - p.roi[1], 0.5)
        XCTAssertGreaterThan(p.anchorX!, 0.7)
        XCTAssertLessThan(p.anchorY!, 0.5)
    }

    func testATextureFillsTheScreen() {
        let even = PhotoAnalysis.analyze(photo(), Detections(edges: [Double](repeating: 0.2, count: 24)))
        XCTAssertTrue(even.fill)
        var patchy = [Double](repeating: 0.02, count: 24)
        patchy[5] = 0.9
        XCTAssertFalse(PhotoAnalysis.analyze(photo(), Detections(edges: patchy)).fill)
    }

    func testSharpnessAndEdges() {
        let n = 64
        let flat = [UInt8](repeating: 128, count: n * n)
        let checks: [UInt8] = (0..<(n * n)).map { ($0 / n + $0 % n) % 2 == 0 ? 0 : 255 }
        XCTAssertEqual(PhotoAnalysis.sharpness(gray: flat, size: n), 0, accuracy: 1e-9)
        XCTAssertGreaterThan(PhotoAnalysis.sharpness(gray: checks, size: n), 1000)

        XCTAssertEqual(PhotoAnalysis.edgeGrid(gray: flat, width: n, height: n), [Double](repeating: 0, count: 24))
        // One sharp vertical line down the left: edges only in the left column of cells.
        let line: [UInt8] = (0..<(n * n)).map { $0 % n < 5 ? 0 : 255 }
        let grid = PhotoAnalysis.edgeGrid(gray: line, width: n, height: n)
        XCTAssertGreaterThan(grid[0], 0)
        XCTAssertEqual(grid[1], 0)
        XCTAssertEqual(grid[6], grid[0], accuracy: 0.05)
    }

    func testFramingSaysWhy() {
        let face = Face(x: 0.45, y: 0.2, w: 0.1, h: 0.15)
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: [face]))
        let why = Framing.reasons(p, on: .mockup)
        XCTAssertTrue(why.contains("centered on the person's face"), why.joined(separator: " | "))
        XCTAssertTrue(why.contains { $0.contains("fill zoom") })
        // Explaining doesn't change the framing.
        var lines: [String] = []
        XCTAssertEqual(Framing.frame(p, on: .mockup, layout: .edition(.mockup), why: &lines),
                       Framing.frame(p, on: .mockup, layout: .edition(.mockup)))
    }

    // MARK: - The owner's rules of Dec. 5, 2026 (feedback #3, #4, #5, #8)

    func testPeopleAndAnimalsAreKeptWhole() {
        let person = Thing(x: 0.2, y: 0.3, w: 0.12, h: 0.5)
        let dog = Thing(x: 0.5, y: 0.55, w: 0.2, h: 0.25, label: "Dog")
        let p = PhotoAnalysis.analyze(photo(), Detections(bodies: [person], animals: [dog]))
        let expected: [Double] = [0.2, 0.3, 0.7, 0.8]
        XCTAssertEqual(p.keep.count, 4)
        for (a, b) in zip(p.keep, expected) { XCTAssertEqual(a, b, accuracy: 1e-9) }
        XCTAssertEqual(p.keepLabel, "the person and the dog")
        XCTAssertTrue(p.why.contains { $0.hasPrefix("2 people or animals to keep whole") }, p.why.joined(separator: " | "))
        XCTAssertFalse(p.whole)
    }

    func testCloseUpsFarAwayCutAndCrowdsAreNotKept() {
        // A close-up (wider than half the photo), with someone far behind (small next to them).
        let near = Thing(x: 0.3, y: 0.2, w: 0.6, h: 0.8)
        let far = Thing(x: 0.1, y: 0.4, w: 0.03, h: 0.1)
        let close = PhotoAnalysis.analyze(photo(), Detections(bodies: [near, far]))
        XCTAssertTrue(close.keep.isEmpty)
        XCTAssertTrue(close.why.contains { $0.contains("close-up") }, close.why.joined(separator: " | "))

        let edge = PhotoAnalysis.analyze(photo(), Detections(bodies: [Thing(x: 0, y: 0.2, w: 0.2, h: 0.7)]))
        XCTAssertTrue(edge.keep.isEmpty)
        XCTAssertTrue(edge.why.contains { $0.contains("already cut by the photo's own edge") })

        let crowd: [Thing] = (0..<6).map { Thing(x: 0.05 + Double($0) * 0.15, y: 0.3, w: 0.1, h: 0.5) }
        let many = PhotoAnalysis.analyze(photo(), Detections(bodies: crowd))
        XCTAssertTrue(many.keep.isEmpty)
        XCTAssertTrue(many.why.contains { $0.contains("a crowd") })
    }

    func testAnObjectThatStandsOutIsTheFocus() {
        let truck = Thing(x: 0.72, y: 0.55, w: 0.14, h: 0.1, confidence: 0.9)
        let land = Thing(x: 0.05, y: 0.3, w: 0.9, h: 0.6)
        let p = PhotoAnalysis.analyze(photo(), Detections(objects: [land, truck]))
        XCTAssertEqual(p.kind, .scene)
        XCTAssertEqual(p.anchorX!, 0.79, accuracy: 1e-9)
        XCTAssertEqual(p.keepLabel, "the main object")
        let expected: [Double] = [0.72, 0.55, 0.86, 0.65]
        for (a, b) in zip(p.keep, expected) { XCTAssertEqual(a, b, accuracy: 1e-9) }
        // People and animals come first.
        let person = Thing(x: 0.2, y: 0.3, w: 0.12, h: 0.5)
        let q = PhotoAnalysis.analyze(photo(), Detections(bodies: [person], objects: [truck]))
        XCTAssertEqual(q.keepLabel, "the person")
    }

    func testMapsAndDiagramsAreShownWhole() {
        XCTAssertTrue(PhotoAnalysis.analyze(photo("A map shows the proposed road."), Detections()).whole)
        XCTAssertTrue(PhotoAnalysis.analyze(photo("The new trail is shown in red."), Detections()).whole)
        XCTAssertFalse(PhotoAnalysis.analyze(photo("A fisherman charts a course past the spit."), Detections()).whole)
        XCTAssertNil(PhotoAnalysis.captionGraphic("A photographer maps out the shot."))
        XCTAssertEqual(PhotoAnalysis.captionGraphic("This graphic shows the vote."), "graphic")

        // Labels all over the image.
        let spots: [(Double, Double)] = [(0.1, 0.1), (0.7, 0.15), (0.4, 0.5), (0.15, 0.8), (0.8, 0.85)]
        let labels: [Thing] = spots.map { Thing(x: $0.0, y: $0.1, w: 0.1, h: 0.03) }
        let map = PhotoAnalysis.analyze(photo(), Detections(text: labels))
        XCTAssertTrue(map.whole)
        XCTAssertTrue(map.why.last!.contains("shown whole"), map.why.joined(separator: " | "))

        // Not with a face: a sign behind someone.
        let face = Face(x: 0.45, y: 0.2, w: 0.1, h: 0.15)
        let mayor = PhotoAnalysis.analyze(photo("A map hangs behind the mayor."), Detections(faces: [face], text: labels))
        XCTAssertFalse(mayor.whole)

        // A few words in one place aren't a map.
        let sign: [Thing] = (0..<5).map { Thing(x: 0.4 + Double($0) * 0.02, y: 0.4, w: 0.02, h: 0.03) }
        XCTAssertFalse(PhotoAnalysis.analyze(photo(), Detections(text: sign)).whole)
    }

    /// Notes from build 135 have no bodies, animals, objects or text: they still read.
    func testEarlierNotesStillRead() throws {
        let json = #"{"faces":[{"x":0.1,"y":0.2,"w":0.1,"h":0.1,"confidence":1,"sharpness":50}],"saliency":[],"columns":0,"rows":0,"edges":[]}"#
        let d = try JSONDecoder().decode(Detections.self, from: Data(json.utf8))
        XCTAssertEqual(d.faces.count, 1)
        XCTAssertTrue(d.bodies.isEmpty && d.animals.isEmpty && d.objects.isEmpty && d.text.isEmpty)
        let full = Detections(bodies: [Thing(x: 0.1, y: 0.1, w: 0.2, h: 0.5)],
                              animals: [Thing(x: 0.5, y: 0.5, w: 0.2, h: 0.2, label: "Cat")])
        let back = try JSONDecoder().decode(Detections.self, from: JSONEncoder().encode(full))
        XCTAssertEqual(back, full)
    }

    // MARK: - The owner's notes on build 144 (feedback #32)

    /// #32: small portraits put together in two level rows, too small for the grid rule: shown whole too. Not
    /// faces of mixed sizes at different heights, as in a crowd.
    func testSmallPortraitsInRowsAreShownWhole() {
        let wall: [Face] = [Face(x: 0.18, y: 0.3, w: 0.045, h: 0.065, sharpness: 220),
                            Face(x: 0.7, y: 0.29, w: 0.05, h: 0.07, sharpness: 230),
                            Face(x: 0.12, y: 0.55, w: 0.038, h: 0.056, sharpness: 150),
                            Face(x: 0.31, y: 0.54, w: 0.042, h: 0.06, sharpness: 205),
                            Face(x: 0.83, y: 0.545, w: 0.043, h: 0.062, sharpness: 210)]
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: wall))
        XCTAssertTrue(p.whole, p.why.joined(separator: " | "))
        XCTAssertTrue(p.why.contains { $0.hasPrefix("5 faces in focus, of much the same size, in 2 level rows") },
                      p.why.joined(separator: " | "))
        let crowd: [Face] = [Face(x: 0.1, y: 0.3, w: 0.05, h: 0.07, sharpness: 220),
                             Face(x: 0.3, y: 0.36, w: 0.045, h: 0.065, sharpness: 210),
                             Face(x: 0.5, y: 0.6, w: 0.02, h: 0.03, sharpness: 200),
                             Face(x: 0.7, y: 0.52, w: 0.048, h: 0.07, sharpness: 200),
                             Face(x: 0.85, y: 0.62, w: 0.044, h: 0.064, sharpness: 215)]
        XCTAssertFalse(PhotoAnalysis.analyze(photo(), Detections(faces: crowd)).whole)
    }

    // MARK: - The owner's notes on build 140 (feedback #28)

    /// #28: big lettering in a photo with no one in it, from the text finder and the text reader: each line's
    /// left and right, for the framing not to cut. Not small text, and not in a photo of a person.
    func testBigLetteringIsFound() {
        let found = Thing(x: 0.3, y: 0.25, w: 0.47, h: 0.11)
        let read = Thing(x: 0.35, y: 0.3, w: 0.62, h: 0.28)
        let small = Thing(x: 0.05, y: 0.6, w: 0.1, h: 0.03)
        let p = PhotoAnalysis.analyze(photo(), Detections(text: [found, small], lines: [read]))
        let expected: [Double] = [0.3, 0.77, 0.35, 0.97]
        XCTAssertEqual(p.letters.count, 4)
        for (a, b) in zip(p.letters, expected) { XCTAssertEqual(a, b, accuracy: 1e-9) }
        XCTAssertTrue(p.why.contains { $0.hasPrefix("lettering (2 lines, x 0.30–0.97)") }, p.why.joined(separator: " | "))
        XCTAssertFalse(p.whole)
        let face = Face(x: 0.45, y: 0.2, w: 0.1, h: 0.15)
        let person = PhotoAnalysis.analyze(photo(), Detections(faces: [face], text: [found], lines: [read]))
        XCTAssertEqual(person.letters, [])
        // Notes from builds before the text reader still read.
        let old = try? JSONDecoder().decode(Detections.self, from: Data(#"{"faces":[],"text":[]}"#.utf8))
        XCTAssertEqual(old?.lines, [])
    }

    // MARK: - The owner's notes on build 137 (feedback #9, #12, #13, #15, #16, #17)

    /// #12: no one in focus, but the caption says its subject is at right: the person farthest right.
    func testTheCaptionPutsASceneSubjectAtItsSide() {
        let bodies: [Thing] = [Thing(x: 0.03, y: 0.5, w: 0.1, h: 0.33), Thing(x: 0.17, y: 0.45, w: 0.07, h: 0.25),
                               Thing(x: 0.55, y: 0.5, w: 0.1, h: 0.36), Thing(x: 0.7, y: 0.5, w: 0.1, h: 0.35),
                               Thing(x: 0.8, y: 0.5, w: 0.08, h: 0.3), Thing(x: 0.88, y: 0.5, w: 0.08, h: 0.27)]
        let sign = Thing(x: 0.35, y: 0.3, w: 0.12, h: 0.4, confidence: 0.4)
        let caption = "State Sen. Jane Doe, right, spoke to people gathered at the rally on Monday."
        let p = PhotoAnalysis.analyze(photo(caption), Detections(bodies: bodies, objects: [sign]))
        XCTAssertEqual(p.kind, .scene)
        XCTAssertEqual(p.anchorX!, 0.92, accuracy: 1e-9)
        let expected: [Double] = [0.88, 0.5, 0.96, 0.77]
        for (a, b) in zip(p.keep, expected) { XCTAssertEqual(a, b, accuracy: 1e-9) }
        XCTAssertTrue(p.why.contains { $0.hasPrefix("the caption puts its subject at right") }, p.why.joined(separator: " | "))
        // Not "no people": the object rule is only for photos without them.
        XCTAssertFalse(p.why.contains { $0.contains("an object stands out") })
        // No one found at all: toward that side.
        let empty = PhotoAnalysis.analyze(photo("A moose, left, crosses the road."), Detections())
        XCTAssertEqual(empty.anchorX!, 0, accuracy: 1e-9)
    }

    /// #146: "Pat Example, left, and Lee Sample wrestled …" is about both: no one found, the photo isn't pushed to
    /// the left side (the owner moved one from x 0.20 to 0.59, the two in the middle).
    func testACaptionPairingTwoPeopleIsAboutBoth() {
        let caption = "Pat Example of Made-Up Town, left, and Lee Sample of Other Town wrestled under a light."
        XCTAssertTrue(PhotoAnalysis.captionPair(caption))
        XCTAssertTrue(PhotoAnalysis.captionPair("Jane Doe (left) and John Roe talk in Juneau."))
        XCTAssertFalse(PhotoAnalysis.captionPair("Brooke Rollins, left, is joined by Robert Kennedy."))
        XCTAssertFalse(PhotoAnalysis.captionPair("Jane Doe, left, speaks with John Roe and Pat Example."))
        XCTAssertFalse(PhotoAnalysis.captionPair("A moose, left, crosses the road."))
        let p = PhotoAnalysis.analyze(photo(caption), Detections())
        XCTAssertFalse(p.why.contains { $0.hasPrefix("the caption puts its subject at") }, p.why.joined(separator: " | "))
        XCTAssertGreaterThan(p.anchorX ?? 0.5, 0.2)
        // One person given a place, alone: still toward that side.
        let one = PhotoAnalysis.analyze(photo("Pat Example, left, wrestled under a light."), Detections())
        XCTAssertEqual(one.anchorX!, 0, accuracy: 1e-9)
    }

    /// #9: headshots put together in two rows are shown whole; so is a photo whose caption reads its people
    /// out by rows.
    func testAGridOfPortraitsIsShownWhole() {
        let grid: [Face] = [Face(x: 0.1, y: 0.1, w: 0.22, h: 0.33), Face(x: 0.6, y: 0.12, w: 0.2, h: 0.31),
                            Face(x: 0.05, y: 0.6, w: 0.21, h: 0.32), Face(x: 0.4, y: 0.62, w: 0.22, h: 0.33),
                            Face(x: 0.7, y: 0.6, w: 0.21, h: 0.32)]
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: grid))
        XCTAssertTrue(p.whole)
        XCTAssertTrue(p.why.contains { $0.contains("in 2 rows") }, p.why.joined(separator: " | "))
        let rows = PhotoAnalysis.analyze(photo("Pictured top row, from left, are Jane Doe and John Roe."),
                                         Detections(faces: Array(grid.prefix(2))))
        XCTAssertTrue(rows.whole)
        // Two people side by side aren't a grid.
        let pair = PhotoAnalysis.analyze(photo(), Detections(faces: [Face(x: 0.2, y: 0.2, w: 0.14, h: 0.2),
                                                                     Face(x: 0.6, y: 0.22, w: 0.13, h: 0.2)]))
        XCTAssertFalse(pair.whole)
    }

    /// #17: large type across the image, and no one in focus (a book cover): shown whole. Not with a person in
    /// focus (#13: a sign behind someone speaking), and not a building's sign (#16).
    func testLargeTypeIsShownWhole() {
        let crowd: [Face] = (0..<5).map { Face(x: 0.1 + Double($0) * 0.16, y: 0.15, w: 0.1, h: 0.07) }
        let title = Thing(x: 0.02, y: 0.66, w: 0.9, h: 0.1)
        let cover = PhotoAnalysis.analyze(photo(), Detections(faces: crowd, text: [title], lines: [title]))
        XCTAssertTrue(cover.whole)
        XCTAssertTrue(cover.why.contains { $0.hasPrefix("large type across it") }, cover.why.joined(separator: " | "))

        let speaker = Face(x: 0.3, y: 0.22, w: 0.14, h: 0.2)
        let banner: [Thing] = [Thing(x: 0.62, y: 0.05, w: 0.28, h: 0.22), Thing(x: 0.55, y: 0.18, w: 0.32, h: 0.27)]
        XCTAssertFalse(PhotoAnalysis.analyze(photo(), Detections(faces: [speaker], text: banner)).whole)

        let sign: [Thing] = (0..<5).map { Thing(x: 0.3, y: 0.6 + Double($0) * 0.07, w: 0.26, h: 0.05) }
        XCTAssertFalse(PhotoAnalysis.analyze(photo(), Detections(text: sign)).whole)

        XCTAssertTrue(PhotoAnalysis.analyze(photo("The book cover."), Detections()).whole)
    }

    func testTheHeadsNotToCut() {
        let main = Face(x: 0.4, y: 0.2, w: 0.1, h: 0.15, sharpness: 100)
        let near = Face(x: 0.7, y: 0.22, w: 0.08, h: 0.12, sharpness: 90)
        let small = Face(x: 0.1, y: 0.3, w: 0.03, h: 0.04, sharpness: 90)
        let p = PhotoAnalysis.analyze(photo(), Detections(faces: [near, small, main]))
        let expected: [Double] = [0.385, 0.515, 0.688, 0.792]
        XCTAssertEqual(p.heads.count, 4)
        for (a, b) in zip(p.heads, expected) { XCTAssertEqual(a, b, accuracy: 1e-9) }
    }

    /// #15: a stock image with nothing in it: no photo break. Not a stock photo of something, nor an image
    /// that isn't stock.
    func testAStockAbstractHasNoPhotoBreak() {
        let stock = Photo(src: "https://example.com/s.jpg", caption: "iStock", credit: "Getty Images/iStockphoto")
        XCTAssertTrue(PhotoAnalysis.analyze(stock, Detections(edges: [Double](repeating: 0.02, count: 24))).abstract)
        // Feedback #19, #22: a stock image gets no break whatever is in it (blurred police lights, a car).
        let car = Thing(x: 0.3, y: 0.4, w: 0.3, h: 0.25)
        let lights = PhotoAnalysis.analyze(stock, Detections(objects: [car]))
        XCTAssertTrue(lights.abstract)
        XCTAssertTrue(lights.why.contains { $0.hasPrefix("a stock image (iStock)") }, lights.why.joined(separator: " | "))
        let shutter = Photo(src: "https://example.com/t.jpg", caption: "A made-up gavel. (Shutterstock)")
        XCTAssertTrue(PhotoAnalysis.analyze(shutter, Detections(objects: [car])).abstract)
        // Getty Images also sends news photos: only one with nothing in it loses its break.
        let news = Photo(src: "https://example.com/n.jpg", caption: "A made-up race.", credit: "Pat Example/Getty Images")
        XCTAssertFalse(PhotoAnalysis.analyze(news, Detections(objects: [car])).abstract)
        XCTAssertTrue(PhotoAnalysis.analyze(news, Detections(edges: [Double](repeating: 0.02, count: 24))).abstract)
        XCTAssertFalse(PhotoAnalysis.analyze(photo("Northern lights over the inlet."), Detections()).abstract)
    }

    /// Feedback #21: the only person found is a fan behind the glass, badly blurred; the player the caption
    /// names wasn't found at all. The fan isn't kept whole, so the framing goes where the eye goes.
    func testABlurredPersonIsNotKeptWhole() {
        let fan = Thing(x: 0.11, y: 0.24, w: 0.15, h: 0.35)
        let face = Face(x: 0.16, y: 0.27, w: 0.03, h: 0.05, sharpness: 45)
        let p = PhotoAnalysis.analyze(photo("A made-up player celebrates a goal."), Detections(faces: [face], bodies: [fan]))
        XCTAssertEqual(p.keep, [], p.why.joined(separator: " | "))
        XCTAssertTrue(p.why.contains("1 person out of focus (a badly blurred face): in the background, not kept whole"))
        // In focus, the same person is kept whole.
        var sharp = face
        sharp.sharpness = 400
        XCTAssertEqual(PhotoAnalysis.analyze(photo(), Detections(faces: [sharp], bodies: [fan])).keep.count, 4)
    }

    /// The caption names one person, who stands with their face hidden, and the one face found is someone's in the crowd:
    /// the photo is framed on the person named (the owner, Dec. 29, 2026).
    func testThePersonNamedWithTheirFaceHiddenIsTheSubject() {
        let caption = "Guide Robin Made-Up shows a made-up trick to visitors at a made-up park."
        let person = Detections.Thing(x: 0.20, y: 0.22, w: 0.16, h: 0.60, confidence: 0.6)
        let stray = Detections.Face(x: 0.88, y: 0.12, w: 0.05, h: 0.07, confidence: 0.6, sharpness: 60)
        func framed(_ caption: String, _ bodies: [Detections.Thing], _ faces: [Detections.Face]) -> Photo {
            PhotoAnalysis.analyze(Photo(src: "made-up", width: 1500, height: 1000, caption: caption),
                                  Detections(faces: faces, bodies: bodies))
        }
        let p = framed(caption, [person], [stray])
        XCTAssertEqual(p.kind, .subject)
        XCTAssertEqual(p.anchorX ?? 0, 0.28, accuracy: 0.001)
        XCTAssertEqual(p.keep.count, 4)
        XCTAssertEqual([p.keep[0], p.keep[2], p.keep[3]], [0.20, 0.36, 0.82], "all of them, not the face at the side")
        XCTAssertTrue(p.why.contains { $0.contains("not the face found on someone else") })
        let screen = ScreenSize(width: 393, height: 852)
        let f = Framing.frame(p, on: screen)
        XCTAssertEqual((393 / 2 - f.x) / f.width, 0.28, accuracy: 0.01, "in the middle of the screen")

        // The face is theirs, or someone nearer's, or there's another person, or the caption names no one: as before.
        let own = Detections.Face(x: 0.26, y: 0.24, w: 0.05, h: 0.07)
        XCTAssertEqual(framed(caption, [person], [own]).anchorX ?? 0, 0.285, accuracy: 0.001)
        let near = Detections.Face(x: 0.70, y: 0.15, w: 0.18, h: 0.27)
        XCTAssertEqual(framed(caption, [person], [near]).anchorX ?? 0, 0.79, accuracy: 0.001)
        let other = Detections.Thing(x: 0.55, y: 0.30, w: 0.15, h: 0.50, confidence: 0.6)
        XCTAssertEqual(framed(caption, [person, other], [stray]).anchorX ?? 0, 0.905, accuracy: 0.001)
        XCTAssertEqual(framed("A made-up trick at a made-up park.", [person], [stray]).anchorX ?? 0, 0.905, accuracy: 0.001)
    }

    private let phone = ScreenSize(width: 420, height: 912)

    /// #183: someone leaping, their face found and their body not, and a bystander found whole. What stands out around
    /// the face is the person named, all of them on the screen; the bystander isn't the subject.
    func testAPersonWhoseBodyIsNotFoundIsKeptWhole() {
        let face = Detections.Face(x: 0.30, y: 0.30, w: 0.04, h: 0.06, confidence: 0.7, sharpness: 400)
        let leap = Detections.Thing(x: 0.12, y: 0.08, w: 0.48, h: 0.88, confidence: 0.6)
        let bystander = Detections.Thing(x: 0.80, y: 0.20, w: 0.14, h: 0.45, confidence: 0.6)
        func analyzed(_ objects: [Detections.Thing]) -> Photo {
            PhotoAnalysis.analyze(Photo(src: "made-up", width: 3000, height: 2000, caption: "Robin Made-Up leaps at a made-up meet."),
                                  Detections(faces: [face], bodies: [bystander], objects: objects))
        }
        let p = analyzed([leap])
        XCTAssertEqual(p.anchorX ?? 0, 0.32, accuracy: 0.001, "their face, not the bystander")
        XCTAssertEqual(p.keepLabel, Photo.personFound)
        XCTAssertEqual(p.figure.count, 2)
        let f = Framing.frame(p, on: phone)
        XCTAssertGreaterThanOrEqual(f.x + 0.12 * f.width, 0)
        XCTAssertLessThanOrEqual(f.x + 0.60 * f.width, 420)
        // With nothing found around the face, the one found whole is the person named, as before.
        XCTAssertEqual(analyzed([]).anchorX ?? 0, 0.87, accuracy: 0.001)
        // A face that fills the object is a close-up's: nothing more to keep.
        let near = Detections.Face(x: 0.25, y: 0.20, w: 0.22, h: 0.33, confidence: 0.8, sharpness: 400)
        let close = PhotoAnalysis.analyze(Photo(src: "made-up", width: 3000, height: 2000), Detections(faces: [near], objects: [leap]))
        XCTAssertTrue(close.keep.isEmpty)
    }

    /// #182: the same, only a little too wide for the screen: the photo isn't made smaller, and the side away from their
    /// face goes off the screen.
    func testAPersonFoundRoughlyIsNotMadeSmallerForALittle() {
        let face = Detections.Face(x: 0.30, y: 0.38, w: 0.05, h: 0.07, confidence: 0.8, sharpness: 900)
        func framed(_ w: Double) -> PhotoFrame {
            let around = Detections.Thing(x: 0.20, y: 0.14, w: w, h: 0.84, confidence: 0.7)
            let p = PhotoAnalysis.analyze(Photo(src: "made-up", width: 3000, height: 2400),
                                          Detections(faces: [face], objects: [around]))
            XCTAssertEqual(p.keepLabel, Photo.personFound)
            return Framing.frame(p, on: phone)
        }
        let fits = framed(0.30), over = framed(0.48), far = framed(0.58)
        XCTAssertEqual(over.scale, fits.scale, accuracy: 1e-9, "a little too wide: as big as before")
        XCTAssertEqual(over.x + 0.20 * over.width, 8, accuracy: 1, "their near side at the screen's edge")
        XCTAssertGreaterThan(over.x + 0.68 * over.width, 420)
        XCTAssertLessThan(far.scale, fits.scale, "far too wide: smaller")
        XCTAssertLessThanOrEqual(far.x + 0.78 * far.width, 413)
    }

    /// #180: someone lying down, seen from above: a face, no body, and what they wear under it. On the edition, all of
    /// them is in the middle of the space above the card, not only their head and shoulders.
    func testSomeoneLyingDownIsHigherOnTheEdition() {
        let face = Detections.Face(x: 0.46, y: 0.42, w: 0.06, h: 0.09, confidence: 0.7, sharpness: 150)
        let dress = Detections.Thing(x: 0.30, y: 0.62, w: 0.34, h: 0.36, confidence: 0.5)
        func analyzed(_ objects: [Detections.Thing]) -> Photo {
            PhotoAnalysis.analyze(Photo(src: "made-up", width: 4000, height: 2800), Detections(faces: [face], objects: objects))
        }
        let p = analyzed([dress]), plain = analyzed([])
        XCTAssertTrue(p.lying)
        XCTAssertFalse(plain.lying)
        let a = Framing.shown(p, on: phone), b = Framing.shown(plain, on: phone)
        XCTAssertEqual(a.scale, b.scale, accuracy: 1e-9)
        XCTAssertLessThan(a.y, b.y - 40, "moved up")
        let top = a.y + (p.headTop ?? 0) * a.height
        XCTAssertGreaterThan(top, 0.04 * 912, "their head stays on the screen")
        XCTAssertGreaterThanOrEqual(a.y + a.height, FrameLayout.edition(phone).cardTop, "no gap above the card")
        // Something off to the side isn't them.
        XCTAssertFalse(analyzed([Detections.Thing(x: 0.60, y: 0.62, w: 0.30, h: 0.30, confidence: 0.6)]).lying)
    }

    /// #184 and #181: two things stand out alike, and the photo is about both: centered between them, and smaller if
    /// need be. Not if they're far apart, or one is hardly found.
    func testTwoThingsThatStandOutAlikeAreBothKept() {
        let one = Detections.Thing(x: 0.40, y: 0.40, w: 0.18, h: 0.26, confidence: 0.44)
        func analyzed(_ x: Double, sure: Double = 0.42) -> Photo {
            PhotoAnalysis.analyze(Photo(src: "made-up", width: 2000, height: 1500),
                                  Detections(objects: [one, Detections.Thing(x: x, y: 0.10, w: 0.18, h: 0.24, confidence: sure)]))
        }
        let near = analyzed(0.60)
        XCTAssertEqual(near.keep, [0.40, 0.10, 0.78, 0.66])
        XCTAssertEqual(near.anchorX ?? 0, 0.59, accuracy: 0.001)
        let f = Framing.frame(near, on: phone)
        XCTAssertGreaterThanOrEqual(f.x + 0.40 * f.width, 0)
        XCTAssertLessThanOrEqual(f.x + 0.78 * f.width, 420)
        XCTAssertEqual(analyzed(0.02, sure: 0.30).keep[0], 0.40, accuracy: 1e-9, "the other is hardly found")
        let wide = PhotoAnalysis.analyze(Photo(src: "made-up", width: 3000, height: 1500),
                                         Detections(objects: [one, Detections.Thing(x: 0.02, y: 0.10, w: 0.18, h: 0.24, confidence: 0.42)]))
        XCTAssertEqual(wide.keep[0], 0.40, accuracy: 1e-9, "too far apart for a phone")
    }

    /// #185: three people around a table in a dim room, one half out of the photo: no face is sharp, but they're as sharp
    /// as each other, so no one is in the background, and the one at the photo's edge is one of them: all of its width.
    func testPeopleAroundATableInADimRoomAreAllShown() {
        func analyzed(_ sharp: [Double], edge: Double = 0.06, caption: String = "") -> Photo {
            let faces = [Detections.Face(x: 0.0, y: 0.26, w: edge, h: 0.09, confidence: 0.8, sharpness: sharp[0]),
                         Detections.Face(x: 0.40, y: 0.24, w: 0.07, h: 0.10, confidence: 0.8, sharpness: sharp[1]),
                         Detections.Face(x: 0.84, y: 0.28, w: 0.07, h: 0.10, confidence: 0.8, sharpness: sharp[2])]
            let bodies = [Detections.Thing(x: 0.0, y: 0.20, w: 0.22, h: 0.70), Detections.Thing(x: 0.30, y: 0.20, w: 0.30, h: 0.62),
                          Detections.Thing(x: 0.70, y: 0.22, w: 0.26, h: 0.74)]
            return PhotoAnalysis.analyze(Photo(src: "made-up", width: 3600, height: 2400, caption: caption),
                                         Detections(faces: faces, bodies: bodies))
        }
        let dim = analyzed([24, 26, 32]), why = dim.why.joined(separator: " | ")
        XCTAssertEqual(dim.keep.first ?? 1, 0, accuracy: 0.001, why)
        XCTAssertGreaterThanOrEqual(dim.keep.count > 2 ? dim.keep[2] : 0, 0.96, why)
        let f = Framing.frame(dim, on: phone)
        XCTAssertEqual(f.width, 420, accuracy: 1, "its whole width")
        XCTAssertEqual(f.x, 0, accuracy: 1)
        // The same in a bright room.
        XCTAssertEqual(Framing.frame(analyzed([600, 700, 800]), on: phone).width, 420, accuracy: 1)
        // One blurred next to the others is still in the background, and a small face at the edge isn't one of them.
        XCTAssertGreaterThan(analyzed([20, 700, 800]).keep.first ?? 0, 0.2)
        XCTAssertGreaterThan(analyzed([600, 700, 800], edge: 0.03).keep.first ?? 0, 0.2)
    }
}
