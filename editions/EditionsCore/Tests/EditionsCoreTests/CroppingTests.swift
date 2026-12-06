import XCTest
@testable import EditionsCore

/// Cropping, from the owner's feedback of Dec. 5, 2026, on made-up pictures: plain bars that are part of a photo's
/// file are left out (feedback #11), and a grid of portraits shows one person's portrait alone on the edition,
/// fading to the whole grid in the story (feedback #9).
final class CroppingTests: XCTestCase {
    let phone = ScreenSize(width: 420, height: 912)

    /// A grey picture: `value(x, y)` at each pixel.
    static func picture(_ w: Int, _ h: Int, _ value: (Int, Int) -> Int) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: w * h)
        for y in 0..<h {
            for x in 0..<w {
                out[y * w + x] = UInt8(max(0, min(255, value(x, y))))
            }
        }
        return out
    }

    /// Detail, as in a photo: brightness changing from pixel to pixel by up to `amount` either way.
    static func grain(_ x: Int, _ y: Int, _ amount: Int = 6) -> Int {
        (x * 7919 + y * 104_729) % (2 * amount + 1) - amount
    }

    /// A made-up photo's detail: busy, and different everywhere.
    static func busy(_ x: Int, _ y: Int) -> Int { 60 + (x * 37 + y * 91) % 140 }

    // MARK: - Plain bars (feedback #11)

    func testWhiteBarsAtTheSidesAreLeftOut() throws {
        let gray = Self.picture(200, 100) { x, y in x < 30 || x >= 170 ? 255 : Self.busy(x, y) }
        let inside = try XCTUnwrap(PhotoAnalysis.padding(gray: gray, width: 200, height: 100))
        XCTAssertEqual(inside[0], 31.0 / 200, accuracy: 1e-9)
        XCTAssertEqual(inside[2], 169.0 / 200, accuracy: 1e-9)
        XCTAssertEqual(inside[1], 0)
        XCTAssertEqual(inside[3], 1)
    }

    func testBlackBarsAtTheTopAndBottomAreLeftOut() throws {
        let gray = Self.picture(160, 200) { x, y in y < 40 || y >= 170 ? 2 : Self.busy(x, y) }
        let inside = try XCTUnwrap(PhotoAnalysis.padding(gray: gray, width: 160, height: 200))
        XCTAssertEqual(inside[0], 0)
        XCTAssertEqual(inside[1], 41.0 / 200, accuracy: 1e-9)
        XCTAssertEqual(inside[3], 169.0 / 200, accuracy: 1e-9)
    }

    func testAPlainSideIsNotABar() {
        // A plain column at one side only, a sky plain at the top only, bars of two colours, bars too thin, and
        // bars that leave too little: none of them are padding.
        let pictures: [[UInt8]] = [
            Self.picture(200, 100) { x, y in x < 30 ? 255 : Self.busy(x, y) },
            Self.picture(200, 100) { x, y in y < 30 ? 200 : Self.busy(x, y) },
            Self.picture(200, 100) { x, y in x < 30 ? 255 : x >= 170 ? 0 : Self.busy(x, y) },
            Self.picture(200, 100) { x, y in x < 2 || x >= 198 ? 255 : Self.busy(x, y) },
            Self.picture(200, 100) { x, y in x < 75 || x >= 125 ? 255 : Self.busy(x, y) },
            Self.picture(200, 100) { x, y in Self.busy(x, y) },
        ]
        for (k, gray) in pictures.enumerated() {
            XCTAssertNil(PhotoAnalysis.padding(gray: gray, width: 200, height: 100), "picture \(k)")
        }
        // Grain in the bars (a JPEG's) is still plain.
        let grainy = Self.picture(200, 100) { x, y in x < 30 || x >= 170 ? 250 + Self.grain(x, y, 3) : Self.busy(x, y) }
        XCTAssertNotNil(PhotoAnalysis.padding(gray: grainy, width: 200, height: 100))
    }

    func testThePictureInsideTheBarsIsFramedAsThePhoto() throws {
        let photo = Photo(src: "demo:padded", width: 1600, height: 1000, kind: .scene, roi: [0.3, 0.2, 0.7, 0.8],
                          anchorX: 0.5, anchorY: 0.5)
        let found = PhotoAnalysis.analyze(photo, Detections(padding: [0.2, 0, 0.8, 1]))
        XCTAssertEqual(found.content, [0.2, 0, 0.8, 1])
        XCTAssertTrue(found.why.contains { $0.hasPrefix("plain bars along its sides are part of the file") }, found.why.joined())
        let f = Framing.frame(found, on: phone)
        XCTAssertEqual(f.crop, [0.2, 0, 0.8, 1])
        // The frame has the inside picture's shape: 960 by 1000.
        XCTAssertEqual(f.width / f.height, 960.0 / 1000, accuracy: 1e-9)
        XCTAssertTrue(Framing.reasons(found, on: phone).contains { $0.contains("plain bars along its sides are left out") })
    }

    func testCroppingMovesWhatTheAnalysisFound() {
        var photo = Photo(src: "demo:crop", width: 2000, height: 1000, kind: .subject, roi: [0.5, 0.2, 0.9, 0.8],
                          anchorX: 0.75, anchorY: 0.5, mainX: 0.8, mainY: 0.4, groupWidth: 0.3)
        photo.keep = [0.6, 0.3, 0.9, 1]
        photo.heads = [0.1, 0.2, 0.7, 0.8]
        photo.content = [0, 0, 1, 1]
        let p = Framing.cropped(photo, to: (0.5, 0, 1, 1))
        XCTAssertEqual(p.width, 1000)
        XCTAssertEqual(p.height, 1000)
        // The roi's left edge stops at the crop's.
        for (a, b) in zip(p.roi, [0, 0.2, 0.8, 0.8]) {
            XCTAssertEqual(a, b, accuracy: 1e-9)
        }
        XCTAssertEqual(p.anchorX ?? -1, 0.5, accuracy: 1e-9)
        XCTAssertEqual(p.mainX ?? -1, 0.6, accuracy: 1e-9)
        XCTAssertEqual(p.groupWidth, 0.6, accuracy: 1e-9)
        XCTAssertEqual(p.keep[0], 0.2, accuracy: 1e-9)
        XCTAssertEqual(p.keep[2], 0.8, accuracy: 1e-9)
        XCTAssertEqual(p.heads.count, 2, "the head outside the crop is gone")
        XCTAssertEqual(p.heads[0], 0.4, accuracy: 1e-9)
        XCTAssertEqual(p.content, [])
    }

    // MARK: - A grid of portraits (feedback #9)

    /// Four made-up portraits, 2 by 2, of different brightness, with a white gutter between them (or none), and a
    /// face in the upper middle of each.
    static func grid(gutter: Int) -> (gray: [UInt8], faces: [Detections.Face]) {
        let n = 200, half = n / 2
        let g0 = half - gutter / 2, g1 = half + (gutter + 1) / 2
        let gray = picture(n, n) { x, y in
            if gutter > 0 && ((x >= g0 && x < g1) || (y >= g0 && y < g1)) { return 255 }
            let column = x < half ? 0 : 1, row = y < half ? 0 : 1
            return [40, 100, 160, 210][row * 2 + column] + grain(x, y)
        }
        let faces: [Detections.Face] = [
            .init(x: 0.17, y: 0.1, w: 0.15, h: 0.15),
            .init(x: 0.68, y: 0.1, w: 0.15, h: 0.15, sharpness: 300),
            .init(x: 0.17, y: 0.6, w: 0.15, h: 0.15),
            .init(x: 0.68, y: 0.6, w: 0.15, h: 0.15),
        ]
        return (gray, faces)
    }

    func testEachPortraitsPictureIsFound() throws {
        for gutter in [0, 4] {
            let g = Self.grid(gutter: gutter)
            let cells = PhotoAnalysis.cells(gray: g.gray, width: 200, height: 200, faces: g.faces)
            XCTAssertEqual(cells.map(\.label), ["face 0", "face 1", "face 2", "face 3"])
            // Each ends at the seams beside it (a pixel or two in from a gutter), and at the photo's edges.
            let edge = 0.5 - Double(gutter / 2) / 200
            let expected: [(Double, Double, Double, Double)] = [
                (0, 0, edge, edge), (1 - edge, 0, 1, edge), (0, 1 - edge, edge, 1), (1 - edge, 1 - edge, 1, 1),
            ]
            for (c, e) in zip(cells, expected) {
                XCTAssertEqual(c.x, e.0, accuracy: 0.016, "\(c.label), gutter \(gutter)")
                XCTAssertEqual(c.y, e.1, accuracy: 0.016, "\(c.label), gutter \(gutter)")
                XCTAssertEqual(c.x + c.w, e.2, accuracy: 0.016, "\(c.label), gutter \(gutter)")
                XCTAssertEqual(c.y + c.h, e.3, accuracy: 0.016, "\(c.label), gutter \(gutter)")
                XCTAssertGreaterThanOrEqual(c.confidence, 0.5)
            }
            // No white gutter inside a picture.
            let first = cells[0]
            let right = Int(((first.x + first.w) * 200).rounded()) - 1
            XCTAssertLessThan(g.gray[50 * 200 + right], 230, "gutter \(gutter)")
        }
    }

    func testWithoutASeamAPictureEndsHalfwayToTheNextFace() {
        // Two people side by side in one photo: there's no seam between them.
        let gray = Self.picture(200, 100) { x, y in 120 + Self.grain(x, y) }
        let faces: [Detections.Face] = [.init(x: 0.2, y: 0.2, w: 0.1, h: 0.2), .init(x: 0.6, y: 0.2, w: 0.1, h: 0.2)]
        let cells = PhotoAnalysis.cells(gray: gray, width: 200, height: 100, faces: faces)
        XCTAssertEqual(cells.count, 2)
        XCTAssertEqual(cells[0].x + cells[0].w, 0.45, accuracy: 0.011)
        XCTAssertEqual(cells[0].confidence, 0)
        // One big face alone: no pictures.
        XCTAssertEqual(PhotoAnalysis.cells(gray: gray, width: 200, height: 100, faces: [faces[0]]).count, 0)
    }

    func testTheEditionShowsOnePortraitAndTheStoryTheGrid() throws {
        let g = Self.grid(gutter: 4)
        let cells = PhotoAnalysis.cells(gray: g.gray, width: 200, height: 200, faces: g.faces)
        let photo = Photo(src: "demo:grid", width: 1600, height: 1600, kind: .subject)
        let found = PhotoAnalysis.analyze(photo, Detections(faces: g.faces, cells: cells))
        XCTAssertTrue(found.whole, found.why.joined(separator: " | "))
        // The sharpest face is the main one: its picture is the edition's.
        let main = cells[1]
        XCTAssertEqual(found.cell, [main.x, main.y, main.x + main.w, main.y + main.h])
        let cell = try XCTUnwrap(found.cellBox), region = try XCTUnwrap(found.cellRegionBox)
        XCTAssertTrue(region.x0 >= cell.x0 && region.x1 <= cell.x1 && region.y0 >= cell.y0 && region.y1 <= cell.y1)
        XCTAssertTrue(found.why.contains { $0.hasPrefix("on the edition, only the main person's own picture") })

        let story = Framing.frame(found, on: phone)
        let edition = try XCTUnwrap(Framing.editionFrame(found, on: phone))
        XCTAssertEqual(story.crop, [], "the story shows the whole grid")
        XCTAssertEqual(edition.crop, found.cell)
        XCTAssertEqual(Framing.shown(found, on: phone), edition)
        // Larger: the portrait's picture is drawn bigger than it is in the whole grid.
        let cw: Double = cell.x1 - cell.x0
        XCTAssertGreaterThan(edition.width / cw, story.width * 1.5)
        // The main face is on the screen, and the other faces aren't drawn.
        let face = g.faces[1]
        let fx0: Double = edition.x + (face.x - cell.x0) / cw * edition.width
        let fx1: Double = edition.x + (face.x + face.w - cell.x0) / cw * edition.width
        XCTAssertGreaterThanOrEqual(fx0, 0)
        XCTAssertLessThanOrEqual(fx1, phone.width)
        XCTAssertTrue(Framing.reasons(found, on: phone).first?.hasPrefix("on the edition, the main person's own picture") ?? false)

        // Not a grid: no portrait for the edition.
        let one = PhotoAnalysis.analyze(photo, Detections(faces: [g.faces[1]], cells: [cells[1]]))
        XCTAssertNil(Framing.editionFrame(one, on: phone))
        XCTAssertEqual(one.cell, [])
    }

    func testNotesFromBeforeCroppingStillRead() throws {
        let old = #"{"faces":[],"saliency":[],"columns":0,"rows":0,"edges":[]}"#
        let d = try JSONDecoder().decode(Detections.self, from: Data(old.utf8))
        XCTAssertEqual(d.padding, [])
        XCTAssertEqual(d.cells, [])
        let p = try JSONDecoder().decode(Photo.self, from: Data(#"{"src":"demo:1"}"#.utf8))
        XCTAssertEqual(p.content, [])
        XCTAssertNil(p.cellBox)
        let round = try JSONDecoder().decode(Photo.self, from: JSONEncoder().encode(
            Photo(src: "demo:2", content: [0.1, 0, 0.9, 1], cell: [0, 0, 0.5, 0.5], cellRegion: [0.1, 0.1, 0.4, 0.4])))
        XCTAssertEqual(round.content, [0.1, 0, 0.9, 1])
        XCTAssertEqual(round.cell, [0, 0, 0.5, 0.5])
        XCTAssertEqual(round.cellRegion, [0.1, 0.1, 0.4, 0.4])
    }
}
