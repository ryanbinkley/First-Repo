import CryptoKit
import EditionsCore
import SwiftUI
import UIKit
import Vision

/// The phone's photo analysis (the owner, Dec. 5, 2026: framing that understands the photo, without making the
/// reader wait). Each photo from adn.com is analyzed once, as it downloads, before it's on screen: Apple's
/// Vision finds the faces, how sharp each is, where the eye goes, people's whole bodies, cats and dogs, the
/// objects that stand out, and text (a map's labels); EditionsCore's `PhotoAnalysis` decides who or what the
/// photo is about (with the caption's help), what mustn't be cut, and says why; `Framing` places it. What Vision
/// found is kept on the phone, so a photo is only analyzed once; the rules run again each time (they're quick,
/// and a new build's rules apply at once).
///
/// The first photos of a new edition are analyzed before the edition shows; the rest in the order they'll be
/// seen. A photo whose analysis isn't done yet is framed on its middle.
@Observable
final class PhotoLab {
    static let shared = PhotoLab()

    /// Photos with what the analysis found, by address.
    private(set) var analyzed: [String: Photo] = [:]
    /// The same photos, read without being watched: for a story's layout, decided once as it opens, which
    /// mustn't be laid out again each time another photo's analysis lands.
    @ObservationIgnored private(set) var settled: [String: Photo] = [:]
    /// What Vision found in each, for feedback notes (to replay the analysis exactly).
    @ObservationIgnored private(set) var found: [String: Detections] = [:]
    @ObservationIgnored private var queue: [Photo] = []
    @ObservationIgnored private var queued: Set<String> = []
    @ObservationIgnored private var running = false

    /// Framings set by hand on this phone, in a feedback note (`HandFraming`), by address: shown instead of the
    /// automatic ones.
    private(set) var hands: [String: HandFraming] = [:]
    @ObservationIgnored private var handsNow: [String: HandFraming] = [:]
    /// Off for the UI test (the demo stories): framings set by hand aren't kept.
    @ObservationIgnored private var keepsHands = true

    /// Bump when what Vision is asked changes, so photos are analyzed again.
    private static let version = 6

    init() {
        if let data = try? Data(contentsOf: Self.handsFile),
           let saved = try? JSONDecoder().decode([String: HandFraming].self, from: data) {
            hands = saved
            handsNow = saved
        }
    }

    /// The photo with what the analysis found, or as it came until the analysis is done; with its framing set
    /// by hand, if it has one: one set on this phone first, so a reframe shows as it was set even on a photo that
    /// came with its own (the end card's scenery, feedback #111), then its own.
    func photo(_ p: Photo) -> Photo {
        var out: Photo = analyzed[p.src] ?? p
        out.hand = hands[p.src] ?? p.hand
        out.storyHand = hands[Self.padStoryKey(p.src)] ?? p.storyHand
        return out
    }

    /// The same, without a view that reads it being drawn again when an analysis lands.
    func photoNow(_ p: Photo) -> Photo {
        var out: Photo = settled[p.src] ?? p
        out.hand = handsNow[p.src] ?? p.hand
        out.storyHand = handsNow[Self.padStoryKey(p.src)] ?? p.storyHand
        return out
    }

    /// The photo with what the analysis found and its automatic framing: none set by hand.
    func automatic(_ p: Photo) -> Photo {
        var out: Photo = analyzed[p.src] ?? p
        out.hand = nil
        out.storyHand = nil
        return out
    }

    /// Keeps a framing set by hand for this photo on this phone (nil: back to the automatic framing). One set in
    /// a story on the iPad (`inPadStory`) is the story's alone, and the edition's stays the edition's
    /// (`Photo.storyHand`, feedback #158).
    func setHand(_ hand: HandFraming?, for src: String, inPadStory: Bool = false) {
        let key: String = inPadStory ? Self.padStoryKey(src) : src
        hands[key] = hand
        handsNow[key] = hand
        guard keepsHands else { return }
        if let data = try? JSONEncoder().encode(hands) {
            try? data.write(to: Self.handsFile, options: .atomic)
        }
    }

