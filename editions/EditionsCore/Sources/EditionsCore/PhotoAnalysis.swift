import Foundation

/// What the phone found in a photo (Apple's Vision, in the app's PhotoLab): its faces, where the eye goes, and
/// how evenly detail is spread. Positions are fractions of the photo, from its top-left corner.
public struct Detections: Codable, Hashable, Sendable {
    public struct Face: Codable, Hashable, Sendable {
        public var x: Double
        public var y: Double
        public var w: Double
        public var h: Double
        /// How sure the detector is that it's a face (0–1).
        public var confidence: Double
        /// Detail inside the face (`PhotoAnalysis.sharpness`): high in focus, low blurred. Only compared
        /// between faces of the same photo.
        public var sharpness: Double
        /// The left and right of the whole head, hair and ears included, as fractions of the photo's width
        /// (`PhotoAnalysis.headSpan`): the face finder's box is the face alone. Only for a big face, and nil if it
        /// couldn't be measured, or in what was found before the phone measured it.
        public var head: [Double]?

        public init(x: Double, y: Double, w: Double, h: Double, confidence: Double = 1, sharpness: Double = 100,
                    head: [Double]? = nil) {
            self.x = x
            self.y = y
            self.w = w
            self.h = h
            self.confidence = confidence
            self.sharpness = sharpness
            self.head = head
        }

        var midX: Double { x + w / 2 }
        var midY: Double { y + h / 2 }

        /// Whether the point (fractions of the photo) is inside the face.
        public func covers(_ px: Double, _ py: Double) -> Bool { px >= x && px <= x + w && py >= y && py <= y + h }
    }

    /// Something Vision found: a person's body, an animal, an object that stands out, a piece of text.
    public struct Thing: Codable, Hashable, Sendable {
        public var x: Double
        public var y: Double
        public var w: Double
        public var h: Double
        public var confidence: Double
        /// What it is, when Vision says ("Dog", "Cat").
        public var label: String

        public init(x: Double, y: Double, w: Double, h: Double, confidence: Double = 1, label: String = "") {
            self.x = x
            self.y = y
            self.w = w
            self.h = h
            self.confidence = confidence
            self.label = label
        }

        var midX: Double { x + w / 2 }
        var midY: Double { y + h / 2 }
    }

    public var faces: [Face]
    /// Where the eye goes: a coarse map (Vision's attention saliency), row by row; empty if there isn't one.
    public var saliency: [Double]
    public var columns: Int
    public var rows: Int
    /// The share of edge pixels in each cell of a grid (`PhotoAnalysis.edgeGrid`), row by row, or empty.
    public var edges: [Double]
    /// People's whole bodies (with or without a face to see), cats and dogs, objects that stand out, and
    /// pieces of text. Empty in notes from builds before they were looked for.
    public var bodies: [Thing]
    public var animals: [Thing]
    public var objects: [Thing]
    public var text: [Thing]
    /// Lines of lettering Vision's text reader found, looked for when there's large text: it finds big
    /// display type that the text finder can miss (feedback #28). Empty if it wasn't looked for.
    public var lines: [Thing]
    /// The picture inside plain bars along its sides (`PhotoAnalysis.padding`): [left, top, right, bottom]
    /// fractions, or empty if there are none.
    public var padding: [Double]
    /// Where the photo is pictures put side by side (a grid of portraits): for each big face, the picture it's
    /// in (`PhotoAnalysis.cells`), labeled with the face's index ("face 2"). Confidence: how clear the
    /// weakest of its seams was (0 where it's halfway to the next face, with no seam).
    public var cells: [Thing]

    public init(faces: [Face] = [], saliency: [Double] = [], columns: Int = 0, rows: Int = 0, edges: [Double] = [],
                bodies: [Thing] = [], animals: [Thing] = [], objects: [Thing] = [], text: [Thing] = [],
                padding: [Double] = [], cells: [Thing] = [], lines: [Thing] = []) {
        self.faces = faces
        self.saliency = saliency
        self.columns = columns
        self.rows = rows
        self.edges = edges
        self.bodies = bodies
        self.animals = animals
        self.objects = objects
        self.text = text
        self.padding = padding
        self.cells = cells
        self.lines = lines
    }

    private enum CodingKeys: String, CodingKey {
        case faces, saliency, columns, rows, edges, bodies, animals, objects, text, padding, cells, lines
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        faces = try c.decodeIfPresent([Face].self, forKey: .faces) ?? []
        saliency = try c.decodeIfPresent([Double].self, forKey: .saliency) ?? []
        columns = try c.decodeIfPresent(Int.self, forKey: .columns) ?? 0
        rows = try c.decodeIfPresent(Int.self, forKey: .rows) ?? 0
        edges = try c.decodeIfPresent([Double].self, forKey: .edges) ?? []
        bodies = try c.decodeIfPresent([Thing].self, forKey: .bodies) ?? []
        animals = try c.decodeIfPresent([Thing].self, forKey: .animals) ?? []
        objects = try c.decodeIfPresent([Thing].self, forKey: .objects) ?? []
        text = try c.decodeIfPresent([Thing].self, forKey: .text) ?? []
        padding = try c.decodeIfPresent([Double].self, forKey: .padding) ?? []
        cells = try c.decodeIfPresent([Thing].self, forKey: .cells) ?? []
        lines = try c.decodeIfPresent([Thing].self, forKey: .lines) ?? []
    }
}

/// The analysis's thresholds, all in one place to tune them. The defaults are the mockup's (analyze3.py and
/// editions.py, round 10), where they were checked on adn.com's photos.
public struct AnalysisSettings: Hashable, Sendable {
    /// A face whose middle is lower than this (fraction of the height) is someone in the foreground: a
    /// passerby, the back of a crowd. Photographers keep their subject's head in the upper part.
    public var lowFace = 0.72
    /// Faces narrower than this (fraction of the width) are too small to frame on: the photo is a scene.
    public var smallFace = 0.035
    /// A crowd: at least `crowdCount` faces at least half as wide as the main one, which is narrower than
    /// `crowdFace` (fraction of the width). Framed as a scene. Faces low in the frame (the foreground) and faces
    /// cut by the photo's sides (within `livingEdge`) aren't counted (feedback #126).
    public var crowdCount = 5
    public var crowdFace = 0.12
    /// The group around the main face: faces at least `groupSize` as wide and `groupSharp` as sharp.
    public var groupSize = 0.6
    public var groupSharp = 0.35
    /// A face smaller than `behindSize` of the main one and inside its head and shoulders stands behind it.
    public var behindSize = 0.8
    /// The person a caption places ("Jane Doe, left, …") becomes the main one, unless the photo's main face is
    /// more than this many times as wide: then the photo wins (the owner's rule).
    public var captionTie = 1.3
    /// Room added around the region, each side (fraction of the photo).
    public var pad = 0.04
    /// A scene's region: where the eye goes, from `sceneTail` to 1 - `sceneTail` of it each way, but at least
    /// `sceneWidth` of the width and `sceneHeight` of the height (a scene keeps its breadth).
    public var sceneTail = 0.12
    public var sceneWidth = 0.7
    public var sceneHeight = 0.5
    /// The eye map's hot spots: where it's at least `spotShare` of its hottest, each place on its own.
    public var spotShare = 0.3
    /// A texture (a city from the air, a crowd) can fill the screen: detail spread evenly over the photo (its
    /// spread between grid cells, standard deviation over mean, at most `textureSpread`) and enough of it (at
    /// least `textureEdges` of the pixels are edges).
    public var textureSpread = 0.27
    public var textureEdges = 0.12
    /// People and animals kept whole (the owner: "framings should never cut a person or animal in half"): those
    /// at least `livingShare` as tall as the tallest and `livingMin` of the photo's height. `livingCrowd` or
    /// more is a crowd: they can't all be kept whole. One wider than `livingWide` of the photo is a close-up
    /// (a tight crop isn't cutting them in half: their face is kept in view as before); one the photo's own
    /// edge already cuts (within `livingEdge` of it) can't be kept whole.
    public var livingShare = 0.5
    public var livingMin = 0.12
    public var livingCrowd = 6
    public var livingWide = 0.5
    public var livingEdge = 0.01
    /// People standing together for a picture (a team, a family, a cycling group) aren't a crowd, however many
    /// (the owner, feedback #103: eight in a row, framed edge to edge on them): of much the same height (the
    /// shortest at least `lineUpHeight` of the tallest), their tops within `lineUpTops` of the photo's height of
    /// each other, shoulder to shoulder (no gap between two wider than `lineUpGap` of one of them).
    public var lineUpHeight = 0.7
    public var lineUpTops = 0.12
    public var lineUpGap = 0.25
    /// A person whose face is badly blurred (its sharpness under `blurredFace`; faces in focus in adn.com's
    /// photos measure 200 and up) is in the background, behind glass or in motion: not kept whole (feedback #21).
    public var blurredFace = 90.0
    /// With no people or animals, an object that stands out (a truck on the tundra) is the focus: at most
    /// `objectWidth` of the width and between `objectArea.lowerBound` and `.upperBound` of the photo.
    public var objectWidth = 0.55
    public var objectArea = 0.01...0.35
    /// An object within `objectEdge` of the photo's edge runs on past it: part of something bigger (a stick's
    /// shaft from the corner), not the focus if one wholly inside the photo stands out too (feedback #104).
    public var objectEdge = 0.025
    /// Something big that stands out, too big to be such a focus (wider than `objectWidth` or over
    /// `objectArea.upperBound` of the photo, but not as big as the photo itself, at most `bigArea` of it), found
    /// with at least `bigConfidence`: a building, a structure. The photo is about all of it, so it's on the
    /// screen, the photo zoomed out for it, up to `bigShare` of the photo's width (the owner zoomed out four such
    /// scenes from 75% of the fill size to 44–67%, feedback #61, #76, #105, and framed two on it almost edge to
    /// edge; none of the scenes they kept or praised had one). Not over a compact object that stands out unless
    /// found with `bigOver` times its confidence (the owner: "The truck needs to be the focal point", feedback #3),
    /// nor in a photo with lettering, which has its own rule (feedback #28).
    public var bigArea = 0.8
    public var bigConfidence = 0.5
    public var bigShare = 0.8
    /// A face at least this wide (a share of the photo's width) is a close-up's: the whole head's width is measured too
    /// (`headSpan`), so the screen's side doesn't cut the back of it (feedback #178).
    public var bigFace = 0.15
    public var bigOver = 1.5
    /// A map, chart or diagram (shown whole; the owner: "maps and diagrams usually need to be shown full size
    /// to understand them"): no faces, and at least `graphicText` pieces of text over at least
    /// `graphicSpread` of the image's ninths; or a caption that says so (`PhotoAnalysis.captionGraphic`).
    public var graphicText = 4
    public var graphicSpread = 3
    /// Signs in a news photo aren't a map's labels (`PhotoAnalysis.newsPhoto`): something standing out over at
    /// least this share of it, or a person, and a caption that says the day or is about a crowd.
    public var newsObject = 0.4
    /// Another object at least this many times as sure, and as big, as the one in focus: `Photo.outdone`.
    public var outdoneOver = 1.2
    public var outdoneSize = 2.0
    /// Large type across it (a book cover, a poster), with no one in focus: also shown whole. A line of text
    /// at least `typeWidth` of the width, or text over at least `typeArea` of the image.
    public var typeWidth = 0.6
    public var typeArea = 0.12
    /// A grid of portraits (headshots put together; the owner, feedback #9: shown whole): at least
    /// `gridFaces` faces, each at least `gridFace` of the width, in two rows or more. Shown whole.
    public var gridFaces = 4
    public var gridFace = 0.12
    /// Smaller portraits put together, or people posed in rows (`PhotoAnalysis.wall`): faces at least this
    /// share of the widest one's width.
    public var wallSize = 0.65
    /// Heads the screen's sides mustn't cut: faces at least `headShare` as wide as the main one.
    public var headShare = 0.5
    /// A grid's portrait shown alone on the edition: its picture at most `cellMax` of the photo's area and at
    /// least `cellFace` times as wide as the face.
    public var cellMax = 0.6
    public var cellFace = 1.6
    /// Lettering the screen's sides mustn't cut in the middle of a word (feedback #28): lines of text at least
    /// `letterHeight` of the photo's height, in a photo with no people or animals.
    public var letterHeight = 0.05
    /// A patch taller than `tallPatch` that the text finder took for type is lettering only if the lines the text
    /// reader read in it cover at least `readShare` of it (feedback #168: small print covered 2% of one; on a screen
    /// of big type, the reader's line covered 73%).
    public var tallPatch = 0.25
    public var readShare = 0.1

