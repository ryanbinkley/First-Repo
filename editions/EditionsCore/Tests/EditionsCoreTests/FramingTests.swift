import XCTest
@testable import EditionsCore

/// The Swift framing must match the mockup's `frameFor` (edition-logic.js, round 30). The expected values
/// come from running the mockup's own function on these made-up photos, with the app's edition card (360
/// tall since Dec. 5, 2026; the mockup's is 300):
/// `node docs/adn-app/story-engine/ios-fixtures.js docs/adn-app/story-engine/edition-logic.js`.
final class FramingTests: XCTestCase {
    static let photos: [String: Photo] = [
        "scene": Photo(src: "demo:scene", width: 1600.0, height: 1067.0, kind: .scene, roi: [0.049, 0.282, 0.97, 0.912], fill: true),
        "solo": Photo(src: "demo:solo", width: 1600.0, height: 1067.0, kind: .subject, roi: [0.42, 0.18, 0.58, 0.52], fill: false, anchorX: 0.5, anchorY: 0.3, mainX: 0.5, mainY: 0.3, groupWidth: 0.0, solo: true),
        "group": Photo(src: "demo:group", width: 1600.0, height: 1067.0, kind: .subject, roi: [0.1, 0.2, 0.9, 0.6], fill: false, anchorX: 0.5, anchorY: 0.35, mainX: 0.3, mainY: 0.33, groupWidth: 0.8, solo: false),
        "offcenter": Photo(src: "demo:offcenter", width: 1600.0, height: 1067.0, kind: .subject, roi: [0.7, 0.25, 0.85, 0.5], fill: false, anchorX: 0.78, anchorY: 0.35, mainX: 0.78, mainY: 0.35, groupWidth: 0.0, solo: true),
        "portrait": Photo(src: "demo:portrait", width: 1067.0, height: 1600.0, kind: .subject, roi: [0.3, 0.15, 0.7, 0.45], fill: false, anchorX: 0.5, anchorY: 0.28, mainX: 0.5, mainY: 0.28, groupWidth: 0.0, solo: true),
        "wide": Photo(src: "demo:wide", width: 1600.0, height: 600.0, kind: .scene, roi: [0.2, 0.2, 0.8, 0.8], fill: false),
    ]

    struct Expected {
        let photo: String, width: Double, height: Double, layout: String
        let s: Double, x: Double, y: Double, w: Double, h: Double, full: Bool, scene: Bool
        let xmin: Double, xmax: Double, ymin: Double, ymax: Double
    }

