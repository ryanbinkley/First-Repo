import CryptoKit
import EditionsCore
import SwiftUI
import UIKit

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
        let found: Detections? = await Task.detached(priority: .utility) { PhotoDetector.detect(cg, crowd: crowd) }.value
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
}