    /// The one person the caption names, standing with their face hidden (`PhotoAnalysis.named`): at least this share of
    /// the photo's height, the face found on someone else at most `hiddenFace` of their height (no one nearer).
    public var hiddenPerson = 0.4
    public var hiddenFace = 0.2
    /// How much of them, from the top, stays above the card.
    public var hiddenShown = 0.6
    /// The object around a face with no body found is all of that person (`PhotoAnalysis.person`): at most this share of the
    /// photo's width, the face at most `hiddenFace` of its height.
    public var personWide = 0.6
    /// An object below a face with no body found is the rest of them, lying down (`PhotoAnalysis.below`): at least this sure,
    /// its top at most `belowGap` face heights under their chin.
    public var belowSure = 0.4
    public var belowGap = 2.0

    /// A second object as much in focus as the main one (`PhotoAnalysis.second`): it stands out at least `pairLike` times
    /// as much, both are at least `pairSure`, and the two of them are at most `pairWide` photo heights across (wider, a phone would show both only with
    /// the photo very small).
    public var pairLike = 0.6
    public var pairSure = 0.35
    public var pairWide = 1.0

    public static let standard = AnalysisSettings()

    public init() {}
}

/// Automatic framing's first step, on the phone: who or what the photo is about. A port of the mockup's
/// analyze3.py and of editions.py's caption rule. The result is the photo's region to keep in view and its
/// subject, which `Framing` then places on the screen, and the reasons, which feedback notes carry.
public enum PhotoAnalysis {
    typealias Face = Detections.Face
    typealias Box = (x0: Double, y0: Double, x1: Double, y1: Double)

    /// The photo with what the phone found: kind, region, subject, group and reasons (`why`).
    public static func analyze(_ photo: Photo, _ found: Detections, settings s: AnalysisSettings = .standard) -> Photo {
        var out = photo
        var why: [String] = []
        var d = found
        d.text = lettering(found, settings: s)
        if d.text.count < found.text.count {
            let n: Int = found.text.count - d.text.count
            why.append("\(n) patch\(n == 1 ? "" : "es") taken for text that the text reader couldn't read, or read only small print in: not lettering")
        }
        var faces: [Face] { d.faces }
        var pick = mainSubject(faces, settings: s, why: &why)
        // Everyone the caption names is shown (the owner, Dec. 7, 2026, feedback #57, #67, #70): as many of the
        // clearest faces as it names people join the group, blurred a little or not.
        let names: [Named] = captionNames(photo.caption)
        // The caption names one person, and they stand in it with their face hidden (under a hat, turned away): the
        // photo is of them, not of the face found in the crowd (the owner, Dec. 29, 2026).
        var whole: Detections.Thing?
        if let chosen = pick, names.count == 1, let person = named(photo, d, main: chosen.main, settings: s) {
            d.faces.append(person.head)
            pick = (person.head, [person.head])
            whole = person.body
            why.append("the caption names one person (\(names[0].name)), and the one person found whole (x "
                       + "\(f2(person.body.x))–\(f2(person.body.x + person.body.w))) has no face found: they're the "
                       + "subject, not the face found on someone else")
        }
        // The caption is about people ("Fans cheer …") and names no one, and only one
        // face is found: the photo is of them all, a scene, not that one person's (feedback #131: a party, the
        // one face found at the side; the owner framed the table and the people around it).
        if let chosen = pick, chosen.group.count == 1, names.isEmpty, let crowd = captionCrowd(photo.caption) {
            pick = nil
            why.append("the caption is about people (\"\(crowd)\") and names no one, and one face is found: "
                       + "a scene, not that person's photo")
        }
        var named: [Face] = []
        if var chosen = pick {
            named = namedFaces(names.count, faces, main: chosen.main, settings: s)
            if named.count >= 2 {
                for f in named where !chosen.group.contains(f) { chosen.group.append(f) }
                chosen.group.sort { $0.x < $1.x }
                pick = chosen
                let list: String = names.map(\.name).joined(separator: ", ")
                why.append("the caption names \(names.count) people (\(list)): the \(named.count) clearest faces are theirs, "
                           + "all kept on the screen")
            } else {
                named = []
            }
        }
        var main: Face?
        // One person, their body not found (leaping, bent over, behind someone): what stands out around their face is
        // all of them (feedback #182, #183).
        let theirs: Detections.Thing? = pick.flatMap { $0.group.count == 1 && whole == nil ? person($0.main, d, settings: s) : nil }
        if let pick {
            main = subject(&out, main: pick.main, group: pick.group, names: names, settings: s, why: &why)
            showing(&out, main: pick.main, d.bodies, why: &why)
            // With their face hidden, what they're doing is what there is to see: down to about their knees, not only
            // their head and shoulders.
            if let b = whole { out.roi = padded((b.x, b.y, b.x + b.w, b.y + s.hiddenShown * b.h), s.pad) }
            // Room above everyone's head, and no one's face under the card: the highest head's top and the lowest
            // chin (feedback #69). A head that reaches the photo's own top edge has that edge for its top (#80).
            let tops: [Double] = pick.group.compactMap { headTop($0, d.bodies) }
            out.headTop = tops.count == pick.group.count ? tops.min() : nil
            out.chin = pick.group.map { $0.y + $0.h }.max()
            // All of one person that the photo shows: in a story, they go in the middle (feedback #179).
            if out.solo { out.wholeHead = pick.main.head ?? [] }
            if out.solo, let b = whole ?? around(pick.main, d.bodies) ?? theirs {
                out.figure = [max(0, min(b.y, out.headTop ?? b.y)), min(1, b.y + b.h)]
            } else if out.solo, let top = out.headTop, top > 0, let o = below(pick.main, d, settings: s) {
                out.figure = [top, min(1, o.y + o.h)]
                out.lying = true
                why.append("no body found around the face, and something stands out under it (y \(f2(o.y))–\(f2(o.y + o.h))): the "
                           + "rest of them, lying down or leaning back")
            }
        } else {
            scene(&out, d, settings: s, why: &why)
            // The caption is about people, names no one, and they're a crowd of faces (far off, found in the
            // photo's parts): the photo is framed on them, not on where the eye goes (feedback #149: a line of
            // travelers along one side; the eye went to a sign on the other, and the owner moved to the line).
            if names.isEmpty, let crowd = captionCrowd(photo.caption), let c = crowdBox(faces, settings: s) {
                out.roi = padded(c, s.pad)
                let cx: Double = (c.x0 + c.x1) / 2, cy: Double = (c.y0 + c.y1) / 2
                out.anchorX = cx
                out.anchorY = cy
                out.mainX = cx
                out.mainY = cy
                why.append("the caption is about \(crowd.lowercased()) and \(faces.count) faces are found, a crowd: framed "
                           + "on them (x \(f2(c.x0))–\(f2(c.x1))), not on where the eye goes")
            }
        }
        // What mustn't be cut by the screen's sides: the people and animals, or else an object that stands out. In
        // a scene, someone outside where the eye goes is a bystander (feedback #59).
        var keep: Box?
        var label = ""
        var crowd: [Double] = []
        let region: Box? = pick == nil && hasEyeMap(d) ? Photo.box(out.roi) : nil
        let beings = living(d, region: region, main: main, group: pick?.group ?? [], named: named.count >= 2,
                            hidden: names.count > faces.count, settings: s, crowd: &crowd, why: &why)
        if let beings {
            keep = beings.box
            label = beings.label
        }
        if let main {
            if named.count >= 2 {
                for f in named { keep = union(keep, headAndShoulders(f)) }
                label = "the people the caption names"
            } else {
                if let k = keep {
                    // Keeping someone else whole never pushes the main person off the screen (feedback #57).
                    keep = union(k, headAndShoulders(main))
                }
                if keep == nil, let o = theirs {
                    keep = (o.x, o.y, o.x + o.w, o.y + o.h)
                    label = Photo.personFound
                    why.append("no body found around the face, and something stands out around it (x \(f2(o.x))–"
                               + "\(f2(o.x + o.w))): all of them, kept whole")
                }
                // The caption names more people than there are faces (feedback #85: two people, one face
                // hidden): what stands out around the face found holds the others too, kept whole.
                if names.count >= 2, faces.count < names.count, let o = around(main, d.objects, settings: s) {
                    keep = union(keep, (o.x, o.y, o.x + o.w, o.y + o.h))
                    label = "the people the caption names"
                    why.append("the caption names \(names.count) people and \(faces.count) face\(faces.count == 1 ? " is" : "s are") "
                               + "found: what stands out around it (x \(f2(o.x))–\(f2(o.x + o.w))) is kept whole")
                }
            }
        } else if !out.fill, let people = scenePeople(faces, settings: s) {
            // People in a scene (dancers, a crowd greeting someone): they and where the eye goes are all on the
            // screen, the photo zoomed out for them (the owner's framings, feedback #60 and #68).
            // A group standing together (feedback #103) is what the photo is about: framed on them alone.
            // Where the eye goes counts as found, not widened to the scene's breadth, and the photo is framed on
            // the people: a row of people at a table, in the middle of a wide room, filled the window's width
            // once the empty seats at the side were cut (feedback #130: the owner zoomed in from 43% to 62%). The
            // people already give the scene its breadth.
            let group: Bool = beings?.group ?? false
            var heads: Box = headAndShoulders(people[0])
            for f in people.dropFirst() { heads = union(heads, headAndShoulders(f)) }
            var box: Box = union(keep, heads)
            if !group {
                if let found = sceneRegion(d, settings: s)?.found, let eye = Photo.box(padded(found, s.pad)) {
                    box = union(box, eye)
                    out.roi = padded(heads, s.pad)
                } else if let r = Photo.box(out.roi) {
                    box = union(box, r)
                }
            }
            keep = box
            label = "the people in the scene"
            why.append("\(people.count) people in the scene, in focus and of much the same size: they "
                       + (group ? "and the group they stand with" : "and where the eye goes")
                       + " are kept on the screen (x \(f2(max(0, box.x0)))–\(f2(min(1, box.x1))))")
        }
        // A caption that pairs its first-named person with another ("Pat Example, left, and Lee Sample wrestled …")
        // is about both: the place is one of them, not the subject's side (feedback #146).
        let place: String? = pick == nil && !captionPair(photo.caption) ? captionPlace(photo.caption) : nil
        if place == nil, let beings, beings.people > 0, !beings.animals.isEmpty {
            withAnimals(&out, beings.box, beings.animals, d, settings: s, why: &why)
        }
        if let place {
            // No one in focus, but the caption says where its subject is ("Andrew Gray, right, spoke to…"):
            // the person there is the subject (feedback #12).
            let x: Double = place.hasSuffix("left") ? 0 : place.hasSuffix("right") ? 1 : 0.5
            out.anchorX = x
            out.mainX = x
            if let person = placed(place, d.bodies, settings: s) {
                out.anchorX = person.midX
                out.mainX = person.midX
                out.anchorY = person.midY
                out.mainY = person.midY
                keep = union(keep, (person.x, person.y, person.x + person.w, person.y + person.h))
                if label.isEmpty { label = "the person the caption names" }
                why.append("the caption puts its subject at \(place): framed on the person there (x \(f2(person.x))–"
                           + "\(f2(person.x + person.w))), kept whole")
            } else {
                why.append("the caption puts its subject at \(place): framed toward that side")
            }
        } else if keep == nil, pick == nil, !out.fill, d.bodies.isEmpty, d.animals.isEmpty, let o = bigObject(d, settings: s) {
            // An animal the caption names (a fish, a moose: the phone finds only cats and dogs) is what stands out,
            // and an animal isn't cut by the screen's sides, however wide (feedback #147: the owner zoomed a fish
            // from 15% of the fill size to 12%, to see all of it).
            let animal: String? = captionAnimal(photo.caption)
            let half: Double = (animal == nil ? min(o.w, s.bigShare) : o.w) / 2
            keep = (max(0, o.midX - half), o.y, min(1, o.midX + half), o.y + o.h)
            label = animal.map { "the \($0)" } ?? "what stands out"
            out.anchorX = o.midX
            out.mainX = o.midX
            if let animal {
                why.append("no people or animals found; something big stands out at x \(f2(o.x))–\(f2(o.x + o.w)) and the "
                           + "caption names an animal (\(animal)): it's the \(animal), kept whole on the screen")
            } else {
                why.append("no people or animals; something big stands out at x \(f2(o.x))–\(f2(o.x + o.w)) (a building or "
                           + "the like): the photo is about all of it, kept on the screen"
                           + (o.w > s.bigShare ? " (\(percent(s.bigShare)) of the photo's width at most)" : ""))
            }
        } else if keep == nil, pick == nil, d.bodies.isEmpty, d.animals.isEmpty, !d.objects.isEmpty,
                  let crowd = captionCrowd(photo.caption) {
            // The caption is about people and none were found (in hoods, turned away, far off): what stands out
            // isn't what it's about, so it's framed as a scene, on where the eye goes (feedback #141: the owner
            // moved such a scene from an object at its side to the middle, where the people were).
            why.append("no people found, but the caption is about \(crowd.lowercased()): nothing that stands out is "
                       + "the focus; framed on where the eye goes")
        } else if keep == nil, pick == nil, d.bodies.isEmpty, d.animals.isEmpty, let o = mainObject(d, settings: s) {
            keep = (o.x, o.y, o.x + o.w, o.y + o.h)
            label = Photo.mainObject
            out.anchorX = o.midX
            out.anchorY = o.midY
            out.mainX = o.midX
            out.mainY = o.midY
            why.append("no people or animals; an object stands out at x \(f2(o.x))–\(f2(o.x + o.w)): it's the focus, "
                       + "kept whole")
            if let more = d.objects.first(where: { $0.confidence >= s.outdoneOver * o.confidence
                                                       && $0.w * $0.h >= s.outdoneSize * o.w * o.h }) {
                out.outdone = true
                why.append("a bigger, surer one is beside it (x \(f2(more.x))–\(f2(more.x + more.w))): an iPad story isn't "
                           + "moved for it")
            }
            // With a focus it isn't a texture: it doesn't fill the screen, so there's setting around the focus
            // (feedback #89, #95: the owner zoomed two such photos out to 54–57%).
            if out.fill {
                out.fill = false
                out.texture = true
                why.append("with a focus, not a texture: it doesn't fill the screen")
            }
        }
        if let k = keep {
            out.keep = [max(0, k.x0), max(0, k.y0), min(1, k.x1), min(1, k.y1)]
            out.keepLabel = label
        } else if pick == nil {
            out.crowd = crowd
        }
        if let pick {
            out.heads = heads(d.faces, main: pick.main, settings: s)
        } else if keep == nil || label == Photo.mainObject, d.bodies.isEmpty, d.animals.isEmpty {
            // With an object in focus too, only the iPad keeps it uncut (feedback #175: the name across a building,
            // cut by the screen's side in a story; a lamp by its door was the object).
            out.letters = letters(d, settings: s, onPad: keep != nil, why: &why)
        }
        let isGrid = grid(out, d.faces, settings: s, why: &why)
        var signs = false
        out.whole = isGrid || graphic(out, d, subject: pick != nil || beings != nil, settings: s, signs: &signs, why: &why)
        // Signs all over a scene, no one found and nothing big in it: it's about the scene, so all of where the eye goes is
        // on the screen, not one small thing in it (feedback #172: the owner zoomed a downtown street to 42%).
        if signs, !out.whole, let r = sceneRegion(d, settings: s) {
            out.fill = false
            out.keep = [max(0, r.box.x0), max(0, r.box.y0), min(1, r.box.x1), min(1, r.box.y1)]
            out.keepLabel = Photo.eyeScene
            out.anchorX = (r.box.x0 + r.box.x1) / 2
            out.anchorY = (r.box.y0 + r.box.y1) / 2
            out.mainX = out.anchorX
            out.mainY = out.anchorY
            why.append("signs all over it, no one and nothing big standing out: the scene is what it's about, kept on the screen "
                       + "as far as the eye goes (x \(f2(r.box.x0))–\(f2(r.box.x1)))")
        }
        // Two things stand out alike: the photo is about both, not about the surer one.
        if out.keepLabel == Photo.mainObject, !out.whole, let o = mainObject(d, settings: s),
           let t = second(o, photo, d, settings: s) {
            let b: Box = union((o.x, o.y, o.x + o.w, o.y + o.h), (t.x, t.y, t.x + t.w, t.y + t.h))
            out.keep = [max(0, b.x0), max(0, b.y0), min(1, b.x1), min(1, b.y1)]
            out.roi = padded(b, s.pad)
            out.anchorX = (b.x0 + b.x1) / 2
            out.anchorY = (b.y0 + b.y1) / 2
            out.mainX = out.anchorX
            out.mainY = out.anchorY
            why.append("another stands out much as it does (x \(f2(t.x))–\(f2(t.x + t.w))): the photo is about both, and both "
                       + "are kept on the screen")
        }
        if isGrid, let pick, let c = cell(pick.main, d, settings: s) {
            out.cell = c.cell
            out.cellRegion = c.region
            // The edition shows the main person's picture alone: the room above their head, and their chin, are theirs.
            out.headTop = headTop(pick.main, d.bodies)
            out.chin = pick.main.y + pick.main.h
            why.append("on the edition, only the main person's own picture in the grid (x \(f2(c.cell[0]))–\(f2(c.cell[2])), "
                       + "y \(f2(c.cell[1]))–\(f2(c.cell[3]))), larger; the story fades to the whole grid")
        }
        if let b = Photo.box(d.padding) {
            out.content = d.padding
            why.append("plain bars along its sides are part of the file: the picture inside them (x \(f2(b.x0))–\(f2(b.x1)), "
                       + "y \(f2(b.y0))–\(f2(b.y1))) is framed as the photo")
        }
        out.abstract = abstract(out, d, settings: s, why: &why)
        out.why = why
        return out
    }

