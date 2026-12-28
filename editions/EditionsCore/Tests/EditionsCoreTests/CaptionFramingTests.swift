import XCTest
@testable import EditionsCore

/// The owner's notes on builds 166–170 (Dec. 7, 2026): "Anyone who's named in the caption needs to be shown" (feedback
/// #57, #66, #67, #70); keeping someone whole never pushes the subject off (#57), nor a bystander at a scene's
/// side (#59, #60); people in a scene are all shown (#68); no one's face is cut off by the card (#69). Made-up
/// names, captions and detections.
final class CaptionFramingTests: XCTestCase {
    typealias Face = Detections.Face
    typealias Thing = Detections.Thing
    typealias Named = PhotoAnalysis.Named

    let phone = ScreenSize(width: 420, height: 912)

    // MARK: - Reading the names

    func testTheCaptionsNames() {
        func names(_ caption: String) -> [Named] { PhotoAnalysis.captionNames(caption) }
        XCTAssertEqual(names("Gov.-elect Pat Example greets supporters, including his mother, Sam Example, right, at the "
                             + "airport on December 6, 2026."),
                       [Named("Pat Example"), Named("Sam Example", place: "right")])
        XCTAssertEqual(names("Pat Example is sworn in as governor by Alaska Supreme Court Justice Lee Sample. Example’s "
                             + "partner Robin Doe is at right."),
                       [Named("Pat Example"), Named("Lee Sample"), Named("Robin Doe", place: "right")])
        // Titles, departments and "From left to right" aren't names.
        XCTAssertEqual(names("From left to right, Commissioner of Corrections Pat Example, Commissioner of Family and "
                             + "Community Services Lee Sample and acting Commissioner of Fish and Game Robin Doe talk at the "
                             + "airport in Sitka.").map(\.name),
                       ["Pat Example", "Lee Sample", "Robin Doe"])
        XCTAssertEqual(names("A panel at the Made-Up Policy Symposium included, from left, Pat Example, an aide to U.S. "
                             + "Sen. Lee Sample, Robin Doe and Sam Sample of the Example Youth Fellowship on March 30, 2023.")
                        .map(\.name),
                       ["Pat Example", "Lee Sample", "Robin Doe", "Sam Sample"])
        XCTAssertEqual(names("Jane Doe (left) and John Roe talk in Juneau."),
                       [Named("Jane Doe", place: "left"), Named("John Roe")])
        // A team's possessive, a title before the name, the photographer: one person.
        XCTAssertEqual(names("The Seawolves' Pat Example celebrates a goal at Example Arena in Anchorage on Friday, Dec. 4, "
                             + "2026.").map(\.name), ["Pat Example"])
        XCTAssertEqual(names("Senate Minority Leader Pat Example, D-N.Y., speaks to reporters.").map(\.name), ["Pat Example"])
        XCTAssertEqual(names("This photo provided by Lee Sample shows Pat Example in 1969.").map(\.name), ["Pat Example"])
        // No one: places, organizations and dates.
        XCTAssertEqual(names("Dancers perform during the made-up ceremony."), [])
        XCTAssertEqual(names("A plaque inside the Made-Up Museum at Fort Example honors the fallen."), [])
        XCTAssertEqual(names("Rates have risen among Alaska Natives since the 1970s."), [])

        XCTAssertEqual(PhotoAnalysis.captionOrder("From left to right, Pat Example and Lee Sample talk."), "left")
        XCTAssertEqual(PhotoAnalysis.captionOrder("The panel included, from left, Pat Example and Lee Sample."), "left")
        XCTAssertEqual(PhotoAnalysis.captionOrder("Shown from right: Pat Example and Lee Sample."), "right")
        XCTAssertNil(PhotoAnalysis.captionOrder("Pat Example and Lee Sample talk."))
    }

    // MARK: - Everyone named is shown

    /// The parts of the photo on the screen at every point of its drift.
    private func onScreen(_ f: PhotoFrame, _ x0: Double, _ x1: Double, _ what: String) {
        for d in [f.driftXMin, 0, f.driftXMax] {
            XCTAssertGreaterThanOrEqual(f.x + d + x0 * f.width, -0.5, "\(what), drift \(d)")
            XCTAssertLessThanOrEqual(f.x + d + x1 * f.width, phone.width + 0.5, "\(what), drift \(d)")
        }
    }

