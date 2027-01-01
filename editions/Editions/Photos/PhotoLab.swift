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
    /// The photo on screen that hasn't come yet (`see`), and since when: the others wait for it.
    @ObservationIgnored private var awaited: (url: URL, since: Date)?
    /// How long each photo took to come and to be looked at, in seconds, by address (nil: the phone had it already).
    @ObservationIgnored private var took: [String: (download: Double?, look: Double?)] = [:]

    /// Framings set by hand on this phone, in a feedback note (`HandFraming`), by address: shown instead of the
    /// automatic ones.
    private(set) var hands: [String: HandFraming] = [:]
    @ObservationIgnored private var handsNow: [String: HandFraming] = [:]
    /// Off for the UI test (the demo stories): framings set by hand aren't kept.
    @ObservationIgnored private var keepsHands = true

    /// Bump when what Vision is asked changes, so photos are analyzed again.
    private static let version = 7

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
        if !running, !queue.isEmpty, !Self.behind {
            running = true
            Task { @MainActor in
                await self.work()
            }
        }
    }

    /// A photo on screen: it goes first, and is asked for again while it's there if it couldn't be downloaded (feedback
    /// #66 and #187). One the reader waited for is recorded (`photo_came`): the seconds until something showed
    /// (`small`), and until the photo itself did (`full`); `came` false if they left first.
    @MainActor
    func see(_ photo: Photo) async {
        guard Self.analyzable(photo), let url = URL(string: photo.src) else { return }
        let began = Date()
        let had: Bool = PhotoMemory.image(url) != nil
        if !had { awaited = (url, began) }
        defer { if awaited?.url == url { awaited = nil } }
        var small: Double?, full: Double?, away = false
        var next = Date(), wait: Double = 2
        while !Task.isCancelled {
            away = away || Self.behind
            let now = Date()
            if full == nil, PhotoMemory.image(url) != nil {
                full = now.timeIntervalSince(began)
                if awaited?.url == url { awaited = nil }
                next = now
            }
            if small == nil, full != nil || PhotoMemory.image(PhotoMemory.small(url)) != nil {
                small = now.timeIntervalSince(began)
            }
            // Done: looked at, or it came and nothing could be made of it.
            if full != nil || had, analyzed[photo.src] != nil || took[photo.src]?.look != nil { break }
            if now >= next, !Self.behind {
                want([photo], first: true)
                next = now.addingTimeInterval(wait)
                wait = min(20, wait * 2)
            }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        // Time away from the app isn't time waiting.
        guard !had, !away else { return }
        let waited: Double = full ?? Date().timeIntervalSince(began)
        guard waited >= 1 else { return }
        var data: [String: EventValue] = ["came": .flag(full != nil), "full": .rounded(waited, 2)]
        if let small { data["small"] = .rounded(small, 2) }
        EventRecorder.shared.record("photo_came", data)
    }

    /// The app is in the background: photos aren't started on there, except an edition's first (`ready`), because iOS can
    /// stop the app halfway through one, and those waiting go on when the app is back (`want`). And Vision does without
    /// the graphics chip, which iOS keeps from an app in the background.
    @MainActor
    private static var behind: Bool { UIApplication.shared.applicationState == .background }

    /// The first photos of an edition made while the app is in the background: downloaded together, and analyzed in
    /// order, until `deadline`. Returns how many are ready.
    @MainActor
    func ready(_ photos: [Photo], by deadline: Date) async -> Int {
        let wanted: [Photo] = photos.filter { Self.analyzable($0) }
        for p in wanted {
            if let url = URL(string: p.src) { Task { _ = await ImageLoader.shared.image(url) } }
        }
        // Those not being analyzed already.
        let todo: [Photo] = wanted.filter { p in
            analyzed[p.src] == nil && (!queued.contains(p.src) || queue.contains { $0.src == p.src })
        }
        for p in todo {
            queue.removeAll { $0.src == p.src }
            queued.insert(p.src)
        }
        Task { @MainActor in
            for p in todo {
                if Date() < deadline, Self.behind {
                    await self.look(p)
                } else {
                    self.queued.remove(p.src)
                    self.want([p], first: true)
                }
            }
        }
        while Date() < deadline, !Task.isCancelled, wanted.contains(where: { queued.contains($0.src) }) {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        return wanted.filter { analyzed[$0.src] != nil }.count
    }

    /// What was found in this photo before, read now rather than in its turn: the photo an edition opens with, made ready
    /// in the background or seen before, is framed from the start.
    func recall(_ p: Photo) {
        guard Self.analyzable(p), analyzed[p.src] == nil, let url = URL(string: p.src),
              let detections = Self.kept(url) else { return }
        take(p, detections)
    }

    /// How making a new edition's first photo ready went (`edition_loaded`): whether it was in time, how long the
    /// edition waited, and how long the photo took to come and to be looked at (nil if the phone had it already, or it
    /// wasn't done in time), in seconds.
    struct Readied {
        var ready = true
        var waited: Double = 0
        var download: Double?
        var look: Double?
    }

    /// The first photos of a new edition, before it shows: the first, the one it opens with, downloaded and analyzed right
    /// away, ahead of any others waiting, with a small one to show until it comes; then the others, so that they don't
    /// slow it down (feedback #187). Waits for the first alone, for at most `seconds`, so it
    /// appears framed rather than moving into place. (All three were waited for, one after another, until Dec. 29, 2026:
    /// the time ran out before the first was done in 16 of 27 editions.)
    @MainActor
    func prepare(_ photos: [Photo], within seconds: Double) async -> Readied {
        let rest: [Photo] = Array(photos.dropFirst())
        guard let first = photos.first, Self.analyzable(first), analyzed[first.src] == nil else {
            want(rest, first: true)
            return Readied()
        }
        let began = Date()
        if let url = URL(string: first.src) { Task { _ = await ImageLoader.shared.small(url) } }
        // One being analyzed already is waited for as it is.
        if !queued.contains(first.src) || queue.contains(where: { $0.src == first.src }) {
            queue.removeAll { $0.src == first.src }
            queued.insert(first.src)
            Task(priority: .userInitiated) { @MainActor in
                await self.look(first, priority: .userInitiated)
                self.want(rest, first: true)
            }
        } else {
            want(rest, first: true)
        }
        let deadline = began.addingTimeInterval(seconds)
        while Date() < deadline, !Task.isCancelled, queued.contains(first.src) {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        let times = took[first.src]
        return Readied(ready: analyzed[first.src] != nil, waited: Date().timeIntervalSince(began),
                       download: times?.download, look: times?.look)
    }

    @MainActor
    private func work() async {
        while !queue.isEmpty, !Self.behind {
            // A photo on screen still to come has the connection to itself, for a minute at most.
            if let a = awaited, queue.first?.src != a.url.absoluteString, Date().timeIntervalSince(a.since) < 60 {
                try? await Task.sleep(nanoseconds: 200_000_000)
                continue
            }
            await look(queue.removeFirst())
        }
        running = false
    }

    /// One photo, analyzed.
    @MainActor
    private func look(_ p: Photo, priority: TaskPriority = .utility) async {
        let behind: Bool = Self.behind
        let got = await Self.detections(for: p, priority: priority, onCPU: behind)
        took[p.src] = (got.download, got.look)
        if let detections = got.detections { take(p, detections) }
        queued.remove(p.src)
        // Cut short in the background: again, now that the app is back.
        if got.detections == nil, behind, !Self.behind { want([p], first: true) }
    }

    private func take(_ p: Photo, _ detections: Detections) {
        found[p.src] = detections
        let photo = PhotoAnalysis.analyze(p, detections)
        settled[p.src] = photo
        analyzed[p.src] = photo
    }

    private static func analyzable(_ p: Photo) -> Bool {
        p.src.hasPrefix("http")
    }

    // MARK: - Vision

    /// What Vision found in the photo: kept on the phone, or found now (the photo is fetched through the same
    /// loader the screen uses, so it's downloaded once). And how long the photo took to come and to be looked at.
    /// `onCPU`: without the graphics chip.
    private static func detections(for p: Photo, priority: TaskPriority, onCPU: Bool) async
        -> (detections: Detections?, download: Double?, look: Double?) {
        guard let url = URL(string: p.src) else { return (nil, nil, nil) }
        if let have = kept(url) { return (have, nil, nil) }
        let began = Date()
        guard let image = await ImageLoader.shared.image(url), let cg = image.cgImage else { return (nil, nil, nil) }
        let came = Date()
        let crowd: Bool = PhotoAnalysis.captionCrowd(p.caption) != nil
        let found: Detections? = await Task.detached(priority: priority) {
            PhotoDetector.detect(cg, crowd: crowd, onCPU: onCPU)
        }.value
        if let found, let data = try? JSONEncoder().encode(Saved(version: version, detections: found)) {
            try? data.write(to: folder.appendingPathComponent(name(url)), options: .atomic)
        }
        return (found, came.timeIntervalSince(began), Date().timeIntervalSince(came))
    }

    /// What Vision found in it before, kept on the phone.
    private static func kept(_ url: URL) -> Detections? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(name(url))),
              let saved = try? JSONDecoder().decode(Saved.self, from: data), saved.version == version else { return nil }
        return saved.detections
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