    /// The UI test starts with none, and keeps none.
    func forgetHandsForDemo() {
        keepsHands = false
        hands = [:]
        handsNow = [:]
    }

    /// Where a photo's framing in a story on the iPad is kept, beside the photo's own address.
    private static func padStoryKey(_ src: String) -> String { src + "#pad-story" }

    private static var handsFile: URL {
        let dir: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("hand-framings.v1.json")
    }

    /// Analyze these photos, in this order, after the ones already waiting (or before them, `first`: one
    /// already waiting moves up). One whose analysis failed (it couldn't be downloaded) is tried again.
    @MainActor
    func want(_ photos: [Photo], first: Bool = false) {
        var add: [Photo] = []
        for p in photos where Self.analyzable(p) && analyzed[p.src] == nil {
            if queued.contains(p.src) {
                // Waiting: moved up. Being analyzed now: left alone.
                guard first, let i = queue.firstIndex(where: { $0.src == p.src }) else { continue }
                queue.remove(at: i)
            }
            queued.insert(p.src)
            add.append(p)
        }
        if first {
            queue.insert(contentsOf: add, at: 0)
        } else {
            queue.append(contentsOf: add)
        }
        if !running, !queue.isEmpty {
            running = true
            Task { @MainActor in
                await self.work()
            }
        }
    }