    static let expected: [Expected] = [
        Expected(photo: "scene", width: 390.0, height: 844.0, layout: "edition", s: 0.7910028116213683, x: -449.82549203373947, y: 0.0, w: 1265.6044985941894, h: 844.0, full: true, scene: true, xmin: -70.0, xmax: 70.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "scene", width: 390.0, height: 844.0, layout: "story", s: 0.7910028116213683, x: -449.82549203373947, y: 0.0, w: 1265.6044985941894, h: 844.0, full: true, scene: true, xmin: -70.0, xmax: 70.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "solo", width: 390.0, height: 844.0, layout: "edition", s: 0.7910028116213683, x: -437.8022492970947, y: 0.0, w: 1265.6044985941894, h: 844.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "solo", width: 390.0, height: 844.0, layout: "story", s: 0.7910028116213683, x: -437.8022492970947, y: 0.0, w: 1265.6044985941894, h: 844.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "group", width: 390.0, height: 844.0, layout: "edition", s: 0.3983130271790066, x: 0.0, y: 64.0, w: 637.3008434864105, h: 425.0, full: false, scene: false, xmin: -22.0, xmax: 0.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "group", width: 390.0, height: 844.0, layout: "story", s: 0.5801312089971884, x: -83.46298031865041, y: 24.0, w: 928.2099343955015, h: 619.0, full: false, scene: false, xmin: -22.0, xmax: 22.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "offcenter", width: 390.0, height: 844.0, layout: "edition", s: 0.7910028116213683, x: -792.1715089034677, y: 0.0, w: 1265.6044985941894, h: 844.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "offcenter", width: 390.0, height: 844.0, layout: "story", s: 0.7910028116213683, x: -792.1715089034677, y: 0.0, w: 1265.6044985941894, h: 844.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "portrait", width: 390.0, height: 844.0, layout: "edition", s: 0.5275, x: -86.42124999999999, y: 0.0, w: 562.8425, h: 844.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "portrait", width: 390.0, height: 844.0, layout: "story", s: 0.5275, x: -86.42124999999999, y: 0.0, w: 562.8425, h: 844.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "wide", width: 390.0, height: 844.0, layout: "edition", s: 0.7083333333333334, x: -371.66666666666674, y: 64.0, w: 1133.3333333333335, h: 425.0, full: false, scene: true, xmin: -70.0, xmax: 70.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "wide", width: 390.0, height: 844.0, layout: "story", s: 1.0316666666666667, x: -630.3333333333334, y: 24.0, w: 1650.6666666666667, h: 619.0, full: false, scene: true, xmin: -70.0, xmax: 70.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "scene", width: 393.0, height: 852.0, layout: "edition", s: 0.7985004686035614, x: -454.4375820056232, y: 0.0, w: 1277.6007497656983, h: 852.0, full: true, scene: true, xmin: -70.0, xmax: 70.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "scene", width: 393.0, height: 852.0, layout: "story", s: 0.7985004686035614, x: -454.4375820056232, y: 0.0, w: 1277.6007497656983, h: 852.0, full: true, scene: true, xmin: -70.0, xmax: 70.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "solo", width: 393.0, height: 852.0, layout: "edition", s: 0.7985004686035614, x: -442.30037488284916, y: 0.0, w: 1277.6007497656983, h: 852.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "solo", width: 393.0, height: 852.0, layout: "story", s: 0.7985004686035614, x: -442.30037488284916, y: 0.0, w: 1277.6007497656983, h: 852.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "group", width: 393.0, height: 852.0, layout: "edition", s: 0.40581068416119964, x: 0.0, y: 64.0, w: 649.2970946579194, h: 433.0, full: false, scene: false, xmin: -22.0, xmax: 0.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "group", width: 393.0, height: 852.0, layout: "story", s: 0.5876288659793815, x: -85.56185567010311, y: 24.0, w: 940.2061855670104, h: 627.0, full: false, scene: false, xmin: -22.0, xmax: 22.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "offcenter", width: 393.0, height: 852.0, layout: "edition", s: 0.7985004686035614, x: -800.0285848172447, y: 0.0, w: 1277.6007497656983, h: 852.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "offcenter", width: 393.0, height: 852.0, layout: "story", s: 0.7985004686035614, x: -800.0285848172447, y: 0.0, w: 1277.6007497656983, h: 852.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "portrait", width: 393.0, height: 852.0, layout: "edition", s: 0.5325, x: -87.58875, y: 0.0, w: 568.1775, h: 852.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "portrait", width: 393.0, height: 852.0, layout: "story", s: 0.5325, x: -87.58875, y: 0.0, w: 568.1775, h: 852.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "wide", width: 393.0, height: 852.0, layout: "edition", s: 0.7216666666666667, x: -380.83333333333337, y: 64.0, w: 1154.6666666666667, h: 433.0, full: false, scene: true, xmin: -70.0, xmax: 70.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "wide", width: 393.0, height: 852.0, layout: "story", s: 1.045, x: -639.5, y: 24.0, w: 1672.0, h: 627.0, full: false, scene: true, xmin: -70.0, xmax: 70.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "scene", width: 430.0, height: 932.0, layout: "edition", s: 0.8734770384254921, x: -497.0584817244611, y: 0.0, w: 1397.5632614807873, h: 932.0, full: true, scene: true, xmin: -70.0, xmax: 70.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "scene", width: 430.0, height: 932.0, layout: "story", s: 0.8734770384254921, x: -497.0584817244611, y: 0.0, w: 1397.5632614807873, h: 932.0, full: true, scene: true, xmin: -70.0, xmax: 70.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "solo", width: 430.0, height: 932.0, layout: "edition", s: 0.8734770384254921, x: -483.78163074039367, y: 0.0, w: 1397.5632614807873, h: 932.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "solo", width: 430.0, height: 932.0, layout: "story", s: 0.8734770384254921, x: -483.78163074039367, y: 0.0, w: 1397.5632614807873, h: 932.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "group", width: 430.0, height: 932.0, layout: "edition", s: 0.48078725398313027, x: -15.777881911902512, y: 64.0, w: 769.2596063730084, h: 513.0, full: false, scene: false, xmin: -22.0, xmax: 15.777881911902512, ymin: -8.0, ymax: 8.0),
        Expected(photo: "group", width: 430.0, height: 932.0, layout: "story", s: 0.662605435801312, x: -103.05060918462976, y: 24.0, w: 1060.1686972820992, h: 707.0, full: false, scene: false, xmin: -22.0, xmax: 22.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "offcenter", width: 430.0, height: 932.0, layout: "edition", s: 0.8734770384254921, x: -875.0993439550141, y: 0.0, w: 1397.5632614807873, h: 932.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "offcenter", width: 430.0, height: 932.0, layout: "story", s: 0.8734770384254921, x: -875.0993439550141, y: 0.0, w: 1397.5632614807873, h: 932.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "portrait", width: 430.0, height: 932.0, layout: "edition", s: 0.5825, x: -95.76375000000002, y: 0.0, w: 621.5275, h: 932.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "portrait", width: 430.0, height: 932.0, layout: "story", s: 0.5825, x: -95.76375000000002, y: 0.0, w: 621.5275, h: 932.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "wide", width: 430.0, height: 932.0, layout: "edition", s: 0.855, x: -469.0, y: 64.0, w: 1368.0, h: 513.0, full: false, scene: true, xmin: -70.0, xmax: 70.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "wide", width: 430.0, height: 932.0, layout: "story", s: 1.1783333333333332, x: -727.6666666666666, y: 24.000000000000114, w: 1885.3333333333333, h: 706.9999999999999, full: false, scene: true, xmin: -70.0, xmax: 70.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "scene", width: 375.0, height: 667.0, layout: "edition", s: 0.6251171508903468, x: -322.0955014058107, y: 0.0, w: 1000.1874414245549, h: 667.0, full: true, scene: true, xmin: -70.0, xmax: 70.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "scene", width: 375.0, height: 667.0, layout: "story", s: 0.6251171508903468, x: -322.0955014058107, y: 0.0, w: 1000.1874414245549, h: 667.0, full: true, scene: true, xmin: -70.0, xmax: 70.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "solo", width: 375.0, height: 667.0, layout: "edition", s: 0.43789624565852575, x: -162.81699652682062, y: 4.967647058823587, w: 700.6339930536412, h: 467.23529411764696, full: false, scene: false, xmin: -22.0, xmax: 22.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "solo", width: 375.0, height: 667.0, layout: "story", s: 0.6251171508903468, x: -312.59372071227745, y: 0.0, w: 1000.1874414245549, h: 667.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "group", width: 375.0, height: 667.0, layout: "edition", s: 0.275390625, x: 0.0, y: 50.963281249999994, w: 440.625, h: 293.841796875, full: false, scene: false, xmin: -22.0, xmax: 0.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "group", width: 375.0, height: 667.0, layout: "story", s: 0.41424554826616683, x: -11.337863167760077, y: 24.0, w: 662.792877225867, h: 442.0, full: false, scene: false, xmin: -22.0, xmax: 11.337863167760077, ymin: -8.0, ymax: 8.0),
        Expected(photo: "offcenter", width: 375.0, height: 667.0, layout: "edition", s: 0.6251171508903468, x: -592.6462043111528, y: 0.0, w: 1000.1874414245549, h: 667.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "offcenter", width: 375.0, height: 667.0, layout: "story", s: 0.6251171508903468, x: -592.6462043111528, y: 0.0, w: 1000.1874414245549, h: 667.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "portrait", width: 375.0, height: 667.0, layout: "edition", s: 0.3514526710402999, x: 0.0, y: -0.19728209934393703, w: 375.0, h: 562.3242736644798, full: false, scene: false, xmin: 0.0, xmax: 0.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "portrait", width: 375.0, height: 667.0, layout: "story", s: 0.416875, x: -34.90281250000001, y: 0.0, w: 444.805625, h: 667.0, full: true, scene: false, xmin: -22.0, xmax: 22.0, ymin: 0.0, ymax: 0.0),
        Expected(photo: "wide", width: 375.0, height: 667.0, layout: "edition", s: 0.41333333333333333, x: -143.16666666666669, y: 64.0, w: 661.3333333333334, h: 248.0, full: false, scene: true, xmin: -70.0, xmax: 70.0, ymin: -8.0, ymax: 8.0),
        Expected(photo: "wide", width: 375.0, height: 667.0, layout: "story", s: 0.7366666666666667, x: -401.83333333333337, y: 24.0, w: 1178.6666666666667, h: 442.0, full: false, scene: true, xmin: -70.0, xmax: 70.0, ymin: -8.0, ymax: 8.0),
    ]