    /// #57: the governor-elect, the main face, on the left; his mother, named in the caption, at right, her body
    /// kept whole. The framing went to her and cut him out. Now both are on the screen, and he's the main person.
    func testTheGovernorAndHisMotherAreBothShown() {
        let him = Face(x: 0.35, y: 0.24, w: 0.08, h: 0.12, confidence: 0.82, sharpness: 800)
        let mother = Face(x: 0.78, y: 0.22, w: 0.06, h: 0.09, confidence: 0.82, sharpness: 400)
        let small = Face(x: 0.02, y: 0.2, w: 0.035, h: 0.05, confidence: 0.6, sharpness: 140)
        let behind = Face(x: 0.88, y: 0.15, w: 0.044, h: 0.065, confidence: 0.6, sharpness: 95)
        let bodies = [Thing(x: 0.7, y: 0.16, w: 0.24, h: 0.84), Thing(x: 0, y: 0.16, w: 0.72, h: 0.84)]
        let caption = "Gov.-elect Pat Example greets supporters, including his mother, Sam Example, right, at the airport."
        let photo = Photo(src: "demo:greeting", width: 4000, height: 2662, caption: caption)
        let d = Detections(faces: [him, mother, small, behind], bodies: bodies)
        let p = PhotoAnalysis.analyze(photo, d)
        XCTAssertEqual(p.keepLabel, "the people the caption names")
        XCTAssertEqual(p.mainX!, 0.39, accuracy: 1e-9, "he's still the main person")
        XCTAssertTrue(p.why.contains { $0.hasPrefix("the caption names 2 people (Pat Example, Sam Example)") },
                      p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        onScreen(f, 0.35, 0.43, "his face")
        onScreen(f, 0.78, 0.84, "his mother's face")

        // With no caption, keeping her whole still doesn't push him off the screen.
        var plain = photo
        plain.caption = ""
        let q = PhotoAnalysis.analyze(plain, d)
        XCTAssertEqual(q.keepLabel, "the person")
        onScreen(Framing.frame(q, on: phone), 0.35, 0.43, "his face, with no caption")
    }

    /// #67: the governor sworn in, his partner "at right" in sharper focus. She isn't the caption's subject: he
    /// is the main person, and both are shown.
    func testThePersonAtRightIsntTheSubject() {
        let him = Face(x: 0.43, y: 0.4, w: 0.08, h: 0.12, confidence: 0.83, sharpness: 450)
        let partner = Face(x: 0.72, y: 0.29, w: 0.082, h: 0.123, confidence: 0.81, sharpness: 680)
        let bodies = [Thing(x: 0.003, y: 0.005, w: 0.27, h: 0.99), Thing(x: 0.68, y: 0.26, w: 0.236, h: 0.73)]
        let caption = "Pat Example is sworn in as governor by Justice Lee Sample. Example’s partner Robin Doe is at right."
        let p = PhotoAnalysis.analyze(Photo(src: "demo:oath", width: 4000, height: 2666, caption: caption),
                                      Detections(faces: [him, partner], bodies: bodies))
        XCTAssertEqual(p.mainX!, 0.47, accuracy: 1e-9)
        XCTAssertTrue(p.why.contains { $0.hasPrefix("the caption puts another person it names at right") },
                      p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        onScreen(f, 0.43, 0.51, "his face")
        onScreen(f, 0.72, 0.802, "her face")
        XCTAssertLessThan(f.scale, 0.3, "zoomed out from the story's 75% to show them both")
    }

    /// #70: a panel "from left"; the first-named, on the left, a little blurred next to the sharpest face. She's
    /// the main person, and all three are shown.
    func testAPanelFromLeftShowsTheFirstNamed() {
        let left = Face(x: 0.15, y: 0.14, w: 0.12, h: 0.18, confidence: 0.85, sharpness: 280)
        let middle = Face(x: 0.38, y: 0.17, w: 0.115, h: 0.17, confidence: 0.82, sharpness: 1130)
        let right = Face(x: 0.62, y: 0.12, w: 0.107, h: 0.16, confidence: 0.78, sharpness: 170)
        let bodies = [Thing(x: -0.003, y: 0.067, w: 0.373, h: 0.746), Thing(x: 0.417, y: 0.008, w: 0.42, h: 0.9),
                      Thing(x: 0.296, y: 0.102, w: 0.308, h: 0.72)]
        let caption = "A panel included, from left, Pat Example, an aide to U.S. Sen. Lee Sample, Robin Doe and Sam Sample "
            + "of a made-up fellowship, on March 30, 2023."
        let photo = Photo(src: "demo:panel", width: 4000, height: 2666, caption: caption)
        let d = Detections(faces: [left, middle, right], bodies: bodies)
        let p = PhotoAnalysis.analyze(photo, d)
        XCTAssertFalse(p.solo)
        XCTAssertEqual(p.mainX!, 0.21, accuracy: 1e-9)
        XCTAssertTrue(p.why.contains { $0.hasPrefix("the caption names its people from the left") }, p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        onScreen(f, 0.15, 0.27, "the first-named")
        onScreen(f, 0.38, 0.495, "the middle face")
        onScreen(f, 0.62, 0.727, "the right face")
        // Before, the blurred faces were left out, and the first-named was cut.
        var plain = photo
        plain.caption = ""
        let before = Framing.frame(PhotoAnalysis.analyze(plain, d), on: phone)
        XCTAssertLessThan(before.x + 0.15 * before.width, 0, "the first-named was cut")
    }

    // MARK: - Scenes

    /// A made-up eye map, `n` by `n`: a soft spot at each (x, y) of the given width, height and strength.
    private func eyeMap(_ spots: [(x: Double, y: Double, w: Double, h: Double, v: Double)], n: Int = 34) -> [Double] {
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

    /// #59 and #60: a crowd greeting someone, where the eye goes in the middle and right; a bystander at the left
    /// edge, outside it. The bystander isn't kept whole (that pulled the framing off the crowd); the people in
    /// focus and where the eye goes are all shown, zoomed out.
    func testABystanderDoesntPullTheSceneAndThePeopleAreShown() {
        let map = eyeMap([(0.5, 0.4, 0.12, 0.12, 0.8), (0.75, 0.5, 0.1, 0.1, 0.6), (0.35, 0.25, 0.08, 0.08, 0.5)])
        let faces = [Face(x: 0.515, y: 0.376, w: 0.067, h: 0.1, confidence: 0.78, sharpness: 570),
                     Face(x: 0.749, y: 0.6, w: 0.086, h: 0.13, confidence: 0.74, sharpness: 690),
                     Face(x: 0.753, y: 0.4, w: 0.071, h: 0.106, confidence: 0.73, sharpness: 600),
                     Face(x: 0.312, y: 0.156, w: 0.082, h: 0.123, confidence: 0.72, sharpness: 550),
                     Face(x: 0.073, y: 0.285, w: 0.039, h: 0.059, confidence: 0.63, sharpness: 105),
                     Face(x: 0.358, y: 0.26, w: 0.046, h: 0.069, confidence: 0.61, sharpness: 137)]
        let bystander = Thing(x: 0.038, y: 0.252, w: 0.147, h: 0.565)
        let photo = Photo(src: "demo:greeted", width: 4000, height: 2667, caption: "Pat Example is greeted in a made-up village.")
        let p = PhotoAnalysis.analyze(photo, Detections(faces: faces, saliency: map, columns: 34, rows: 34,
                                                        bodies: [bystander, Thing(x: 0.119, y: 0.12, w: 0.058, h: 0.234)]))
        XCTAssertEqual(p.kind, .scene)
        XCTAssertTrue(p.why.contains { $0.contains("a bystander, not kept whole") }, p.why.joined(separator: " | "))
        XCTAssertEqual(p.keepLabel, "the people in the scene")
        let f = Framing.frame(p, on: phone)
        // Everyone in focus; not the bystander's small face.
        for face in [faces[0], faces[1], faces[2], faces[3], faces[5]] {
            onScreen(f, face.x, face.x + face.w, "a face at x \(face.x)")
        }
        let cover: Double = max(phone.width / 4000, phone.height / 2667)
        XCTAssertLessThan(f.scale / cover, 0.5, "zoomed out (the owner's framing: 39%)")
    }

    /// #68: dancers, six faces of much the same size, a crowd framed as a scene. They're the subject, not an
    /// object that stands out among them, and all of them are shown.
    func testDancersAreAllShown() {
        let xs: [Double] = [0.074, 0.172, 0.262, 0.469, 0.699, 0.712]
        let faces: [Face] = xs.enumerated().map { i, x in
            Face(x: x, y: 0.25 + Double(i % 2) * 0.05, w: 0.04 + Double(i % 3) * 0.005, h: 0.065, confidence: 0.7,
                 sharpness: 250 + Double(i) * 20)
        }
        let map = eyeMap([(0.45, 0.35, 0.15, 0.15, 0.8)])
        let drum = Thing(x: 0.39, y: 0.4, w: 0.14, h: 0.2, confidence: 0.8)
        let p = PhotoAnalysis.analyze(Photo(src: "demo:dancers", width: 4000, height: 2666, caption: "Dancers perform."),
                                      Detections(faces: faces, saliency: map, columns: 34, rows: 34, objects: [drum]))
        XCTAssertEqual(p.kind, .scene)
        XCTAssertEqual(p.keepLabel, "the people in the scene")
        XCTAssertFalse(p.why.contains { $0.contains("an object stands out") }, p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        for face in faces { onScreen(f, face.x, face.x + face.w, "a dancer at x \(face.x)") }
    }

    /// #130: a row of people at a table, in the middle of a wide room, small faces in focus; where the eye goes
    /// is around them, and was widened to 70% of the photo (the scene's breadth), which kept the empty seats
    /// at the side on the screen and zoomed the photo out to 43%; the owner zoomed in to 62%, the people across
    /// the window. Now where the eye goes counts as found, and the photo is framed on the people.
    func testPeopleInAWideRoomAreFramedOnThem() {
        let faces = [Face(x: 0.26, y: 0.44, w: 0.038, h: 0.05, confidence: 0.66, sharpness: 190),
                     Face(x: 0.41, y: 0.44, w: 0.031, h: 0.04, confidence: 0.61, sharpness: 580),
                     Face(x: 0.53, y: 0.43, w: 0.028, h: 0.04, confidence: 0.6, sharpness: 230)]
        let map = eyeMap([(0.42, 0.45, 0.1, 0.07, 0.8), (0.3, 0.5, 0.07, 0.07, 0.6), (0.58, 0.42, 0.06, 0.05, 0.5)])
        let photo = Photo(src: "demo:board", width: 4000, height: 3000,
                          caption: "Made-up finalists answer questions at a made-up meeting.")
        let p = PhotoAnalysis.analyze(photo, Detections(faces: faces, saliency: map, columns: 34, rows: 34))
        XCTAssertEqual(p.kind, .scene)
        XCTAssertEqual(p.keepLabel, "the people in the scene")
        XCTAssertTrue(p.why.contains { $0.contains("widened to keep the scene's breadth") }, p.why.joined(separator: " | "))
        XCTAssertLessThan(p.keep[2] - p.keep[0], 0.6, "where the eye goes as found, not the scene's breadth")
        let f = Framing.frame(p, on: phone)
        for face in faces { onScreen(f, face.x - 0.7 * face.w, face.x + 1.7 * face.w, "a face at x \(face.x)") }
        let cover: Double = max(phone.width / 4000, phone.height / 3000)
        XCTAssertGreaterThan(f.scale / cover, 0.55, "framed on the people (the owner's framing: 62%)")
        XCTAssertLessThan(f.scale / cover, 0.8)
        XCTAssertGreaterThan(-f.x / f.width, 0.12, "the empty side of the room cut")
    }

    /// #131: a party, people around a table; the caption is about them (the visitors) and names no
    /// one, and the one face found was at the side. It was framed as that person's photo, centered on her face
    /// at 85%; the owner framed the table and the people around it (48%). Now it's a scene.
    func testACaptionAboutPeopleWithOneFaceFoundIsAScene() {
        let face = Face(x: 0.15, y: 0.39, w: 0.06, h: 0.09, confidence: 0.64, sharpness: 104)
        let reaching = Thing(x: 0.15, y: 0.46, w: 0.48, h: 0.5, confidence: 0.57)
        let map = eyeMap([(0.5, 0.45, 0.15, 0.12, 0.8), (0.35, 0.6, 0.1, 0.1, 0.6), (0.7, 0.4, 0.08, 0.08, 0.5)])
        let found = Detections(faces: [face], saliency: map, columns: 34, rows: 34, bodies: [reaching])
        let party = Photo(src: "demo:party", width: 6000, height: 4000,
                          caption: "Visitors gather around a made-up table at a made-up open house.")
        let p = PhotoAnalysis.analyze(party, found)
        XCTAssertEqual(p.kind, .scene)
        XCTAssertTrue(p.why.contains { $0.hasPrefix("the caption is about people (\"Visitors\")") }, p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        let cover: Double = max(phone.width / 6000, phone.height / 4000)
        XCTAssertLessThan(f.scale / cover, 0.75, "zoomed out for the scene (the owner's framing: 48%)")
        let middle: Double = (phone.width / 2 - f.x) / f.width
        XCTAssertGreaterThan(middle, 0.3, "toward the table, not centered on the face at the side")
        onScreen(f, 0.15, 0.63, "the person reaching across the table")
        // Naming someone, or about one person, it's still that person's photo.
        for caption in ["Pat Example gathers around a made-up table.", "A visitor gathers around a made-up table."] {
            let q = PhotoAnalysis.analyze(Photo(src: "demo:party", width: 6000, height: 4000, caption: caption), found)
            XCTAssertEqual(q.kind, .subject, caption)
        }
        XCTAssertEqual(PhotoAnalysis.captionCrowd("Hundreds of fans cheer."), "fans")
        XCTAssertNil(PhotoAnalysis.captionCrowd("Pat Example greets fans."))
    }

    /// #141: a scene with no one found (the people in hoods), an object at its side standing out; the caption
    /// is about the people. It was framed on the object, at the side; the owner moved it to the middle of the
    /// scene, where the eye goes. Now nothing that stands out is the focus when the caption is about people and
    /// none were found (made-up numbers).
    func testACaptionAboutPeopleNoneFoundIsntFramedOnAnObject() {
        let side = Thing(x: 0.64, y: 0.4, w: 0.24, h: 0.2, confidence: 0.4)
        let crate = Thing(x: 0.2, y: 0.5, w: 0.12, h: 0.14, confidence: 0.35)
        let map = eyeMap([(0.5, 0.45, 0.3, 0.2, 0.6), (0.3, 0.6, 0.1, 0.1, 0.5), (0.72, 0.5, 0.1, 0.1, 0.5)])
        let found = Detections(saliency: map, columns: 34, rows: 34, objects: [side, crate])
        let dock = Photo(src: "demo:dock", width: 4000, height: 3000,
                         caption: "Cannery workers unload a made-up catch at a made-up dock.")
        let p = PhotoAnalysis.analyze(dock, found)
        XCTAssertEqual(p.kind, .scene)
        XCTAssertTrue(p.why.contains { $0.hasPrefix("no people found, but the caption is about workers") },
                      p.why.joined(separator: " | "))
        XCTAssertNotEqual(p.keepLabel, "the main object")
        let f = Framing.frame(p, on: phone)
        let middle: Double = (phone.width / 2 - f.x) / f.width
        XCTAssertEqual(middle, (p.region.x0 + p.region.x1) / 2, accuracy: 0.03, "the middle of where the eye goes")
        // About the object, or about no one, it's still framed on the object.
        for caption in ["A made-up crane stands at a made-up dock.", ""] {
            var q = dock
            q.caption = caption
            let r = PhotoAnalysis.analyze(q, found)
            XCTAssertEqual(r.keepLabel, "the main object", caption)
        }
        XCTAssertEqual(PhotoAnalysis.captionCrowd("Fish plant workers sort a made-up catch."), "workers")
        XCTAssertNil(PhotoAnalysis.captionCrowd("A made-up crane lifts nets for workers."))
    }

    /// #149: travelers in a long line along one side of an airport hall, a big sign on the other; the caption is
    /// about the travelers. No face was found in the photo at 1024 pixels, so it was framed on where the eye goes,
    /// the middle; the owner moved to the line (x 0.81). The phone now looks for faces in the photo's parts when
    /// the caption is about people, and a crowd of faces is what the photo is framed on (made-up numbers).
    func testACrowdTheCaptionIsAboutIsWhatThePhotoIsFramedOn() {
        var faces: [Face] = []
        for i in 0..<14 {
            let x: Double = 0.6 + Double(i % 7) * 0.05, y: Double = 0.25 + Double(i / 7) * 0.2
            faces.append(Face(x: x, y: y, w: 0.018, h: 0.027, confidence: 0.8, sharpness: 40))
        }
        let map = eyeMap([(0.35, 0.4, 0.25, 0.2, 0.7), (0.75, 0.45, 0.1, 0.1, 0.3)])
        let found = Detections(faces: faces, saliency: map, columns: 34, rows: 34)
        let hall = Photo(src: "demo:hall", width: 6000, height: 4000,
                         caption: "Travelers wait in long made-up lines at a made-up airport.")
        let p = PhotoAnalysis.analyze(hall, found)
        XCTAssertEqual(p.kind, .scene)
        XCTAssertTrue(p.why.contains { $0.hasPrefix("the caption is about travelers and 14 faces are found, a crowd") },
                      p.why.joined(separator: " | "))
        XCTAssertEqual(p.anchorX ?? 0, 0.76, accuracy: 0.03)
        let f = Framing.frame(p, on: phone, layout: .story(phone))
        let middle: Double = (phone.width / 2 - f.x) / f.width
        XCTAssertGreaterThan(middle, 0.7, "on the line, not the middle of the hall")
        // Captioned about something else, or with too few faces, it's framed on where the eye goes, as before.
        var sign = hall
        sign.caption = "A made-up sign welcomes visitors' bags at a made-up airport."
        XCTAssertFalse(PhotoAnalysis.analyze(sign, found).why.contains { $0.contains("a crowd: framed on them") })
        let few = PhotoAnalysis.analyze(hall, Detections(faces: Array(faces.prefix(3)), saliency: map, columns: 34, rows: 34))
        XCTAssertFalse(few.why.contains { $0.contains("a crowd: framed on them") })
    }

    /// #132: a photo of a computer monitor, big type on its screen. The large type made it a cover or poster,
    /// shown whole on black at 31%; the owner framed it at 52% on the words. The caption says it's on a monitor
    /// in a photo: framed as a photo, the lettering kept on the screen.
    func testAPhotoOfAScreenIsntAPoster() {
        let words = [Thing(x: 0.40, y: 0.29, w: 0.58, h: 0.34), Thing(x: 0.45, y: 0.54, w: 0.32, h: 0.2),
                     Thing(x: 0.51, y: 0.02, w: 0.22, h: 0.06)]
        let monitor = Thing(x: 0.18, y: 0.1, w: 0.74, h: 0.82, confidence: 0.79)
        let map = eyeMap([(0.62, 0.42, 0.15, 0.12, 0.8), (0.2, 0.4, 0.08, 0.1, 0.5)])
        let found = Detections(saliency: map, columns: 34, rows: 34, objects: [monitor], text: words, lines: words)
        let caption = "A made-up greeting is seen on a computer monitor in this photo."
        let p = PhotoAnalysis.analyze(Photo(src: "demo:monitor", width: 2910, height: 1939, caption: caption), found)
        XCTAssertFalse(p.whole, p.why.joined(separator: " | "))
        XCTAssertTrue(p.why.contains { $0.contains("a photo of a screen") }, p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        let cover: Double = max(phone.width / 2910, phone.height / 1939)
        XCTAssertGreaterThan(f.scale / cover, 0.4, "framed as a photo (the owner's framing: 52%)")
        XCTAssertGreaterThan((phone.width / 2 - f.x) / f.width, 0.5, "toward the words")
        // Without the caption's word, large type is still a cover, shown whole (feedback #17).
        let cover17 = PhotoAnalysis.analyze(Photo(src: "demo:monitor", width: 2910, height: 1939,
                                                  caption: "The cover of a made-up book."), found)
        XCTAssertTrue(cover17.whole)
    }

    /// #176: a sign outside an office, its big letters across the photo, was taken for a poster, shown whole on black.
    /// The caption says it's a sign, or gives the day it was taken: a photo, with blurred edges (made-up numbers). A
    /// cover, a poster and a chart are still whole.
    func testAnOutdoorSignIsntAPosterOrAChart() {
        let words = [Thing(x: 0.07, y: 0.5, w: 0.86, h: 0.3), Thing(x: 0.05, y: 0.75, w: 0.88, h: 0.22)]
        let board = Thing(x: 0.04, y: 0.12, w: 0.69, h: 0.7, confidence: 0.73)
        let map = eyeMap([(0.4, 0.55, 0.3, 0.25, 0.7)])
        func analyzed(_ caption: String, _ text: [Thing]) -> Photo {
            PhotoAnalysis.analyze(Photo(src: "demo:sign", width: 2700, height: 1800, caption: caption),
                                  Detections(saliency: map, columns: 34, rows: 34, objects: [board], text: text, lines: text))
        }
        for caption in ["A sign for a made-up agency is displayed outside its offices.",
                        "The made-up agency’s headquarters, March 3, 2021."] {
            let p = analyzed(caption, words)
            XCTAssertFalse(p.whole, p.why.joined(separator: " | "))
            let pad = PadLayout(screen: ScreenSize(width: 1376, height: 1032))
            let f = PadFraming.frame(p, box: pad.screen, open: pad.editionOpen)
            XCTAssertFalse(f.whole, "blurred edges, not on black")
            XCTAssertGreaterThanOrEqual(f.width, pad.deckLeft - 0.5, "across the open part")
            XCTAssertFalse(Framing.frame(p, on: phone).whole)
        }
        for caption in ["The cover of a made-up book.", "A made-up book.", "A poster for a sign shop, March 3, 2021.", ""] {
            XCTAssertTrue(analyzed(caption, words).whole, caption)
        }
        // Small type all over: a chart, unless it's of signs.
        let labels = [Thing(x: 0.1, y: 0.1, w: 0.2, h: 0.03), Thing(x: 0.7, y: 0.1, w: 0.2, h: 0.03),
                      Thing(x: 0.1, y: 0.8, w: 0.2, h: 0.03), Thing(x: 0.7, y: 0.8, w: 0.2, h: 0.03)]
        XCTAssertTrue(analyzed("Made-up spending shows signs of recovery.", labels).whole)
        XCTAssertFalse(analyzed("Made-up signs along the highway.", labels).whole)

        XCTAssertEqual(PhotoAnalysis.captionSign("The large neon sign at a made-up diner."), "The large neon sign")
        XCTAssertEqual(PhotoAnalysis.captionSign("Signs point to a made-up trail."), "Signs")
        XCTAssertNotNil(PhotoAnalysis.captionSign("A billboard near town."))
        for other in ["The governor signs a bill.", "Players sign autographs.", "She signs on to the plan.", "A class in sign language.",
                      "The sign language class.", "Signs of spring.", "The city’s design plan."] {
            XCTAssertNil(PhotoAnalysis.captionSign(other), other)
        }
    }

    /// #54 (the owner liked it): a player celebrating, the only face a fan's, badly blurred. Not people in a
    /// scene: framed as before, from above the window to below the card.
    func testASceneWithOneBlurredFaceIsFramedAsBefore() {
        let map = eyeMap([(0.58, 0.45, 0.12, 0.15, 0.8)])
        let fan = Face(x: 0.3, y: 0.3, w: 0.03, h: 0.045, sharpness: 40)
        let p = PhotoAnalysis.analyze(Photo(src: "demo:goal", width: 5871, height: 3914, caption: "Pat Example celebrates a goal."),
                                      Detections(faces: [fan], saliency: map, columns: 34, rows: 34))
        XCTAssertEqual(p.keep, [])
        let f = Framing.frame(p, on: phone)
        let story = FrameLayout.story(phone)
        let span: Double = (story.cardTop + story.cardHeight / 2 + 45) - (story.windowTop - 20)
        XCTAssertEqual(f.scale, span / 3914, accuracy: 1e-9)
    }

    // MARK: - Owner's framings on builds 199–207 (feedback #103–#105)

    /// #103: eight people standing in a row for a picture, a landscape around them where the eye also goes.
    /// Before, six or more made a crowd, and the framing kept the people and where the eye goes, zoomed out to
    /// about a third of the fill size; the owner framed edge to edge on the group. Now they're a group standing
    /// together, kept whole, and the photo is framed on them.
    func testAGroupStandingTogetherIsFramedOnThem() {
        let bodies: [Thing] = (0..<8).map { i in
            Thing(x: 0.16 + Double(i) * 0.061, y: 0.54 + Double(i % 3) * 0.03, w: 0.075, h: 0.37 + Double(i % 4) * 0.02,
                  confidence: 0.7)
        }
        let faces = [Face(x: 0.30, y: 0.58, w: 0.025, h: 0.04, confidence: 0.7, sharpness: 300),
                     Face(x: 0.47, y: 0.57, w: 0.024, h: 0.04, confidence: 0.7, sharpness: 280)]
        let map = eyeMap([(0.25, 0.35, 0.12, 0.1, 0.7), (0.45, 0.65, 0.15, 0.12, 0.8)])
        let photo = Photo(src: "demo:riders", width: 3000, height: 2000, caption: "Made-up riders pause on a made-up ride.")
        let p = PhotoAnalysis.analyze(photo, Detections(faces: faces, saliency: map, columns: 34, rows: 34, bodies: bodies))
        XCTAssertEqual(p.kind, .scene)
        XCTAssertTrue(p.why.contains { $0.contains("a group standing together") }, p.why.joined(separator: " | "))
        XCTAssertLessThan(p.keep[2] - p.keep[0], 0.56, "the group, not where the eye goes too")
        let f = Framing.frame(p, on: phone)
        for b in bodies { onScreen(f, b.x, b.x + b.w, "a rider at x \(b.x)") }
        let cover: Double = max(phone.width / 3000, phone.height / 2000)
        XCTAssertGreaterThan(f.scale / cover, 0.5, "framed on the group (the owner's framing: 58%)")
        // People at many depths, of many heights, are still a crowd.
        let heights: [Double] = [0.30, 0.5, 0.36, 0.45, 0.32, 0.48, 0.4, 0.34]
        let crowd: [Thing] = heights.enumerated().map { i, h in
            Thing(x: 0.12 + Double(i) * 0.07, y: 0.3 + Double(i % 2) * 0.2, w: 0.06, h: h)
        }
        let c = PhotoAnalysis.analyze(photo, Detections(faces: faces, saliency: map, columns: 34, rows: 34, bodies: crowd))
        XCTAssertTrue(c.why.contains { $0.contains("a crowd") }, c.why.joined(separator: " | "))
    }

    /// #104: no one found; the object that stood out most ran off the photo's corner (a stick's shaft), and the
    /// framing went to it, away from the blade and the puck the caption is about. One wholly inside the photo
    /// is the focus now.
    func testAnObjectThePhotosEdgeCutsIsntTheFocus() {
        let shaft = Thing(x: 0.52, y: 0.01, w: 0.47, h: 0.42, confidence: 0.6)
        let blade = Thing(x: 0.12, y: 0.43, w: 0.36, h: 0.2, confidence: 0.5)
        let photo = Photo(src: "demo:puck", width: 1300, height: 960, caption: "A made-up player handles the puck.")
        let p = PhotoAnalysis.analyze(photo, Detections(objects: [shaft, blade]))
        XCTAssertEqual(p.anchorX!, 0.30, accuracy: 1e-9)
        let f = Framing.frame(p, on: phone)
        onScreen(f, 0.12, 0.48, "the blade and the puck")
        // On its own, the shaft is still the focus.
        XCTAssertEqual(PhotoAnalysis.analyze(photo, Detections(objects: [shaft])).anchorX!, 0.755, accuracy: 1e-9)
    }

    /// #105 (and #76, #61): no one in it, and something big stands out, a building across most of the photo. It
    /// was framed at 75% of the fill size, less than half the photo's width on the screen; the owner zoomed out
    /// to show the building. Now it's kept on the screen, up to 80% of the photo's width, centered on it.
    func testSomethingBigThatStandsOutIsShown() {
        let photo = Photo(src: "demo:building", width: 1600, height: 1200, caption: "A made-up office building is seen on Thursday.")
        let cover: Double = max(phone.width / 1600, phone.height / 1200)
        let building = Thing(x: 0.01, y: 0.07, w: 0.96, h: 0.76, confidence: 0.8)
        let p = PhotoAnalysis.analyze(photo, Detections(objects: [building]))
        XCTAssertEqual(p.keepLabel, "what stands out")
        let f = Framing.frame(p, on: phone)
        onScreen(f, 0.09, 0.89, "80% of the photo's width")
        XCTAssertLessThan(f.scale / cover, 0.5, "zoomed out (the owner's framing: 44%)")
        // A smaller one: all of it, centered on it.
        let smaller = Thing(x: 0.15, y: 0.1, w: 0.68, h: 0.6, confidence: 0.75)
        let g = Framing.frame(PhotoAnalysis.analyze(photo, Detections(objects: [smaller])), on: phone)
        onScreen(g, 0.15, 0.83, "the building")
        XCTAssertEqual(g.x + 0.49 * g.width, phone.width / 2, accuracy: 2)
        // As big as the photo itself, it says nothing about where to look: framed as before, from above the
        // window to below the card.
        let page = Thing(x: 0.02, y: 0.03, w: 0.95, h: 0.93, confidence: 0.9)
        let q = PhotoAnalysis.analyze(photo, Detections(objects: [page]))
        XCTAssertEqual(q.keep, [])
        let story = FrameLayout.story(phone)
        let span: Double = (story.cardTop + story.cardHeight / 2 + 45) - (story.windowTop - 20)
        XCTAssertEqual(Framing.frame(q, on: phone).scale, span / 1200, accuracy: 1e-9)
    }

    /// #147: no one in it, nothing the phone knows as an animal (it finds cats and dogs), and something big
    /// stands out from edge to edge: a fish, the caption says. Kept to 80% of the photo's width like a building,
    /// its ends were cut; the owner zoomed out from 15% of the fill size to 12% to see all of it. An animal the
    /// caption names is kept whole (made-up numbers).
    func testAnAnimalTheCaptionNamesIsKeptWhole() {
        let photo = Photo(src: "demo:fish", width: 2400, height: 800, caption: "A made-up burbot is seen in this undated photo.")
        let fish = Thing(x: 0.02, y: 0.2, w: 0.97, h: 0.55, confidence: 0.8)
        let p = PhotoAnalysis.analyze(photo, Detections(objects: [fish]))
        XCTAssertEqual(p.keepLabel, "the burbot", p.why.joined(separator: " | "))
        let f = Framing.frame(p, on: phone)
        onScreen(f, 0.02, 0.99, "the whole fish")
        // Named as a building, it's still kept to 80% of the photo's width.
        var building = photo
        building.caption = "A made-up warehouse is seen in this undated photo."
        let q = PhotoAnalysis.analyze(building, Detections(objects: [fish]))
        XCTAssertEqual(q.keepLabel, "what stands out")
        XCTAssertGreaterThan(Framing.frame(q, on: phone).scale, f.scale * 1.1)
        // Animals in lowercase, or starting the caption; names aren't animals.
        XCTAssertEqual(PhotoAnalysis.captionAnimal("Salmon swim up a made-up creek."), "salmon")
        XCTAssertEqual(PhotoAnalysis.captionAnimal("A cow moose and her calf cross a made-up road."), "moose")
        XCTAssertEqual(PhotoAnalysis.captionAnimal("King salmon return to a made-up river."), "king salmon")
        XCTAssertNil(PhotoAnalysis.captionAnimal("Moose Pass residents meet on Thursday."))
        XCTAssertNil(PhotoAnalysis.captionAnimal("A made-up office building in Eagle River."))
        XCTAssertNil(PhotoAnalysis.captionAnimal("Fishermen mend nets on a made-up dock."))
        XCTAssertNil(PhotoAnalysis.captionAnimal("A made-up crane stands at a made-up dock."))
    }

    // MARK: - Charts

    /// #63: a chart whose caption doesn't say it's one; the text finder found only three bits of lettering, the
    /// text reader the labels along its axis and its key. Shown whole.
    func testAChartsAxisLabelsMakeItAChart() {
        let found = [Thing(x: 0.02, y: 0.31, w: 0.05, h: 0.05), Thing(x: 0.04, y: 0.59, w: 0.03, h: 0.03),
                     Thing(x: 0.5, y: 0.92, w: 0.07, h: 0.03)]
        let years: [Thing] = (0..<5).map { Thing(x: 0.13 + Double($0) * 0.18, y: 0.91, w: 0.08, h: 0.04) }
        let key = [Thing(x: 0.71, y: 0.74, w: 0.13, h: 0.04), Thing(x: 0.87, y: 0.74, w: 0.11, h: 0.04)]
        let title = Thing(x: 0.03, y: 0.04, w: 0.03, h: 0.05)
        let caption = "Rates of made-up diagnoses have risen since the 1970s."
        let p = PhotoAnalysis.analyze(Photo(src: "demo:chart", width: 797, height: 330, caption: caption),
                                      Detections(text: found, lines: years + key + [title]))
        XCTAssertTrue(p.whole, p.why.joined(separator: " | "))
        // The text finder's three bits alone don't make a chart.
        XCTAssertFalse(PhotoAnalysis.analyze(Photo(src: "demo:chart", width: 797, height: 330, caption: caption),
                                             Detections(text: found)).whole)
    }

    /// #155, #162: signs all over a news photo aren't a map's labels (made-up numbers). With a person in it, or
    /// something big standing out, and a caption that says the day or is about a crowd, it's framed as a photo;
    /// without either, text all over it is still a chart.
    func testSignsInANewsPhotoDontMakeItAChart() {
        let signs = [Thing(x: 0.02, y: 0.2, w: 0.06, h: 0.03), Thing(x: 0.45, y: 0.2, w: 0.15, h: 0.04),
                     Thing(x: 0.7, y: 0.25, w: 0.06, h: 0.03), Thing(x: 0.45, y: 0.45, w: 0.08, h: 0.02),
                     Thing(x: 0.03, y: 0.4, w: 0.04, h: 0.02)]
        func whole(_ caption: String, bodies: [Thing] = [], objects: [Thing] = []) -> Bool {
            PhotoAnalysis.analyze(Photo(src: "demo:signs", width: 3000, height: 2000, caption: caption),
                                  Detections(bodies: bodies, objects: objects, text: signs)).whole
        }
        let person = Thing(x: 0, y: 0, w: 0.35, h: 0.85)
        let big = Thing(x: 0.05, y: 0.1, w: 0.8, h: 0.7, confidence: 0.75)
        XCTAssertFalse(whole("A shopper walks through a made-up market on Tuesday.", bodies: [person]))
        XCTAssertFalse(whole("Visitors pass the made-up market.", objects: [big]))
        XCTAssertTrue(whole("Sales by hour at a made-up market.", objects: [big]))
        XCTAssertTrue(whole("Sales at a made-up market on Tuesday."))
    }

    /// #172: a downtown street full of signs, no person or big object found in it, was shown whole and small on
    /// black, as a chart. The caption gives the full date it was taken, as news photos' do: it's a photo, and all of
    /// where the eye goes is on the screen (made-up numbers; the owner zoomed to 42%).
    func testAStreetFullOfSignsIsAPhotoOfTheWholeScene() throws {
        let signs = [Thing(x: 0.3, y: 0.15, w: 0.3, h: 0.06), Thing(x: 0.62, y: 0.3, w: 0.08, h: 0.03),
                     Thing(x: 0.35, y: 0.55, w: 0.1, h: 0.05), Thing(x: 0.75, y: 0.7, w: 0.05, h: 0.03),
                     Thing(x: 0.4, y: 0.62, w: 0.05, h: 0.03)]
        let flag = Thing(x: 0.4, y: 0.05, w: 0.15, h: 0.12, confidence: 0.35)
        let map = eyeMap([(0.4, 0.3, 0.2, 0.2, 0.7)])
        func analyzed(_ caption: String) -> Photo {
            PhotoAnalysis.analyze(Photo(src: "demo:street", width: 6000, height: 4000, caption: caption),
                                  Detections(saliency: map, columns: 34, rows: 34, objects: [flag], text: signs,
                                             lines: signs))
        }
        let p = analyzed("A person crosses the street, Sunday, June 7, 2026, in a made-up downtown.")
        XCTAssertFalse(p.whole)
        XCTAssertFalse(p.fill)
        XCTAssertEqual(p.keepLabel, Photo.eyeScene)
        XCTAssertFalse(p.keepsLiving)
        XCTAssertTrue(p.why.contains { $0.contains("gives the day it was taken (Sunday, June 7, 2026)") }, p.why.joined(separator: " | "))
        let k = try XCTUnwrap(p.keepBox)
        let f = Framing.frame(p, on: phone)
        XCTAssertFalse(f.whole, "blurred edges, not on black")
        XCTAssertGreaterThan(f.width, phone.width)
        XCTAssertGreaterThanOrEqual(f.x + k.x0 * f.width, -0.5)
        XCTAssertLessThanOrEqual(f.x + k.x1 * f.width, phone.width + 0.5)
        let cover: Double = max(phone.width / p.width, phone.height / p.height)
        XCTAssertEqual(f.scale / cover, 0.42, accuracy: 0.05)
        // No full date: what it was, a chart or a display of brochures (#62, which the owner praised).
        XCTAssertTrue(analyzed("Made-up brochures displayed on Oct. 22, 2026, at a convention.").whole)
        XCTAssertTrue(analyzed("Trips by hour downtown.").whole)
        XCTAssertNil(PhotoAnalysis.captionDateline("Sales on Tuesday."))
        XCTAssertEqual(PhotoAnalysis.captionDateline("Runners, Saturday, September 5, 2026, in town."), "Saturday, September 5, 2026")
        XCTAssertEqual(PhotoAnalysis.captionDateline("Thursday, March 19, 2026."), "Thursday, March 19, 2026")
    }

    // MARK: - Faces above the card

    /// #69: a close-up, a big face low in a tall photo. With room above her head, her chin went under the
    /// edition's card. Now the photo is a little smaller: her head and chin fit above the card, with room (on the
    /// edition, as much as leaves her face in the middle there, #177).
    func testNoChinUnderTheCard() throws {
        let face = Face(x: 0.2, y: 0.18, w: 0.6, h: 0.47, sharpness: 1000)
        let body = Thing(x: 0.02, y: 0.02, w: 0.96, h: 0.98)
        let p = PhotoAnalysis.analyze(Photo(src: "demo:portrait", width: 1300, height: 1600,
                                            caption: "Pat Example was appointed on Monday."),
                                      Detections(faces: [face], bodies: [body]))
        XCTAssertEqual(try XCTUnwrap(p.chin), 0.65, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(p.headTop), 0.02, accuracy: 1e-9)
        let edition = FrameLayout.edition(phone)
        let line: Double = Framing.headroom * phone.height
        let f = Framing.frame(p, on: phone)
        XCTAssertLessThanOrEqual(f.y + 0.65 * f.height, edition.cardTop - 14 + 0.5, "her chin is above the card")
        XCTAssertGreaterThanOrEqual(f.y + 0.02 * f.height, 40, "with room above her head")
        XCTAssertGreaterThanOrEqual(f.storyY + 0.02 * f.height, line - 0.5, "all of it in the story")
        let open = Framing.storyOpening(phone)
        XCTAssertLessThanOrEqual(f.storyY + 0.65 * f.height, open.bottom, "in the story, above the caption")
        let why = Framing.reasons(p, on: phone)
        XCTAssertTrue(why.contains { $0.hasPrefix("smaller, so the whole of their faces fits above the card") },
                      why.joined(separator: " | "))
        // Before, her chin was under the card.
        var before = p
        before.chin = nil
        before.mainY = nil
        let b = Framing.frame(before, on: phone)
        XCTAssertGreaterThan(b.y + 0.65 * b.height, edition.cardTop)
    }

    /// Notes from before the chin was kept still read.
    func testPhotosFromBeforeTheChinStillRead() throws {
        let p = try JSONDecoder().decode(Photo.self, from: Data(#"{"src":"demo:1","headTop":0.1}"#.utf8))
        XCTAssertNil(p.chin)
        let round = try JSONDecoder().decode(Photo.self, from: JSONEncoder().encode(Photo(src: "demo:2", chin: 0.6)))
        XCTAssertEqual(round.chin, 0.6)
    }
}