    // MARK: - Heads, the caption's subject, grids of portraits, stock abstracts

    /// The object that stands out around a face, wider than the face's head and shoulders and not the whole photo:
    /// where the people a caption names are when their faces aren't found (feedback #85).
    static func around(_ face: Face, _ objects: [Detections.Thing], settings s: AnalysisSettings) -> Detections.Thing? {
        let body = headAndShoulders(face)
        return objects.filter { o in
            o.confidence >= 0.5 && o.w <= 0.9 && o.w > body.x1 - body.x0
                && face.midX >= o.x && face.midX <= o.x + o.w && face.midY >= o.y && face.midY <= o.y + o.h
        }.max { $0.confidence < $1.confidence }
    }

    /// The text finder's pieces that are lettering. With a piece at least `letterHeight` tall the phone runs the
    /// text reader too; a tall piece it reads nothing in (no line it read overlaps it) isn't lettering (feedback #89,
    /// #92, #95: patches of three photos were taken for type, and the photos were shown whole, as a poster or a map).
    /// Nor is a patch over much of the photo's height with only a little small print in it (`readShare`; feedback
    /// #168): the print counts, as the lines the reader found, and the patch doesn't.
    static func lettering(_ d: Detections, settings s: AnalysisSettings) -> [Detections.Thing] {
        d.text.filter { t in
            if t.h < s.letterHeight { return true }
            let read: [Double] = d.lines.compactMap { l in
                let w: Double = min(l.x + l.w, t.x + t.w) - max(l.x, t.x)
                let h: Double = min(l.y + l.h, t.y + t.h) - max(l.y, t.y)
                return w > 0 && h > 0 ? w * h : nil
            }
            guard !read.isEmpty else { return false }
            return t.h <= s.tallPatch || read.reduce(0, +) >= s.readShare * t.w * t.h
        }
    }

    /// The lettering not to cut in the middle of a word (feedback #28): each big line
    /// of text the text finder or the text reader found, as [x0, x1, x0, x1, …] fractions of the width.
    static func letters(_ d: Detections, settings s: AnalysisSettings, onPad: Bool = false, why: inout [String]) -> [Double] {
        let big: [Detections.Thing] = (d.text + d.lines).filter { $0.h >= s.letterHeight && $0.w > 0 }
        guard !big.isEmpty else { return [] }
        let x0: Double = big.map { $0.x }.min() ?? 0, x1: Double = big.map { $0.x + $0.w }.max() ?? 1
        why.append("lettering (\(big.count) line\(big.count == 1 ? "" : "s"), x \(f2(x0))–\(f2(x1))): the screen's sides "
                   + "don't cut it in the middle of a word" + (onPad ? " (on the iPad)" : ""))
        return big.flatMap { [max(0, $0.x), min(1, $0.x + $0.w)] }
    }

    /// The heads not to cut: the faces near the main one's size, a little wider than the face itself.
    static func heads(_ faces: [Face], main: Face, settings s: AnalysisSettings) -> [Double] {
        var out: [Double] = []
        let sorted: [Face] = faces.sorted { $0.x < $1.x }
        for f in sorted where f.w >= s.headShare * main.w && f.midY <= s.lowFace {
            out.append(max(0, f.x - 0.15 * f.w))
            out.append(min(1, f.x + 1.15 * f.w))
        }
        return out
    }

    /// The person where the caption says its subject is: the farthest left or right of those near the
    /// tallest's size, or the one in the middle.
    static func placed(_ place: String, _ bodies: [Detections.Thing], settings s: AnalysisSettings) -> Detections.Thing? {
        guard let tallest = bodies.map({ $0.h }).max() else { return nil }
        let near: [Detections.Thing] = bodies.filter { $0.h >= s.livingShare * tallest }.sorted { $0.midX < $1.midX }
        guard let first = near.first, let last = near.last else { return nil }
        if place.hasSuffix("left") { return first }
        if place.hasSuffix("right") { return last }
        var best: Detections.Thing = first
        for b in near where abs(b.midX - 0.5) < abs(best.midX - 0.5) {
            best = b
        }
        return best
    }

    private static let rowWords = Pattern(#"\b(top row|bottom row|middle row|front row|back row|clockwise)\b"#,
                                          [.caseInsensitive])

    /// Portraits put together in a grid (or a caption that reads them out by rows): shown whole.
    static func grid(_ p: Photo, _ faces: [Face], settings s: AnalysisSettings, why: inout [String]) -> Bool {
        if faces.count >= 2, let m = rowWords.firstMatch(p.caption) {
            let words: String = (p.caption as NSString).substring(with: m.range)
            why.append("the caption reads its people out by rows (\"\(words)\"): shown whole")
            return true
        }
        let big: [Face] = faces.filter { $0.w >= s.gridFace }.sorted { $0.midY < $1.midY }
        if big.count >= s.gridFaces {
            var rows = 1
            for (a, b) in zip(big, big.dropFirst()) where b.midY - a.midY > max(a.h, b.h) {
                rows += 1
            }
            if rows >= 2 {
                why.append("\(big.count) big faces in \(rows) rows: portraits put together, shown whole")
                return true
            }
        }
        if let w = wall(faces, settings: s) {
            why.append("\(w.count) faces in focus, of much the same size, in \(w.rows) level rows: portraits put together "
                       + "or people posed in rows, shown whole")
            return true
        }
        return false
    }

    /// Small portraits put together (a plaque, a wall of photos) or people posed in rows, which mustn't be
    /// left out either (the owner, Dec. 6, 2026, feedback #32): at least `gridFaces` faces in focus, each at
    /// least `wallSize` as wide as the widest, in two rows or more of two faces or more, each row level (its
    /// faces' middles within half a face's height). Nil otherwise.
    static func wall(_ faces: [Face], settings s: AnalysisSettings) -> (count: Int, rows: Int)? {
        let sharp: [Face] = faces.filter { $0.sharpness >= s.blurredFace && $0.w >= s.smallFace * 0.9 }
        guard let widest = sharp.map({ $0.w }).max() else { return nil }
        let similar: [Face] = sharp.filter { $0.w >= s.wallSize * widest }.sorted { $0.midY < $1.midY }
        guard similar.count >= s.gridFaces, let first = similar.first else { return nil }
        var rows: [[Face]] = [[first]]
        for f in similar.dropFirst() {
            let last: Face = rows[rows.count - 1][rows[rows.count - 1].count - 1]
            if f.midY - last.midY > max(f.h, last.h) {
                rows.append([f])
            } else {
                rows[rows.count - 1].append(f)
            }
        }
        guard rows.count >= 2, rows.allSatisfy({ $0.count >= 2 }) else { return nil }
        for row in rows {
            let ys: [Double] = row.map { $0.midY }
            let least: Double = row.map { $0.h }.min() ?? 0
            guard (ys.max() ?? 0) - (ys.min() ?? 0) <= 0.5 * least else { return nil }
        }
        return (similar.count, rows.count)
    }

