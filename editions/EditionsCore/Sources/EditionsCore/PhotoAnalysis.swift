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

        public init(x: Double, y: Double, w: Double, h: Double, confidence: Double = 1, sharpness: Double = 100) {
            self.x = x
            self.y = y
            self.w = w
            self.h = h
            self.confidence = confidence
            self.sharpness = sharpness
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

    public init(faces: [Face] = [], saliency: [Double] = [], columns: Int = 0, rows: Int = 0, edges: [Double] = []) {
        self.faces = faces
        self.saliency = saliency
        self.columns = columns
        self.rows = rows
        self.edges = edges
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
    /// `crowdFace` (fraction of the width). Framed as a scene.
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
    /// A texture (a city from the air, a crowd) can fill the screen: detail spread evenly over the photo (its
    /// spread between grid cells, standard deviation over mean, at most `textureSpread`) and enough of it (at
    /// least `textureEdges` of the pixels are edges).
    public var textureSpread = 0.27
    public var textureEdges = 0.12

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
    public static func analyze(_ photo: Photo, _ d: Detections, settings s: AnalysisSettings = .standard) -> Photo {
        var out = photo
        var why: [String] = []
        let faces = d.faces
        let pick = mainSubject(faces, settings: s, why: &why)
        if let pick {
            subject(&out, main: pick.main, group: pick.group, settings: s, why: &why)
        } else {
            scene(&out, d, settings: s, why: &why)
        }
        out.why = why
        return out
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
        func score(_ f: Face) -> Double {
            let rel: Double = sharpest > 0 ? f.sharpness / sharpest : 1
            return f.w * rel.squareRoot() * f.confidence
        }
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
            } else if behind(f) {
                left.append("behind them")
            } else {
                group.append(f)
            }
        }
        let similar: Int = faces.filter { $0.w >= 0.5 * mw }.count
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

    /// A photo of people: keep their heads and shoulders in view; center one person's face, or the group's
    /// middle (the framing centers the main person instead when the group is too wide for the screen).
    static func subject(_ p: inout Photo, main: Face, group: [Face], settings s: AnalysisSettings, why: inout [String]) {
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
        guard group.count >= 2, let place = captionPlace(p.caption) else { return }
        // The caption names its subject first and often says where they stand.
        let i: Int = place.hasSuffix("left") ? 0 : place.hasSuffix("right") ? group.count - 1 : group.count / 2
        let named: Face = group[i]
        if named == main { return }
        if main.w > s.captionTie * named.w {
            why.append("the caption places its first-named person at \(place), but the photo's main subject is "
                       + "clearly bigger: it stays the main person")
        } else {
            p.mainX = named.midX
            p.mainY = named.midY
            why.append("the caption places its first-named person at \(place): they're the main person")
        }
    }

    /// No one to frame on: keep where the eye goes, at the scene's breadth; a texture fills the screen.
    static func scene(_ p: inout Photo, _ d: Detections, settings s: AnalysisSettings, why: inout [String]) {
        p.kind = .scene
        p.solo = false
        p.groupWidth = 0
        if let r = sceneRegion(d, settings: s) {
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

    // MARK: - Scenes

    /// Where the eye goes, as a box (from `sceneTail` to 1 - `sceneTail` of the map's weight each way, widened to
    /// the scene's breadth) and its middle (half the weight each way).
    static func sceneRegion(_ d: Detections, settings s: AnalysisSettings) -> (box: Box, fx: Double, fy: Double)? {
        let c: Int = d.columns, r: Int = d.rows
        guard c > 1, r > 1, d.saliency.count == c * r else { return nil }
        var map: [Double] = blur(d.saliency, columns: c, rows: r)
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
        return ((x0, y0, x1, y1), xs.mid, ys.mid)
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

    // MARK: - Helpers

    /// A face's head and shoulders: the part of a person to keep in view.
    static func headAndShoulders(_ f: Face) -> Box {
        (f.x - 0.7 * f.w, f.y - 0.5 * f.h, f.x + 1.7 * f.w, f.y + 2.2 * f.h)
    }

    static func padded(_ b: Box, _ pad: Double) -> [Double] {
        [max(0, b.x0 - pad), max(0, b.y0 - pad), min(1, b.x1 + pad), min(1, b.y1 + pad)]
    }

    static func count(_ n: Int, _ thing: String) -> String { n == 1 ? "1 \(thing)" : "\(n) \(thing)s" }

    static func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

    static func f2(_ v: Double) -> String { String(format: "%.2f", v) }
}