    func testMatchesTheMockup() throws {
        XCTAssertEqual(Self.expected.count, 48)
        for e in Self.expected {
            let photo = try XCTUnwrap(Self.photos[e.photo])
            let screen = ScreenSize(width: e.width, height: e.height)
            let layout: FrameLayout = e.layout == "edition" ? .edition(screen) : .story(screen)
            let f = Framing.frame(photo, on: screen, layout: layout)
            let tag = "\(e.photo) on \(Int(e.width))x\(Int(e.height)), \(e.layout)"
            XCTAssertEqual(f.scale, e.s, accuracy: 1e-9, tag)
            XCTAssertEqual(f.x, e.x, accuracy: 1e-6, tag)
            XCTAssertEqual(f.y, e.y, accuracy: 1e-6, tag)
            XCTAssertEqual(f.width, e.w, accuracy: 1e-6, tag)
            XCTAssertEqual(f.height, e.h, accuracy: 1e-6, tag)
            XCTAssertEqual(f.fillsScreen, e.full, tag)
            XCTAssertEqual(f.isScene, e.scene, tag)
            XCTAssertEqual(f.driftXMin, e.xmin, accuracy: 1e-6, tag)
            XCTAssertEqual(f.driftXMax, e.xmax, accuracy: 1e-6, tag)
            XCTAssertEqual(f.driftYMin, e.ymin, accuracy: 1e-6, tag)
            XCTAssertEqual(f.driftYMax, e.ymax, accuracy: 1e-6, tag)
        }
    }