    /// The main person's own picture in a grid, and their head and shoulders in it; nil if the phone found no
    /// picture for them, or it's too big to be one portrait of several.
    static func cell(_ main: Face, _ d: Detections, settings s: AnalysisSettings) -> (cell: [Double], region: [Double])? {
        guard let i = d.faces.firstIndex(of: main),
              let c = d.cells.first(where: { $0.label == "face \(i)" }),
              c.w * c.h <= s.cellMax, c.w >= s.cellFace * main.w,
              c.x <= main.x + 1e-9, c.x + c.w >= main.x + main.w - 1e-9 else { return nil }
        let x0: Double = c.x, y0: Double = c.y, x1: Double = c.x + c.w, y1: Double = c.y + c.h
        let region: [Double] = [max(x0, main.x - 0.6 * main.w), max(y0, main.y - 0.5 * main.h),
                                min(x1, main.x + 1.6 * main.w), min(y1, main.y + 2.2 * main.h)]
        return ([x0, y0, x1, y1], region)
    }

    /// Stock agencies' names: their images are generic (police lights, a gavel), never the story's own.
    private static let stockWords = Pattern(
        #"(\b|^)(istock|istockphoto|shutterstock|adobe stock|dreamstime|stock (photo|image|illustration))\b"#,
        [.caseInsensitive])
    private static let gettyWords = Pattern(#"\bgetty images\b"#, [.caseInsensitive])

    /// No photo break in the story (the owner, Dec. 5, 2026, feedback #15, #19, #22): a stock image (credited
    /// to iStock, Shutterstock…), whatever is in it; or one credited only to Getty Images, which also sends news
    /// photos, with nothing in it to frame (no people, animals, compact objects or text).
    static func abstract(_ p: Photo, _ d: Detections, settings s: AnalysisSettings, why: inout [String]) -> Bool {
        let credit: String = p.caption + " " + p.credit
        if let m = stockWords.firstMatch(credit) {
            let name: String = (credit as NSString).substring(with: m.range).trimmingCharacters(in: .whitespaces)
            why.append("a stock image (\(name)): no photo break in the story")
            return true
        }
        guard gettyWords.firstMatch(credit) != nil else { return false }
        let empty: Bool = d.faces.isEmpty && d.bodies.isEmpty && d.animals.isEmpty && d.text.isEmpty
        guard empty, mainObject(d, settings: s) == nil else { return false }
        why.append("a stock image with nothing in it to frame: no photo break in the story")
        return true
    }

    // MARK: - Keeping things whole

    /// The people and animals to keep whole, what they are, the animals among them and how many people; nil
    /// if there are none (or a crowd). People are measured against the tallest person and animals against the
    /// tallest animal: a dog beside someone standing is a fraction of their height, and no less a subject
    /// (the owner, Dec. 6, 2026, feedback #46 and #47).
    /// In a scene, a person mostly outside `region` (where the eye goes) is a bystander at its side: not kept
    /// whole (the owner, Dec. 7, 2026, feedback #59 and #60).
    /// With someone in focus (`main`), a person whose face isn't found (turned away, hidden) is beside the
    /// subject, not one: not kept whole (feedback #127). Unless `hidden`: the caption names more people than
    /// there are faces, so someone named has their face hidden (feedback #85).
    /// A crowd's people go in `crowd`, each one's left and right edges (feedback #170).
    /// With two or more in focus side by side (`group`), someone at the photo's own edge with a face as big as theirs is
    /// one of them, kept with them, unless the caption says who they are (`named`: they're kept by their faces). And in a
    /// photo soft all over, "badly blurred" is next to its sharpest face (feedback #185: three people around a table
    /// in a dim room; the owner showed the whole width).
    static func living(_ d: Detections, region: Box? = nil, main: Face? = nil, group side: [Face] = [], named: Bool = false,
                       hidden: Bool = false, settings s: AnalysisSettings, crowd: inout [Double], why: inout [String])
        -> (box: Box, label: String, animals: [Detections.Thing], people: Int, group: Bool)? {
        var things: [(thing: Detections.Thing, animal: Bool)] = d.bodies.map { ($0, false) }
        things += d.animals.map { ($0, true) }
        guard !things.isEmpty else { return nil }
        let tallestPerson: Double = d.bodies.map(\.h).max() ?? 0
        let tallestAnimal: Double = d.animals.map(\.h).max() ?? 0
        var big = things.filter { t in
            let tallest: Double = t.animal ? tallestAnimal : tallestPerson
            return t.thing.h >= s.livingShare * tallest && t.thing.h >= s.livingMin
        }
        if big.isEmpty {
            why.append("people or animals found, all small in the photo: none kept whole")
            return nil
        }
        var closeUps = 0
        var atEdge = 0
        var blurred = 0
        var outside = 0
        var faceless = 0
        var kept: [(thing: Detections.Thing, animal: Bool)] = []
        let sharpest: Double = side.map(\.sharpness).max() ?? s.blurredFace
        let soft: Bool = side.count >= 2 && sharpest < s.blurredFace
        let blur: Double = soft ? s.groupSharp * sharpest : s.blurredFace
        var beside = 0
        for t in big {
            let right: Double = t.thing.x + t.thing.w
            let face: Face? = t.animal ? nil : d.faces.first { f in
                f.midX >= t.thing.x && f.midX <= right && f.midY >= t.thing.y && f.midY <= t.thing.y + t.thing.h
            }
            let inRegion: Double = region.map { max(0, min(right, $0.x1) - max(t.thing.x, $0.x0)) } ?? t.thing.w
            if let face, face.sharpness < blur {
                blurred += 1
            } else if t.thing.w > s.livingWide {
                closeUps += 1
            } else if t.thing.x < s.livingEdge || right > 1 - s.livingEdge {
                if side.count >= 2, !named, let face, let main, face.w >= s.groupSize * main.w {
                    beside += 1
                    kept.append(t)
                } else {
                    atEdge += 1
                }
            } else if !t.animal, inRegion < 0.5 * t.thing.w {
                outside += 1
            } else if !t.animal, face == nil, main != nil, !hidden {
                faceless += 1
            } else {
                kept.append(t)
            }
        }
        big = kept
        if closeUps > 0 {
            why.append(count(closeUps, "close-up") + " of a person or animal (over \(percent(s.livingWide)) of the width): "
                       + "not kept whole, a tight crop doesn't cut them in half")
        }
        if soft { why.append("the photo is soft all over: its people are as sharp as its sharpest face, not in the background") }
        if beside > 0 {
            why.append("\(beside) at the photo's own edge, with a face as big as the others': one of the group, kept with them")
        }
        if atEdge > 0 {
            why.append("\(atEdge) already cut by the photo's own edge: not kept whole")
        }
        if blurred > 0 {
            why.append(count(blurred, "person") + " out of focus (a badly blurred face): in the background, not kept whole")
        }
        if outside > 0 {
            why.append(count(outside, "person") + " at the side of the scene, outside where the eye goes: a bystander, "
                       + "not kept whole")
        }
        if faceless > 0 {
            why.append((faceless == 1 ? "1 person" : "\(faceless) people") + " whose face isn't found, beside the person in "
                       + "focus: not kept whole")
        }
        if big.isEmpty { return nil }
        let group: Bool = big.count >= s.livingCrowd && lineUp(big.filter { !$0.animal }.map(\.thing), settings: s)
            && !big.contains { $0.animal }
        if big.count >= s.livingCrowd, !group {
            why.append("\(big.count) people or animals: a crowd, they can't all be kept whole")
            crowd = big.map(\.thing).sorted { $0.x < $1.x }.flatMap { [$0.x, $0.x + $0.w] }
            return nil
        }
        if group {
            why.append("\(big.count) people side by side, of much the same height: a group standing together, not a crowd")
        }
        var box: Box?
        for t in big {
            box = union(box, (t.thing.x, t.thing.y, t.thing.x + t.thing.w, t.thing.y + t.thing.h))
        }
        let people: Int = big.filter { !$0.animal }.count
        let kinds: [String] = Array(Set(big.filter { $0.animal }.map { $0.thing.label.lowercased() })).sorted()
        let animals: Int = big.count - people
        var names: [String] = []
        if people > 0 { names.append(people == 1 ? "the person" : "the people") }
        if animals > 0 {
            let kind: String = kinds.count == 1 && !kinds[0].isEmpty ? kinds[0] : "animal"
            names.append(animals == 1 ? "the \(kind)" : "the \(kind)s")
        }
        let label: String = names.joined(separator: " and ")
        guard let b = box else { return nil }
        let how: String = big.count == 1 ? "1 person or animal" : "\(big.count) people or animals"
        why.append("\(how) to keep whole (\(label), x \(f2(b.x0))–\(f2(b.x1)))")
        return (b, label, big.filter { $0.animal }.map { $0.thing }, people, group)
    }

    /// A person with animals: they're all the subject, centered together rather than on the person's face. The
    /// animal finder misses animals lying down or half hidden, so the eye map's hot spots that touch the
    /// animals it found count as part of the group, so all of the animals are in view (the owner, Dec. 6, 2026,
    /// feedback #46).
    static func withAnimals(_ p: inout Photo, _ kept: Box, _ animals: [Detections.Thing], _ d: Detections,
                            settings s: AnalysisSettings, why: inout [String]) {
        var group: Box = kept
        let c: Int = d.columns, r: Int = d.rows
        if c > 1, r > 1, d.saliency.count == c * r {
            let map: [Double] = blur(d.saliency, columns: c, rows: r)
            for spot in spots(map, columns: c, rows: r, share: s.spotShare) {
                let b: Box = box(spot, columns: c, rows: r)
                let touches: Bool = animals.contains { a in
                    a.x < b.x1 && a.x + a.w > b.x0 && a.y < b.y1 && a.y + a.h > b.y0
                }
                if touches { group = union(group, b) }
            }
        }
        let middle: Double = (group.x0 + group.x1) / 2
        p.anchorX = middle
        if p.kind == .subject {
            p.solo = false
            p.groupWidth = group.x1 - group.x0
        } else {
            p.mainX = middle
        }
        why.append("a person with animals: centered on them all (x \(f2(group.x0))–\(f2(group.x1)), with where the eye "
                   + "goes around the animals), not on the person alone")
    }

    /// People standing together for a picture: of much the same height, their tops level, side by side.
    static func lineUp(_ people: [Detections.Thing], settings s: AnalysisSettings) -> Bool {
        guard people.count >= 2 else { return false }
        let heights: [Double] = people.map(\.h), tops: [Double] = people.map(\.y)
        guard let tallest = heights.max(), let shortest = heights.min(), tallest > 0,
              shortest >= s.lineUpHeight * tallest,
              let high = tops.min(), let low = tops.max(), low - high <= s.lineUpTops else { return false }
        let row: [Detections.Thing] = people.sorted { $0.x < $1.x }
        let widths: [Double] = row.map(\.w).sorted()
        let typical: Double = widths[widths.count / 2]
        for (a, b) in zip(row, row.dropFirst()) where b.x - (a.x + a.w) > s.lineUpGap * typical {
            return false
        }
        return true
    }

    /// Something big that stands out, too big to be a compact focus but not the whole photo: a building.
    static func bigObject(_ d: Detections, settings s: AnalysisSettings) -> Detections.Thing? {
        guard d.text.isEmpty, d.lines.isEmpty else { return nil }
        let big = d.objects.filter { o in
            let area: Double = o.w * o.h
            return (o.w > s.objectWidth || area > s.objectArea.upperBound) && area <= s.bigArea && o.confidence >= s.bigConfidence
        }.max { $0.confidence < $1.confidence }
        guard let big else { return nil }
        if let compact = mainObject(d, settings: s), big.confidence < s.bigOver * compact.confidence { return nil }
        return big
    }

    /// The object that stands out most, if one is compact enough to be a subject.
    static func mainObject(_ d: Detections, settings s: AnalysisSettings) -> Detections.Thing? {
        let candidates = d.objects.filter { o in
            let area: Double = o.w * o.h
            return o.w <= s.objectWidth && s.objectArea.contains(area)
        }
        let e: Double = s.objectEdge
        let inside = candidates.filter { o in o.x >= e && o.y >= e && o.x + o.w <= 1 - e && o.y + o.h <= 1 - e }
        var best: Detections.Thing?
        for o in inside.isEmpty ? candidates : inside {
            guard let b = best else {
                best = o
                continue
            }
            let score: Double = o.confidence * (o.w * o.h).squareRoot()
            let bestScore: Double = b.confidence * (b.w * b.h).squareRoot()
            if score > bestScore { best = o }
        }
        return best
    }

    /// Another object that stands out much as the main one does, near enough for both to be on the screen (feedback
    /// #181: a ship and the crowd beside it; #184: two of the same thing). Nil if there's none, or if there are more.
    static func second(_ o: Detections.Thing, _ photo: Photo, _ d: Detections, settings s: AnalysisSettings) -> Detections.Thing? {
        func score(_ t: Detections.Thing) -> Double { t.confidence * (t.w * t.h).squareRoot() }
        let others = d.objects.filter { $0 != o && $0.confidence >= s.pairSure && $0.w <= s.objectWidth && score($0) >= s.pairLike * score(o) }
        guard o.confidence >= s.pairSure, others.count == 1, let t = others.first, photo.width > 0, photo.height > 0 else { return nil }
        let across: Double = max(o.x + o.w, t.x + t.w) - min(o.x, t.x)
        return across * photo.width <= s.pairWide * photo.height ? t : nil
    }

    // MARK: - What a person shows, and the room above their head

    private static let showWords = Pattern(
        #"^(?:(?!\b(?:photos?|images?|pictures?|files?|videos?|screenshots?|maps?|charts?|graphics?|illustrations?)\b).){0,90}?\b(holds|holding|shows|showing|displays|displaying|presents|presenting|carries|carrying)\b"#,
        [.caseInsensitive])

    /// The word in a caption that says its first-named person is showing or holding something up ("… shows a quilt
    /// her mother made"), if any. Not "This photo shows …".
    public static func captionShows(_ caption: String) -> String? {
        guard let m = showWords.firstMatch(caption), m.numberOfRanges > 1 else { return nil }
        return (caption as NSString).substring(with: m.range(at: 1)).lowercased()
    }

    /// One person showing something, the caption says: what they hold is part of the subject, so the photo is
    /// centered between their face and the middle of all of them, what they hold included (the body finder
    /// takes it in), and not on their face alone (the owner, Dec. 6, 2026, feedback #50).
    static func showing(_ p: inout Photo, main: Face, _ bodies: [Detections.Thing], why: inout [String]) {
        guard p.solo, let word = captionShows(p.caption), let body = around(main, bodies) else { return }
        let middle: Double = body.x + body.w / 2
        guard abs(middle - main.midX) > 0.05 else { return }
        let x: Double = (main.midX + middle) / 2
        p.anchorX = x
        p.mainX = x
        why.append("the caption says the person \(word) something: centered between their face and all of them "
                   + "(x \(f2(x)), what they hold included)")
    }

    /// The left and right of the head a face is on, from the outline of the people in the photo (`mask`, 0 to 255, row
    /// by row from the top): the widest the outline is around the face's middle, from the hair to the eyes and ears. Lower
    /// down, a shoulder can be beside the jaw (someone leaning), and counted as the head's. Nil if the face isn't in the outline, or if it goes on past where a head could (someone beside
    /// them, a raised arm).
    public static func headSpan(mask: [UInt8], columns: Int, rows: Int, face: Detections.Face) -> [Double]? {
        guard columns > 1, rows > 1, mask.count >= columns * rows else { return nil }
        let W = Double(columns), H = Double(rows)
        let middle: Int = min(columns - 1, max(0, Int(face.midX * W)))
        let first: Int = max(0, Int((face.y - 0.3 * face.h) * H))
        let last: Int = min(rows - 1, Int((face.y + 0.4 * face.h) * H))
        guard first <= last else { return nil }
        var left = columns, right = -1
        for y in first...last where mask[y * columns + middle] >= 128 {
            var a = middle, b = middle
            while a > 0, mask[y * columns + a - 1] >= 128 { a -= 1 }
            while b < columns - 1, mask[y * columns + b + 1] >= 128 { b += 1 }
            left = min(left, a)
            right = max(right, b)
        }
        guard right >= left else { return nil }
        let x0: Double = min(face.x, Double(left) / W), x1: Double = max(face.x + face.w, Double(right + 1) / W)
        guard face.x - x0 <= 0.75 * face.w, x1 - face.x - face.w <= 0.75 * face.w else { return nil }
        return [max(0, x0), min(1, x1)]
    }

    /// The body the person with this face belongs to: the smallest that holds the face's middle.
    static func around(_ f: Face, _ bodies: [Detections.Thing]) -> Detections.Thing? {
        bodies.filter { b in
            f.midX >= b.x && f.midX <= b.x + b.w && f.midY >= b.y && f.midY <= b.y + b.h
        }.min { $0.w * $0.h < $1.w * $1.h }
    }

    /// The top of a person's head: the top of their body (the body finder takes in their hair), not more than
    /// most of a face above the face; with no body, half a face above it (the face finder's box starts at the
    /// brow). A head that reaches the photo's own top edge has that edge for its top (0): the photo is moved
    /// down so the edge is on the screen (feedback #80: it was left where it was, and the head was cut).
    static func headTop(_ f: Face, _ bodies: [Detections.Thing]) -> Double? {
        var top: Double = f.y - 0.45 * f.h
        if let b = around(f, bodies) {
            top = min(f.y, max(b.y, f.y - 0.8 * f.h))
        }
        return top >= 0.01 ? top : 0
    }

    // MARK: - Maps, charts and diagrams

    private static let graphicWords = Pattern(
        #"\b(map|chart|graph|graphics?|diagram|illustration|infographic|rendering|screenshot|book cover|cover art|poster|flyer|collage)\b|\bshown in (red|blue|green|yellow|orange|purple|pink|gr[ae]y|black|white)\b"#,
        [.caseInsensitive])

    /// A caption whose subject is people, not a person: it starts with them ("Visitors to …", "Hundreds of
    /// fans …", "People …").
    private static let crowdWords = Pattern(
        #"^\s*(?:[A-Za-z][a-z-]+\s+){0,2}?(?:(?:hundreds|dozens|thousands|scores|many|some|several|two|three|four|five|six|young|local|a (?:crowd|group|line|few) of|the)\s+(?:of\s+)?)?(people|visitors|residents|fans|students|shoppers|attendees|guests|spectators|volunteers|participants|families|children|kids|protesters|demonstrators|runners|skiers|skaters|dancers|customers|passengers|workers|crowds?|voters|supporters|revelers|mourners|travelers|commuters|patrons|diners|hikers|campers|parents|community members|partygoers|onlookers|audience members)\b"#,
        [.caseInsensitive])

    /// The people a caption is about, when it starts with them, after at most two words saying which ("Cannery
    /// workers", "Fish plant workers", feedback #141); nil otherwise.
    public static func captionCrowd(_ caption: String) -> String? {
        guard let m = crowdWords.firstMatch(caption), m.numberOfRanges > 1 else { return nil }
        return (caption as NSString).substring(with: m.range(at: 1))
    }

    /// Animals a caption may name, those the phone's animal finder doesn't know (it finds cats and dogs): Alaska's
    /// fish, wildlife and birds, and farm and sled animals. Singular and plural; not "fishing" or "fishermen".
    /// In lowercase only, so place and team names aren't animals ("Eagle River", "Moose Pass", "Bear Valley").
    private static let animalWords = Pattern(
        #"\b(king salmon|fish|salmon|sockeye|coho|burbot|halibut|trout|grayling|pike|whitefish|sheefish|cod|pollock|herring|eulachon|hooligan|smelt|lamprey|crabs?|moose|bears?|grizzl(?:y|ies)|caribou|reindeer|wol(?:f|ves)|fox(?:es)?|coyotes?|lynx(?:es)?|wolverines?|beavers?|otters?|porcupines?|hares?|squirrels?|marmots?|muskox(?:en)?|musk ox(?:en)?|bison|sheep|mountain goats?|goats?|deer|elk|whales?|belugas?|orcas?|seals?|sea lions?|walrus(?:es)?|eagles?|ravens?|owls?|hawks?|falcons?|ptarmigan|geese|goose|ducks?|swans?|puffins?|gulls?|birds?|chickens?|horses?|cows?(?!\s+(?:moose|caribou|elk|bison|muskox|whales?|belugas?|orcas?|seals?|walrus|sea lions?))|cattle|pigs?|llamas?|alpacas?|yaks?|sled dogs?)\b"#)

    /// The animal a caption names, if any: the first one, lowercased ("A burbot is seen …" → "burbot"). A caption
    /// that starts with one ("Salmon swim …") counts too, unless the next word is capitalized, a name ("Moose Pass").
    public static func captionAnimal(_ caption: String) -> String? {
        var text: String = caption
        let words = caption.split(separator: " ", maxSplits: 2)
        if words.count >= 2, words[1].first?.isLowercase == true, let first = text.first {
            text = first.lowercased() + text.dropFirst()
        }
        guard let m = animalWords.firstMatch(text), m.numberOfRanges > 1 else { return nil }
        return (text as NSString).substring(with: m.range(at: 1))
    }

    /// A caption that says the image is a photo of something on a screen ("appears on a computer monitor in this
    /// photo"): large type on the screen doesn't make it a cover or poster (feedback #132).
    private static let screenWords = Pattern(
        #"\bon (?:a|an|the|his|her|their|its)?\s*(?:computer |laptop |phone |smartphone |tablet |tv |television |video )?(?:screens?|monitors?|displays?|phones?|smartphones?|laptops?|tablets?)\b|\bin this (?:photo|image|picture)\b"#,
        [.caseInsensitive])

    public static func captionScreen(_ caption: String) -> String? {
        guard let m = screenWords.firstMatch(caption) else { return nil }
        return (caption as NSString).substring(with: m.range)
    }

    /// The word in a caption that says the image is a map, chart or diagram, if any. Nouns only: "charts a
    /// course" and "maps out" are verbs.
    public static func captionGraphic(_ caption: String) -> String? {
        guard let m = graphicWords.firstMatch(caption) else { return nil }
        return (caption as NSString).substring(with: m.range)
    }

    /// A map, chart, diagram or cover: the caption says so, there's large type across it, or there's text all
    /// over it (and no faces). Never with a person in focus or a person or animal to keep whole (`subject`): a
    /// sign behind them isn't a map (feedback #48: a dog by a sign).
    /// `signs`: it's a photo with signs all over it, and no one and nothing big standing out.
    static func graphic(_ p: Photo, _ d: Detections, subject: Bool, settings s: AnalysisSettings,
                        signs: inout Bool, why: inout [String]) -> Bool {
        guard !subject else { return false }
        if let word = captionGraphic(p.caption) {
            why.append("the caption says \"\(word)\": a map, chart, diagram or cover, shown whole")
            return true
        }
        let widest: Double = d.text.map { $0.w }.max() ?? 0
        let area: Double = d.text.map { $0.w * $0.h }.reduce(0, +)
        if widest >= s.typeWidth || area >= s.typeArea, let screen = captionScreen(p.caption) {
            why.append("large type across it, but the caption says \"\(screen)\": a photo of a screen, not a cover "
                       + "or poster")
            return false
        }
        if widest >= s.typeWidth || area >= s.typeArea {
            // A sign, or the day a photo was taken: neither is in a cover's or poster's caption.
            if let sign = captionSign(p.caption) ?? captionDate(p.caption) {
                why.append("large type across it, but the caption says \"\(sign)\": a photo of a sign or the like, not a "
                           + "cover, poster or graphic")
                return false
            }
            why.append("large type across it (a line \(percent(widest)) of the width, text over \(percent(area)) of it): "
                       + "a cover, poster or graphic, shown whole")
            return true
        }
        guard d.faces.isEmpty else { return false }
        // The text finder's pieces, and the lines the text reader found that aren't among them: a chart's labels
        // along its axis are often only found by the reader (the owner, Dec. 7, 2026, feedback #63).
        let found = d.text.filter { $0.h < 0.25 }
        let read = d.lines.filter { l in
            l.h < 0.25 && !found.contains { t in
                l.midX >= t.x && l.midX <= t.x + t.w && l.midY >= t.y && l.midY <= t.y + t.h
            }
        }
        let pieces = found + read
        guard pieces.count >= s.graphicText else { return false }
        var ninths = Set<Int>()
        for t in pieces {
            let column: Int = min(2, max(0, Int(t.midX * 3)))
            let row: Int = min(2, max(0, Int(t.midY * 3)))
            ninths.insert(row * 3 + column)
        }
        guard ninths.count >= s.graphicSpread else { return false }
        if let news = newsPhoto(p.caption, d, settings: s) {
            why.append("\(pieces.count) pieces of text spread over \(ninths.count) ninths of the image, but \(news): a "
                       + "photo with signs in it, not a map or chart")
            return false
        }
        if let said = captionDateline(p.caption).map({ "gives the day it was taken (\($0))" })
            ?? captionSign(p.caption).map({ "says \"\($0)\"" }) {
            why.append("\(pieces.count) pieces of text spread over \(ninths.count) ninths of the image, but the caption "
                       + "\(said): a photo with signs in it, not a map or chart")
            signs = true
            return false
        }
        why.append("\(pieces.count) pieces of text spread over \(ninths.count) ninths of the image: a map, chart or "
                   + "diagram, shown whole")
        return true
    }

    /// Why text all over an image doesn't make it a map or chart, if it doesn't: the caption is a news photo's (it
    /// says what day it was taken, or is about a crowd), and there's a person in it or something big standing out
    /// (feedback #155, #162: two news photos with signs in them had been shown whole, small, on black; the owner
    /// zoomed them to 95% and 86% of the size that fills the space).
    static func newsPhoto(_ caption: String, _ d: Detections, settings s: AnalysisSettings) -> String? {
        guard !d.bodies.isEmpty || d.objects.contains(where: { $0.confidence >= s.bigConfidence && $0.w * $0.h >= s.newsObject })
        else { return nil }
        let what: String = d.bodies.isEmpty ? "something big stands out" : "there's a person in it"
        if let m = weekday.firstMatch(caption) {
            return "\(what) and the caption says it was taken on a \((caption as NSString).substring(with: m.range))"
        }
        return captionCrowd(caption).map { "\(what) and the caption is about \($0)" }
    }

    private static let weekday = Pattern(#"\b(?:Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)day\b"#)
    private static let dateline = Pattern(
        #"\b(?:Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)day, (?:Jan|Feb|March|April|May|June|July|Aug|Sept?|Oct|Nov|Dec)[a-z]*\.? \d{1,2}, \d{4}\b"#)

    /// The full date in a news photo's caption, day of the week and all ("Sunday, June 7, 2026"): when it was taken.
    /// A chart's or cover's caption doesn't give one (feedback #172). Nil if there's none.
    public static func captionDateline(_ caption: String) -> String? {
        dateline.firstMatch(caption).map { (caption as NSString).substring(with: $0.range) }
    }

    private static let date = Pattern(
        #"\b(?:Jan|Feb|March|April|May|June|July|Aug|Sept?|Oct|Nov|Dec)[a-z]*\.? \d{1,2}, \d{4}\b"#)

    /// The date in a photo's caption, with or without the day of the week ("March 3, 2021"). Nil if there's none.
    static func captionDate(_ caption: String) -> String? {
        date.firstMatch(caption).map { (caption as NSString).substring(with: $0.range) }
    }

    /// Signs out in the world, as nouns: "a sign", "the large neon sign", "signs along the road", a billboard. Not "signs
    /// a bill", "signs of recovery" or "sign language".
    private static let signWords = Pattern(
        #"\b(?:an?|the|this|its|their|his|her|one|no) (?:[\w.’'-]+ ){0,3}?sign\b(?! language)|\bsigns\b(?= (?:for|at|on|in|outside|near|along|by|above|over|with|that|are|were|hang|point|direct|warn|mark|read|posted|displayed|seen)\b)(?! (?:on|in) (?:to|with|for)\b)|\b(?:signage|billboards?|marquees?)\b"#,
        [.caseInsensitive])

    /// The words in a caption that say it's a photo of a sign, if any (feedback #176: a sign outside an office, its big
    /// letters across the photo, was taken for a poster; the owner wants the two told apart).
    public static func captionSign(_ caption: String) -> String? {
        signWords.firstMatch(caption).map { (caption as NSString).substring(with: $0.range) }
    }

    /// The main face and the group around it (left to right), or nil for a scene.
    static func mainSubject(_ faces: [Face], settings s: AnalysisSettings, why: inout [String]) -> (main: Face, group: [Face])? {
        if faces.isEmpty {
            why.append("no faces")
            return nil
        }
        let candidates: [Face] = faces.filter { $0.midY <= s.lowFace }
        if candidates.isEmpty {
            why.append(count(faces.count, "face") + ", all low in the frame (people in the foreground): a scene")
            return nil
        }
        let sharpest: Double = faces.map(\.sharpness).max() ?? 0
        // The main subject: big, in focus, and clearly a face.
        func score(_ f: Face) -> Double { prominence(f, sharpest) }
        var main: Face = candidates[0]
        for f in candidates where score(f) > score(main) {
            main = f
        }
        let mw: Double = main.w
        let hs: Box = headAndShoulders(main)
        func behind(_ f: Face) -> Bool {
            let inside: Bool = f.x < hs.x1 && f.x + f.w > hs.x0 && f.y < hs.y1 && f.y + f.h > hs.y0
            return f.w < s.behindSize * mw && inside
        }
        var group: [Face] = []
        var left: [String] = []
        for f in candidates {
            if f == main {
                group.append(f)
            } else if f.w < s.groupSize * mw {
                continue
            } else if f.sharpness < s.groupSharp * main.sharpness {
                left.append("blurred")
            } else if cut(f, settings: s) {
                left.append("cut by the photo's side")
            } else if behind(f) {
                left.append("behind them")
            } else {
                group.append(f)
            }
        }
        // Someone in the foreground or cut by the photo's side is at the edge of the picture, not one of a crowd
        // (feedback #126: three people in a scene, with a face low at one side and one at the other's edge).
        let similar: Int = candidates.filter { $0.w >= 0.5 * mw && !cut($0, settings: s) }.count
        let found: String = count(faces.count, "face")
        if mw < s.smallFace {
            why.append("\(found), too small to frame on (the main one is \(percent(mw)) of the width): a scene")
            return nil
        }
        if similar >= s.crowdCount && mw < s.crowdFace {
            why.append("\(found): a crowd (\(similar) of similar size), framed as a scene")
            return nil
        }
        group.sort { $0.x < $1.x }
        var line: String = "\(found); the main subject is the biggest face in focus, at x \(f2(main.midX))"
        if !left.isEmpty {
            line += " (left out: " + left.joined(separator: ", ") + ")"
        }
        why.append(line)
        return (main, group)
    }

    /// All of the person a face belongs to, when the body finder didn't find them: the object that stands out around the
    /// face, the face small in it (feedback #182, #183).
    static func person(_ f: Face, _ d: Detections, settings s: AnalysisSettings) -> Detections.Thing? {
        guard around(f, d.bodies) == nil, let o = around(f, d.objects, settings: s),
              o.w <= s.personWide, f.h <= s.hiddenFace * o.h else { return nil }
        return o
    }

    /// The rest of a person whose body wasn't found, when what stands out is under their face (feedback #180: someone
    /// lying down, seen from above).
    static func below(_ f: Face, _ d: Detections, settings s: AnalysisSettings) -> Detections.Thing? {
        guard around(f, d.bodies) == nil else { return nil }
        return d.objects.filter { o in
            o.confidence >= s.belowSure && o.x <= f.midX && o.x + o.w >= f.midX && o.w >= 2 * f.w
                && o.y >= f.y + f.h && o.y <= f.y + (1 + s.belowGap) * f.h
        }.max { $0.confidence < $1.confidence }
    }

    /// The only person found whole, when the caption names one person and none of the faces found is theirs, with where
    /// their head would be: at the top of them, a standing person's size, in focus. Nil if they're small or cut by the photo's
    /// edge, or if the main face is too big to be behind or beside them.
    static func named(_ photo: Photo, _ d: Detections, main: Face, settings s: AnalysisSettings)
        -> (body: Detections.Thing, head: Face)? {
        // All of someone else is found around the face: that's the person named, and the body is a bystander's (#183).
        if let o = person(main, d, settings: s), let b = d.bodies.first, b.midX < o.x || b.midX > o.x + o.w { return nil }
        guard d.bodies.count == 1, let b = d.bodies.first, b.h >= s.hiddenPerson, b.w <= s.livingWide,
              b.x >= s.livingEdge, b.x + b.w <= 1 - s.livingEdge, main.h <= s.hiddenFace * b.h,
              !d.faces.contains(where: { around($0, [b]) != nil }) else { return nil }
        let h: Double = 0.115 * b.h
        let w: Double = min(b.w, photo.width > 0 && photo.height > 0 ? h * photo.height / photo.width : h)
        return (b, Face(x: b.midX - w / 2, y: b.y + 0.02 * b.h, w: w, h: h, confidence: b.confidence))
    }

    /// A photo of people: keep their heads and shoulders in view; center one person's face, or the group's
    /// middle (the framing centers the main person instead when the group is too wide for the screen).
    /// The main person, after what the caption says about who its subject is.
    @discardableResult
    static func subject(_ p: inout Photo, main: Face, group: [Face], names: [Named] = [], settings s: AnalysisSettings,
                        why: inout [String]) -> Face {
        var box: Box = headAndShoulders(group[0])
        for f in group.dropFirst() {
            let b: Box = headAndShoulders(f)
            box = (min(box.x0, b.x0), min(box.y0, b.y0), max(box.x1, b.x1), max(box.y1, b.y1))
        }
        p.kind = .subject
        p.solo = group.count == 1
        p.roi = padded(box, s.pad)
        if p.solo {
            p.anchorX = main.midX
            p.anchorY = main.midY
            why.append("one person in focus: centered on their face")
        } else {
            let x0: Double = group.map(\.x).min() ?? main.x
            let x1: Double = group.map { $0.x + $0.w }.max() ?? main.x + main.w
            let ys: Double = group.map(\.midY).reduce(0, +)
            p.anchorX = (x0 + x1) / 2
            p.anchorY = ys / Double(group.count)
            why.append("a group of \(group.count) in focus side by side: centered on the group, or on the main "
                       + "person if the group is too wide for the screen")
        }
        let x0: Double = group.map(\.x).min() ?? main.x
        let x1: Double = group.map { $0.x + $0.w }.max() ?? main.x + main.w
        p.groupWidth = p.solo ? 0 : x1 - x0
        p.mainX = main.midX
        p.mainY = main.midY
        // The caption names its subject first and often says where they stand.
        guard group.count >= 2, let first = captionSubject(p.caption, names, group) else { return main }
        let named: Face = first.face
        if named == main { return main }
        if main.w > s.captionTie * named.w {
            why.append("the caption \(first.how), but the photo's main subject is clearly bigger: it stays the main person")
            return main
        }
        p.mainX = named.midX
        p.mainY = named.midY
        why.append("the caption \(first.how): they're the main person")
        return named
    }

    /// The face of the person the caption names first, if it says which it is, and how it says so: the place it
    /// gives them ("Jane Doe, left, …"); the side it reads its people out from ("From left, Jane Doe, …"); or,
    /// when it puts someone else it names at one end of the group ("… Pat Example is at right"), the clearest
    /// face that isn't there (feedback #67).
    static func captionSubject(_ caption: String, _ names: [Named], _ group: [Face]) -> (face: Face, how: String)? {
        guard let left = group.first, let right = group.last else { return nil }
        if let place = captionPlace(caption) {
            let i: Int = place.hasSuffix("left") ? 0 : place.hasSuffix("right") ? group.count - 1 : group.count / 2
            return (group[i], "places its first-named person at \(place)")
        }
        guard names.count >= 2 else { return nil }
        if let side = captionOrder(caption) {
            return (side == "left" ? left : right, "names its people from the \(side), its subject first")
        }
        let places: [String] = names.dropFirst().compactMap(\.place)
        var rest: [Face] = group
        if places.contains(where: { $0.hasSuffix("left") }) { rest.removeAll { $0 == left } }
        if places.contains(where: { $0.hasSuffix("right") }) { rest.removeAll { $0 == right } }
        guard rest.count < group.count, let place = places.first else { return nil }
        let sharpest: Double = group.map(\.sharpness).max() ?? 0
        guard let best = rest.max(by: { prominence($0, sharpest) < prominence($1, sharpest) }) else { return nil }
        return (best, "puts another person it names at \(place), so its subject is someone else")
    }

    /// As many of the clearest faces as the caption names people, the main one first: faces near the main
    /// one's size (`headShare`), not low in the frame and not badly blurred. None if it names fewer than two.
    static func namedFaces(_ n: Int, _ faces: [Face], main: Face, settings s: AnalysisSettings) -> [Face] {
        guard n >= 2 else { return [] }
        let sharpest: Double = faces.map(\.sharpness).max() ?? 0
        let others: [Face] = faces.filter { f in
            f != main && f.midY <= s.lowFace && f.w >= s.headShare * main.w && f.sharpness >= s.blurredFace
        }.sorted { prominence($0, sharpest) > prominence($1, sharpest) }
        return [main] + others.prefix(n - 1)
    }

    /// People in a scene: two or more faces in focus (not badly blurred, not low in the frame), each at least
    /// `headShare` as wide as the widest of them; nil otherwise.
    static func scenePeople(_ faces: [Face], settings s: AnalysisSettings) -> [Face]? {
        let clear: [Face] = faces.filter { $0.sharpness >= s.blurredFace && $0.midY <= s.lowFace }
        guard let widest = clear.map(\.w).max() else { return nil }
        let people: [Face] = clear.filter { $0.w >= s.headShare * widest }
        return people.count >= 2 ? people : nil
    }

    /// Whether a face is cut by the photo's left or right side (within `livingEdge`).
    static func cut(_ f: Face, settings s: AnalysisSettings) -> Bool {
        f.x < s.livingEdge || f.x + f.w > 1 - s.livingEdge
    }

    /// How much a face is the photo's subject: big, in focus (against the sharpest face) and clearly a face.
    static func prominence(_ f: Face, _ sharpest: Double) -> Double {
        let rel: Double = sharpest > 0 ? f.sharpness / sharpest : 1
        return f.w * rel.squareRoot() * f.confidence
    }

    /// Whether the phone made a map of where the eye goes.
    static func hasEyeMap(_ d: Detections) -> Bool {
        d.columns > 1 && d.rows > 1 && d.saliency.count == d.columns * d.rows
    }

    /// No one to frame on: keep where the eye goes, at the scene's breadth; a texture fills the screen.
    /// Where a crowd is (at least `crowdCount` faces): the middle 80% of their faces across and down, with a
    /// face's width at the sides and room for their bodies below. Nil with fewer faces.
    static func crowdBox(_ faces: [Face], settings s: AnalysisSettings) -> Box? {
        guard faces.count >= s.crowdCount else { return nil }
        func trimmed(_ values: [Double]) -> (Double, Double) {
            let v = values.sorted()
            let cut: Int = Int((Double(v.count) * 0.1).rounded(.down))
            return (v[cut], v[v.count - 1 - cut])
        }
        let (x0, x1) = trimmed(faces.map(\.midX)), (y0, y1) = trimmed(faces.map(\.midY))
        let fw: Double = faces.map(\.w).sorted()[faces.count / 2], fh: Double = faces.map(\.h).sorted()[faces.count / 2]
        return (max(0, x0 - fw), max(0, y0 - fh), min(1, x1 + fw), min(1, y1 + 2 * fh))
    }

    static func scene(_ p: inout Photo, _ d: Detections, settings s: AnalysisSettings, why: inout [String]) {
        p.kind = .scene
        p.solo = false
        p.groupWidth = 0
        if let r = sceneRegion(d, settings: s) {
            if r.background {
                why.append("a person out of focus (a badly blurred face) is in the background: where the eye goes is "
                           + "found without them, on what else stands out (x \(f2(r.fx)))")
            }
            p.roi = padded(r.box, s.pad)
            p.anchorX = r.fx
            p.anchorY = r.fy
            p.mainX = r.fx
            p.mainY = r.fy
            why.append("the eye goes to x \(f2(r.box.x0))–\(f2(r.box.x1)), y \(f2(r.box.y0))–\(f2(r.box.y1)) "
                       + "(widened to keep the scene's breadth)")
        } else {
            p.roi = [0.15, 0.15, 0.85, 0.85]
            p.anchorX = nil
            p.anchorY = nil
            why.append("no map of where the eye goes: the middle 70%")
        }
        if let t = texture(d.edges) {
            p.fill = t.spread <= s.textureSpread && t.edges >= s.textureEdges
            let measures: String = "spread \(f2(t.spread)), edges \(percent(t.edges))"
            why.append(p.fill ? "detail spread evenly (\(measures)): a texture, it fills the screen"
                              : "not a texture (\(measures))")
        }
    }

    // MARK: - Caption

    private static let captionBreak = Pattern(#"\b(?:and|with|joins|joined|including|as|while|after|during|at|in)\b"#)
    private static let captionWhere = Pattern(#"(?:,|\()\s*(far left|left|far right|right|center)\s*(?:,|\))"#)

    /// Where the caption's first-named person stands: "Brooke Rollins, left, is joined by …" gives "left". Only
    /// a place given before "and", "with", "joined", "including" … counts, so "Anthony Porter leads a group
    /// including Edgar Vera (left)" gives none.
    public static func captionPlace(_ caption: String) -> String? {
        let ns = caption as NSString
        var first: String = caption
        if let m = captionBreak.firstMatch(caption) {
            first = ns.substring(to: m.range.location)
        }
        guard let m = captionWhere.firstMatch(first), m.numberOfRanges > 1 else { return nil }
        return (first as NSString).substring(with: m.range(at: 1))
    }

    /// The caption's first-named person, given a place, and another person after "and", the two the subject of
    /// what follows: "Pat Example of Made-Up Town, left, and Lee Sample of Other Town wrestled …" (feedback #146).
    public static func captionPair(_ caption: String) -> Bool {
        let ns = caption as NSString
        guard let br = captionBreak.firstMatch(caption), ns.substring(with: br.range) == "and" else { return false }
        let first = ns.substring(to: br.range.location)
        guard let m = captionWhere.firstMatch(first) else { return false }
        // The place ends where "and" starts: "…, left, and …" or "… (left) and …".
        let rest = (first as NSString).substring(from: m.range.location + m.range.length)
        return rest.trimmingCharacters(in: .whitespaces).isEmpty
    }

    // MARK: - Scenes

    /// Where the eye goes, as a box (from `sceneTail` to 1 - `sceneTail` of the map's weight each way, widened to
    /// the scene's breadth) and its middle (half the weight each way).
    static func sceneRegion(_ d: Detections, settings s: AnalysisSettings)
        -> (box: Box, fx: Double, fy: Double, background: Bool, found: Box)? {
        let c: Int = d.columns, r: Int = d.rows
        guard c > 1, r > 1, d.saliency.count == c * r else { return nil }
        var map: [Double] = blur(d.saliency, columns: c, rows: r)
        // A person out of focus is in the background (feedback #21): the hot spot they're in doesn't count, if
        // something else stands out (the owner, Dec. 6, 2026, feedback #37: the subject in focus, not a blurred
        // figure behind them). The eye goes to the middle of what's left.
        var focus: (x: Double, y: Double)?
        let blurred: [Int] = d.faces.filter { $0.sharpness < s.blurredFace }.map { f in
            min(r - 1, max(0, Int(f.midY * Double(r)))) * c + min(c - 1, max(0, Int(f.midX * Double(c))))
        }
        if !blurred.isEmpty {
            let all: [[Int]] = spots(map, columns: c, rows: r, share: s.spotShare)
            let behind: [[Int]] = all.filter { spot in blurred.contains { spot.contains($0) } }
            let rest: [[Int]] = all.filter { spot in !blurred.contains { spot.contains($0) } }
            if !behind.isEmpty, !rest.isEmpty {
                for i in behind.joined() { map[i] = 0 }
                var total: Double = 0, sx: Double = 0, sy: Double = 0
                for i in rest.joined() {
                    total += map[i]
                    sx += map[i] * (Double(i % c) + 0.5) / Double(c)
                    sy += map[i] * (Double(i / c) + 0.5) / Double(r)
                }
                if total > 0 { focus = (sx / total, sy / total) }
            }
        }
        // Only what stands out: the map less its median.
        let median: Double = map.sorted()[map.count / 2]
        map = map.map { max($0 - median, 0) }
        var cols = [Double](repeating: 0, count: c)
        var rows = [Double](repeating: 0, count: r)
        for y in 0..<r {
            for x in 0..<c {
                let v: Double = map[y * c + x]
                cols[x] += v
                rows[y] += v
            }
        }
        guard let xs = spread(cols, tail: s.sceneTail), let ys = spread(rows, tail: s.sceneTail) else { return nil }
        let (x0, x1) = widen(xs.lo, xs.hi, to: s.sceneWidth)
        let (y0, y1) = widen(ys.lo, ys.hi, to: s.sceneHeight)
        return ((x0, y0, x1, y1), focus?.x ?? xs.mid, focus?.y ?? ys.mid, focus != nil, (xs.lo, ys.lo, xs.hi, ys.hi))
    }

    /// The map's hot spots: the places where it's at least `share` of its hottest, each as the cells it covers
    /// (indexes into the map), the hottest first.
    static func spots(_ map: [Double], columns c: Int, rows r: Int, share: Double) -> [[Int]] {
        guard let top = map.max(), top > 0, map.count == c * r else { return [] }
        let floor: Double = share * top
        var seen = [Bool](repeating: false, count: map.count)
        var out: [[Int]] = []
        for start in map.indices.sorted(by: { map[$0] > map[$1] }) {
            if map[start] < floor { break }
            if seen[start] { continue }
            seen[start] = true
            var cells: [Int] = []
            var stack: [Int] = [start]
            while let i = stack.popLast() {
                cells.append(i)
                let x: Int = i % c, y: Int = i / c
                for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && nx < c && ny >= 0 && ny < r {
                    let j: Int = ny * c + nx
                    if !seen[j], map[j] >= floor {
                        seen[j] = true
                        stack.append(j)
                    }
                }
            }
            out.append(cells)
        }
        return out
    }

    /// The box around a hot spot's cells, as fractions of the photo.
    static func box(_ cells: [Int], columns c: Int, rows r: Int) -> Box {
        let xs: [Int] = cells.map { $0 % c }, ys: [Int] = cells.map { $0 / c }
        return (Double(xs.min() ?? 0) / Double(c), Double(ys.min() ?? 0) / Double(r),
                Double((xs.max() ?? 0) + 1) / Double(c), Double((ys.max() ?? 0) + 1) / Double(r))
    }

    /// Where a line of weights holds its middle (from `tail` to 1 - `tail` of the total) and its half point,
    /// as fractions of the line.
    static func spread(_ weights: [Double], tail: Double) -> (lo: Double, hi: Double, mid: Double)? {
        let total: Double = weights.reduce(0, +)
        guard total > 0 else { return nil }
        let n = Double(weights.count)
        var sum: Double = 0
        var lo: Double?, hi: Double?, mid: Double?
        for (i, w) in weights.enumerated() {
            sum += w
            let at: Double = sum / total
            if lo == nil, at >= tail { lo = Double(i) / n }
            if mid == nil, at >= 0.5 { mid = (Double(i) + 0.5) / n }
            if hi == nil, at >= 1 - tail { hi = (Double(i) + 1) / n }
        }
        return (lo ?? 0, hi ?? 1, mid ?? 0.5)
    }

    /// At least `length` long, about the same middle, inside 0–1.
    static func widen(_ lo: Double, _ hi: Double, to length: Double) -> (Double, Double) {
        let middle: Double = (lo + hi) / 2
        let l: Double = max(hi - lo, length)
        var a: Double = middle - l / 2, b: Double = middle + l / 2
        if a < 0 {
            b -= a
            a = 0
        }
        if b > 1 {
            a -= b - 1
            b = 1
        }
        return (max(a, 0), min(b, 1))
    }

    /// A light blur of the map (each cell with its neighbours), so a single hot cell doesn't decide.
    static func blur(_ map: [Double], columns c: Int, rows r: Int) -> [Double] {
        var out = [Double](repeating: 0, count: map.count)
        for y in 0..<r {
            for x in 0..<c {
                var sum: Double = 0
                var n: Double = 0
                for dy in -1...1 {
                    for dx in -1...1 {
                        let yy: Int = y + dy, xx: Int = x + dx
                        if yy >= 0, yy < r, xx >= 0, xx < c {
                            let weight: Double = (dx == 0 ? 2 : 1) * (dy == 0 ? 2 : 1)
                            sum += weight * map[yy * c + xx]
                            n += weight
                        }
                    }
                }
                out[y * c + x] = sum / n
            }
        }
        return out
    }

    /// How evenly detail is spread over the grid (standard deviation over mean), and how much there is.
    static func texture(_ edges: [Double]) -> (spread: Double, edges: Double)? {
        guard edges.count >= 4 else { return nil }
        let n = Double(edges.count)
        let mean: Double = edges.reduce(0, +) / n
        guard mean > 0 else { return (9, 0) }
        let variance: Double = edges.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / n
        return (variance.squareRoot() / mean, mean)
    }

    // MARK: - Measures the phone takes (pure, so they're tested here)

    /// Detail in a square grey picture (a face scaled to `size` by `size`): the variance of its Laplacian. Big
    /// and small faces are measured the same way because both are scaled to the same size first.
    public static func sharpness(gray: [UInt8], size n: Int) -> Double {
        guard n >= 3, gray.count >= n * n else { return 0 }
        var sum: Double = 0, squares: Double = 0, count: Double = 0
        for y in 1..<(n - 1) {
            for x in 1..<(n - 1) {
                let i: Int = y * n + x
                let around: Double = Double(gray[i - n]) + Double(gray[i + n]) + Double(gray[i - 1]) + Double(gray[i + 1])
                let l: Double = around - 4 * Double(gray[i])
                sum += l
                squares += l * l
                count += 1
            }
        }
        let mean: Double = sum / count
        return squares / count - mean * mean
    }

    /// The share of edge pixels (a strong change in brightness: Sobel, |gx| + |gy| over `threshold`) in each
    /// cell of a `columns` by `rows` grid over a grey picture, row by row.
    public static func edgeGrid(gray: [UInt8], width w: Int, height h: Int, columns: Int = 6, rows: Int = 4,
                                threshold: Double = 160) -> [Double] {
        guard w >= 3, h >= 3, gray.count >= w * h, columns > 0, rows > 0 else { return [] }
        var hits = [Double](repeating: 0, count: columns * rows)
        var totals = [Double](repeating: 0, count: columns * rows)
        func g(_ x: Int, _ y: Int) -> Double { Double(gray[y * w + x]) }
        for y in 1..<(h - 1) {
            for x in 1..<(w - 1) {
                let right: Double = g(x + 1, y - 1) + 2 * g(x + 1, y) + g(x + 1, y + 1)
                let left: Double = g(x - 1, y - 1) + 2 * g(x - 1, y) + g(x - 1, y + 1)
                let below: Double = g(x - 1, y + 1) + 2 * g(x, y + 1) + g(x + 1, y + 1)
                let above: Double = g(x - 1, y - 1) + 2 * g(x, y - 1) + g(x + 1, y - 1)
                let magnitude: Double = abs(right - left) + abs(below - above)
                let cell: Int = min(rows - 1, y * rows / h) * columns + min(columns - 1, x * columns / w)
                totals[cell] += 1
                if magnitude > threshold { hits[cell] += 1 }
            }
        }
        return zip(hits, totals).map { $0.1 > 0 ? $0.0 / $0.1 : 0 }
    }

    /// The picture inside plain bars that are part of the file (a photo padded to another shape, feedback #11):
    /// columns at both the left and the right, or rows at both the top and the bottom, that are one flat colour
    /// from end to end (a standard deviation of at most `tolerance`), the same colour on both sides, each at
    /// least `minBar` of the width (or height). Nil if there are none, or if the picture inside would be under
    /// `minContent` of the photo either way. [left, top, right, bottom] fractions, a pixel in from the bars.
    public static func padding(gray: [UInt8], width w: Int, height h: Int, tolerance: Double = 3.5,
                               minBar: Double = 0.02, minContent: Double = 0.3) -> [Double]? {
        guard w >= 8, h >= 8, gray.count >= w * h else { return nil }
        typealias Line = (mean: Double, sd: Double)
        func stats(_ values: [Double]) -> Line {
            let n: Double = Double(max(1, values.count))
            let mean: Double = values.reduce(0, +) / n
            let variance: Double = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / n
            return (mean, variance.squareRoot())
        }
        func column(_ x: Int, _ y0: Int, _ y1: Int) -> Line { stats((y0..<y1).map { Double(gray[$0 * w + x]) }) }
        func row(_ y: Int, _ x0: Int, _ x1: Int) -> Line { stats((x0..<x1).map { Double(gray[y * w + $0]) }) }
        // How many lines from one end are plain and the colour of the first, and that colour.
        func run(_ order: [Int], _ line: (Int) -> Line) -> (count: Int, color: Double) {
            guard let first = order.first else { return (0, 0) }
            let a: Line = line(first)
            guard a.sd <= tolerance else { return (0, 0) }
            var n = 0
            for i in order {
                let b: Line = line(i)
                guard b.sd <= tolerance, abs(b.mean - a.mean) <= 2 * tolerance else { break }
                n += 1
            }
            return (n, a.mean)
        }
        func paired(_ a: (count: Int, color: Double), _ b: (count: Int, color: Double), _ side: Int) -> Bool {
            let least: Int = max(1, Int((minBar * Double(side)).rounded(.up)))
            return a.count >= least && b.count >= least && abs(a.color - b.color) <= 4 * tolerance
                && a.count + b.count + 4 < side
        }
        var x0 = 0, x1 = w, y0 = 0, y1 = h
        let left = run(Array(0..<w)) { column($0, 0, h) }
        let right = run(Array((0..<w).reversed())) { column($0, 0, h) }
        if paired(left, right, w) {
            x0 = left.count + 1
            x1 = w - right.count - 1
        }
        let top = run(Array(0..<h)) { row($0, x0, x1) }
        let bottom = run(Array((0..<h).reversed())) { row($0, x0, x1) }
        if paired(top, bottom, h) {
            y0 = top.count + 1
            y1 = h - bottom.count - 1
        }
        guard x0 > 0 || y0 > 0 else { return nil }
        guard Double(x1 - x0) >= minContent * Double(w), Double(y1 - y0) >= minContent * Double(h) else { return nil }
        let W = Double(w), H = Double(h)
        return [Double(x0) / W, Double(y0) / H, Double(x1) / W, Double(y1) / H]
    }

    /// Where a photo is pictures put side by side (a grid of portraits): the picture each big face is in.
    /// Toward each face beside, above or below it, it ends at the clearest seam between the two faces (a column
    /// or row where the picture changes by `jump` or more on at least `seamShare` of the lines across; of seams
    /// nearly as clear, the one nearest the face, so a gutter between pictures is left out), or halfway to that
    /// face if there's no seam; toward a side with no face, at the photo's edge. Faces narrower than `minFace`
    /// of the width get none, and so does a photo with fewer than two of them.
    public static func cells(gray: [UInt8], width w: Int, height h: Int, faces: [Detections.Face],
                             minFace: Double = 0.08, jump: Double = 24, seamShare: Double = 0.5) -> [Detections.Thing] {
        guard w >= 8, h >= 8, gray.count >= w * h else { return [] }
        let big: [Int] = faces.indices.filter { faces[$0].w >= minFace }
        guard big.count >= 2 else { return [] }
        let W = Double(w), H = Double(h)
        func g(_ x: Int, _ y: Int) -> Double { Double(gray[y * w + x]) }
        func px(_ v: Double, _ n: Int) -> Int { min(n, max(0, Int((v * Double(n)).rounded()))) }
        // How sharply the picture changes between column x and x + 1 (two pixels each side: a resized photo's
        // seam is soft), over rows y0..<y1: the share of them where it changes by `jump` or more.
        func columnSeam(_ x: Int, _ y0: Int, _ y1: Int) -> Double {
            guard x >= 1, x + 2 < w, y1 > y0 else { return 0 }
            var hits = 0
            for y in y0..<y1 {
                let before: Double = (g(x - 1, y) + g(x, y)) / 2
                let after: Double = (g(x + 1, y) + g(x + 2, y)) / 2
                if abs(after - before) >= jump { hits += 1 }
            }
            return Double(hits) / Double(y1 - y0)
        }
        func rowSeam(_ y: Int, _ x0: Int, _ x1: Int) -> Double {
            guard y >= 1, y + 2 < h, x1 > x0 else { return 0 }
            var hits = 0
            for x in x0..<x1 {
                let before: Double = (g(x, y - 1) + g(x, y)) / 2
                let after: Double = (g(x, y + 1) + g(x, y + 2)) / 2
                if abs(after - before) >= jump { hits += 1 }
            }
            return Double(hits) / Double(x1 - x0)
        }
        // The seam between lines a..<b, the line after which the picture changes, and how clear it is.
        func seam(_ a: Int, _ b: Int, toward: Int, _ score: (Int) -> Double) -> (at: Int, score: Double)? {
            guard b > a else { return nil }
            let scores: [(at: Int, score: Double)] = (a..<b).map { ($0, score($0)) }
            let top: Double = scores.map(\.score).max() ?? 0
            guard top >= seamShare else { return nil }
            var best: (at: Int, score: Double)?
            for s in scores where s.score >= 0.9 * top {
                if let kept = best, abs(kept.at - toward) <= abs(s.at - toward) { continue }
                best = s
            }
            return best
        }
        var out: [Detections.Thing] = []
        for i in big {
            let f = faces[i]
            let others: [Detections.Face] = big.filter { $0 != i }.map { faces[$0] }
            var weakest: Double = 1
            // Beside it: the faces in its row, over the rows of its head and shoulders.
            let bandTop: Int = px(f.y - 0.3 * f.h, h), bandBottom: Int = px(f.y + 1.6 * f.h, h)
            let row: [Detections.Face] = others.filter { $0.y < f.y + f.h && f.y < $0.y + $0.h }
            var x0 = 0, x1 = w
            if let l = row.filter({ $0.x + $0.w <= f.x }).max(by: { $0.x + $0.w < $1.x + $1.w }) {
                let a: Int = px(l.x + l.w, w), b: Int = px(f.x, w)
                if let s = seam(a, b, toward: b, { columnSeam($0, bandTop, bandBottom) }) {
                    x0 = s.at + 1
                    weakest = min(weakest, s.score)
                } else {
                    x0 = (a + b) / 2
                    weakest = 0
                }
            }
            if let r = row.filter({ $0.x >= f.x + f.w }).min(by: { $0.x < $1.x }) {
                let a: Int = px(f.x + f.w, w), b: Int = px(r.x, w)
                if let s = seam(a, b, toward: a, { columnSeam($0, bandTop, bandBottom) }) {
                    x1 = s.at + 1
                    weakest = min(weakest, s.score)
                } else {
                    x1 = (a + b) / 2
                    weakest = 0
                }
            }
            // Above and below: the faces over its picture's columns. The seam above is over its hair, the one
            // below under its chin.
            let colA: Int = min(x1 - 1, x0 + 2), colB: Int = max(colA + 1, x1 - 2)
            let column: [Detections.Face] = others.filter { Double(x0) / W < $0.x + $0.w && $0.x < Double(x1) / W }
            var y0 = 0, y1 = h
            if let u = column.filter({ $0.y + $0.h <= f.y }).max(by: { $0.y + $0.h < $1.y + $1.h }) {
                let a: Int = px(u.y + u.h, h)
                let b: Int = max(a + 1, px(f.y - 0.25 * f.h, h))
                if let s = seam(a, b, toward: b, { rowSeam($0, colA, colB) }) {
                    y0 = s.at + 1
                    weakest = min(weakest, s.score)
                } else {
                    y0 = (a + b) / 2
                    weakest = 0
                }
            }
            if let d = column.filter({ $0.y >= f.y + f.h }).min(by: { $0.y < $1.y }) {
                var a: Int = px(f.y + 1.3 * f.h, h), b: Int = px(d.y - 0.25 * d.h, h)
                if b <= a {
                    a = px(f.y + f.h, h)
                    b = px(d.y, h)
                }
                if let s = seam(a, b, toward: a, { rowSeam($0, colA, colB) }) {
                    y1 = s.at + 1
                    weakest = min(weakest, s.score)
                } else {
                    y1 = (a + b) / 2
                    weakest = 0
                }
            }
            guard x1 > x0, y1 > y0 else { continue }
            out.append(Detections.Thing(x: Double(x0) / W, y: Double(y0) / H, w: Double(x1 - x0) / W,
                                        h: Double(y1 - y0) / H, confidence: weakest, label: "face \(i)"))
        }
        return out
    }

    // MARK: - Helpers

    /// A face's head and shoulders: the part of a person to keep in view.
    static func headAndShoulders(_ f: Face) -> Box {
        (f.x - 0.7 * f.w, f.y - 0.5 * f.h, f.x + 1.7 * f.w, f.y + 2.2 * f.h)
    }

    static func union(_ a: Box?, _ b: Box) -> Box {
        guard let a else { return b }
        return (min(a.x0, b.x0), min(a.y0, b.y0), max(a.x1, b.x1), max(a.y1, b.y1))
    }

    static func padded(_ b: Box, _ pad: Double) -> [Double] {
        [max(0, b.x0 - pad), max(0, b.y0 - pad), min(1, b.x1 + pad), min(1, b.y1 + pad)]
    }

    static func count(_ n: Int, _ thing: String) -> String { n == 1 ? "1 \(thing)" : "\(n) \(thing)s" }

    static func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

    static func f2(_ v: Double) -> String { String(format: "%.2f", v) }
}