    /// Waits for these photos' analyses, for at most `seconds`: the first photos of a new edition, so they
    /// appear framed rather than moving into place.
    @MainActor
    func prepare(_ photos: [Photo], within seconds: Double) async {
        want(photos, first: true)
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline, photos.contains(where: { queued.contains($0.src) }) {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }

    @MainActor
    private func work() async {
        while !queue.isEmpty {
            let p = queue.removeFirst()
            if let detections = await Self.detections(for: p) {
                found[p.src] = detections
                let photo = PhotoAnalysis.analyze(p, detections)
                settled[p.src] = photo
                analyzed[p.src] = photo
            }
            queued.remove(p.src)
        }
        running = false
    }

    private static func analyzable(_ p: Photo) -> Bool {
        p.src.hasPrefix("http")
    }

    // MARK: - Vision

    /// What Vision found in the photo: kept on the phone, or found now (the photo is fetched through the same
    /// loader the screen uses, so it's downloaded once).
    private static func detections(for p: Photo) async -> Detections? {
        guard let url = URL(string: p.src) else { return nil }
        let file = folder.appendingPathComponent(name(url))
        if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode(Saved.self, from: data),
           saved.version == version {
            return saved.detections
        }
        guard let image = await ImageLoader.shared.image(url), let cg = image.cgImage else { return nil }
        let crowd: Bool = PhotoAnalysis.captionCrowd(p.caption) != nil
        let found: Detections? = await Task.detached(priority: .utility) { PhotoLab.detect(cg, crowd: crowd) }.value
        if let found, let data = try? JSONEncoder().encode(Saved(version: version, detections: found)) {
            try? data.write(to: file, options: .atomic)
        }
        return found
    }

    private struct Saved: Codable {
        let version: Int
        let detections: Detections
    }

    private static let folder: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("analysis", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private static func name(_ url: URL) -> String {
        SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined() + ".json"
    }

    /// Faces (with how sharp each is), the attention map, the edge grid, bodies, animals, objects and text, on
    /// the photo at 1024 pixels. The last four are each asked for on their own: one that fails leaves the rest.
    /// `crowd`: the caption is about people (`PhotoAnalysis.captionCrowd`); if too few faces are found, they're
    /// looked for again in the photo's parts (`partFaces`).
    private static func detect(_ photo: CGImage, crowd: Bool = false) -> Detections? {
        guard let image = scaled(photo, longest: 1024) else { return nil }
        let faces = VNDetectFaceRectanglesRequest()
        let attention = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        do {
            try handler.perform([faces, attention])
        } catch {
            return nil
        }
        let W = Double(image.width), H = Double(image.height)
        var list: [Detections.Face] = []
        for o in faces.results ?? [] {
            let b: CGRect = o.boundingBox
            // Vision measures from the bottom-left; the analysis from the top-left.
            let x = Double(b.minX), y = 1 - Double(b.maxY), w = Double(b.width), h = Double(b.height)
            let crop = CGRect(x: x * W, y: y * H, width: w * W, height: h * H).integral
            let sharp: Double = PhotoAnalysis.sharpness(gray: gray(image, crop: crop, width: 64, height: 64), size: 64)
            list.append(Detections.Face(x: x, y: y, w: w, h: h, confidence: Double(o.confidence), sharpness: sharp))
        }
        if crowd, list.count < AnalysisSettings.standard.crowdCount {
            for f in partFaces(photo) where !list.contains(where: { $0.covers(f.x + f.w / 2, f.y + f.h / 2) }) {
                list.append(f)
            }
        }
        var map: (values: [Double], columns: Int, rows: Int) = ([], 0, 0)
        if let buffer = attention.results?.first?.pixelBuffer {
            map = read(buffer)
        }
        let gw = 192
        let gh = max(3, Int((Double(gw) * H / W).rounded()))
        let edges = PhotoAnalysis.edgeGrid(gray: gray(image, crop: nil, width: gw, height: gh), width: gw, height: gh)
        var out = Detections(faces: list, saliency: map.values, columns: map.columns, rows: map.rows, edges: edges)
        // Plain bars along its sides, and, if it's pictures put side by side, each big face's picture: on the
        // photo at 1024 pixels, so a thin gutter between pictures isn't lost.
        let full: [UInt8] = gray(image, crop: nil, width: image.width, height: image.height)
        out.padding = PhotoAnalysis.padding(gray: full, width: image.width, height: image.height) ?? []
        out.cells = PhotoAnalysis.cells(gray: full, width: image.width, height: image.height, faces: list)

        let people = VNDetectHumanRectanglesRequest()
        people.upperBodyOnly = false
        if (try? handler.perform([people])) != nil {
            out.bodies = (people.results ?? []).map { thing($0.boundingBox, $0.confidence) }
        }
        let animals = VNRecognizeAnimalsRequest()
        if (try? handler.perform([animals])) != nil {
            out.animals = (animals.results ?? []).map { o in
                thing(o.boundingBox, o.confidence, o.labels.first?.identifier ?? "")
            }
        }
        let objectness = VNGenerateObjectnessBasedSaliencyImageRequest()
        if (try? handler.perform([objectness])) != nil {
            let objects: [VNRectangleObservation] = objectness.results?.first?.salientObjects ?? []
            out.objects = objects.map { thing($0.boundingBox, $0.confidence) }
        }
        let text = VNDetectTextRectanglesRequest()
        if (try? handler.perform([text])) != nil {
            out.text = (text.results ?? []).map { thing($0.boundingBox, $0.confidence) }
        }
        // With large text, Vision's text reader too: it finds big display type that the text finder can miss,
        // so the framing doesn't cut it in the middle of a word (feedback #28). And in a photo with no faces, where
        // lettering may be what the eye goes to: the text finder missed a long word, and the iPad's deck cut it
        // (feedback #163). Only then: reading is slower than finding.
        // There, only big, clear words count, so a pattern read as a letter or two isn't lettering.
        let big: Double = AnalysisSettings.standard.letterHeight
        let bigFound: Bool = out.text.contains { $0.h >= big }
        if bigFound || out.faces.isEmpty {
            let reader = VNRecognizeTextRequest()
            reader.recognitionLevel = .accurate
            reader.usesLanguageCorrection = false
            reader.minimumTextHeight = Float(big * 0.6)
            if (try? handler.perform([reader])) != nil {
                var read: [VNRecognizedTextObservation] = reader.results ?? []
                if !bigFound {
                    read = read.filter { o in
                        let word: String = o.topCandidates(1).first?.string ?? ""
                        return Double(o.boundingBox.height) >= big && o.confidence >= 0.5
                            && word.filter { $0.isLetter }.count >= 3
                    }
                }
                out.lines = read.map { thing($0.boundingBox, $0.confidence) }
            }
        }
        return out
    }

    /// Faces too small to find in the photo at 1024 pixels, looked for in its parts, each at up to 1024 pixels
    /// from the photo as downloaded (feedback #149: a line of travelers far off, the caption about them, no face
    /// found in the whole photo). Three parts across and two down (two across and three down if it's tall),
    /// overlapping by a sixth; a face found twice where they overlap counts once.
    private static func partFaces(_ photo: CGImage) -> [Detections.Face] {
        let W = Double(photo.width), H = Double(photo.height)
        let across: Int = W >= H ? 3 : 2, down: Int = W >= H ? 2 : 3
        let tw: Double = W / Double(across), th: Double = H / Double(down)
        let ox: Double = tw / 6, oy: Double = th / 6
        var out: [Detections.Face] = []
        for row in 0..<down {
            for col in 0..<across {
                let x0: Double = max(0, Double(col) * tw - ox), y0: Double = max(0, Double(row) * th - oy)
                let x1: Double = min(W, Double(col + 1) * tw + ox), y1: Double = min(H, Double(row + 1) * th + oy)
                let rect = CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0).integral
                guard let part = photo.cropping(to: rect), let image = scaled(part, longest: 1024) else { continue }
                let faces = VNDetectFaceRectanglesRequest()
                let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
                guard (try? handler.perform([faces])) != nil else { continue }
                let pw = Double(image.width), ph = Double(image.height)
                for o in faces.results ?? [] {
                    let b: CGRect = o.boundingBox
                    let bx = Double(b.minX), by = 1 - Double(b.maxY), bw = Double(b.width), bh = Double(b.height)
                    let crop = CGRect(x: bx * pw, y: by * ph, width: bw * pw, height: bh * ph).integral
                    let sharp: Double = PhotoAnalysis.sharpness(gray: gray(image, crop: crop, width: 64, height: 64), size: 64)
                    let rw = Double(rect.width), rh = Double(rect.height)
                    let f = Detections.Face(x: (Double(rect.minX) + bx * rw) / W, y: (Double(rect.minY) + by * rh) / H,
                                            w: bw * rw / W, h: bh * rh / H, confidence: Double(o.confidence),
                                            sharpness: sharp)
                    if !out.contains(where: { $0.covers(f.x + f.w / 2, f.y + f.h / 2) }) { out.append(f) }
                }
            }
        }
        return out
    }

    /// A box Vision found, measured from the top-left as the analysis does (Vision measures from the bottom-left).
    private static func thing(_ b: CGRect, _ confidence: VNConfidence, _ label: String = "") -> Detections.Thing {
        Detections.Thing(x: Double(b.minX), y: 1 - Double(b.maxY), w: Double(b.width), h: Double(b.height),
                         confidence: Double(confidence), label: label)
    }

    /// The picture at no more than `longest` pixels on its longest side.
    private static func scaled(_ image: CGImage, longest: Int) -> CGImage? {
        let k: Double = min(1, Double(longest) / Double(max(image.width, image.height)))
        let w = max(1, Int(Double(image.width) * k)), h = max(1, Int(Double(image.height) * k))
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()
    }

    /// A part of the picture (or all of it), in grey, at `width` by `height`, row by row from the top.
    private static func gray(_ image: CGImage, crop: CGRect?, width: Int, height: Int) -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: width * height)
        let source: CGImage = crop.flatMap { image.cropping(to: $0) } ?? image
        pixels.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            ctx.interpolationQuality = .medium
            ctx.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return pixels
    }

    /// Vision's attention map (a small grey picture of floats), row by row from the top.
    private static func read(_ buffer: CVPixelBuffer) -> (values: [Double], columns: Int, rows: Int) {
        guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_OneComponent32Float else { return ([], 0, 0) }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return ([], 0, 0) }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        let perRow = CVPixelBufferGetBytesPerRow(buffer)
        var out = [Double](repeating: 0, count: w * h)
        for y in 0..<h {
            let row = base.advanced(by: y * perRow).assumingMemoryBound(to: Float32.self)
            for x in 0..<w {
                out[y * w + x] = Double(row[x])
            }
        }
        return (out, w, h)
    }
}