    /// Round 28: one framing per photo, the more zoomed in of the edition's and the story's.
    func testOneFramingIsTheMoreZoomedIn() {
        for screen in [ScreenSize.mockup, ScreenSize(width: 375, height: 667), ScreenSize(width: 430, height: 932)] {
            for (name, photo) in Self.photos {
                let a = Framing.frame(photo, on: screen, layout: .edition(screen))
                let b = Framing.frame(photo, on: screen, layout: .story(screen))
                XCTAssertEqual(Framing.frame(photo, on: screen).scale, max(a.scale, b.scale), name)
            }
        }
    }

    /// A lone subject's face lands on the screen's center line whenever the photo is wide enough to allow it.
    func testSoloSubjectIsCentered() throws {
        let photo = try XCTUnwrap(Self.photos["solo"])
        let screen = ScreenSize.mockup
        let f = Framing.frame(photo, on: screen)
        XCTAssertEqual(f.x + (photo.mainX ?? 0) * f.width, screen.width / 2, accuracy: 1e-6)
    }

    /// Photos always cover the screen's width.
    func testCoversTheWidth() {
        for screen in [ScreenSize.mockup, ScreenSize(width: 375, height: 667)] {
            for (name, photo) in Self.photos {
                let f = Framing.frame(photo, on: screen)
                XCTAssertLessThanOrEqual(f.x, 1e-9, name)
                XCTAssertGreaterThanOrEqual(f.x + f.width, screen.width - 1e-6, name)
            }
        }
    }
}
