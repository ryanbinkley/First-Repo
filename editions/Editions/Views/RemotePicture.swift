import CryptoKit
import EditionsCore
import ImageIO
import SwiftUI
import UIKit

/// A photo from adn.com. The feed links full-size photos (often 6,000 pixels wide, and 9 megabytes), so each is asked
/// for at what a phone screen needs (`PhotoAddresses`) and kept: in memory for the session and on the phone
/// (in the caches folder, which iOS can clear) for the next launch. Saved and clipped stories' photos are kept
/// where iOS doesn't clear them, so those stories read offline (`ImageLoader.keep`).
///
/// Until it comes, a small one shows; and one that doesn't come is asked for again for as long as it's on screen (the
/// owner, Dec. 31, 2026, feedback #187: "Where is the photo?").
struct RemotePicture: View {
    let url: URL?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.photoInFront) private var inFront
    /// The picture fetched, with the address it was fetched for; and the small one that shows until it comes.
    @State private var fetched: PhotoMemory.Fetched?
    @State private var small: PhotoMemory.Fetched?

    /// What shows: the picture for this address, never one fetched for another. A view kept on screen while its
    /// photo changes (the iPad edition's photo as the deck turns) used to keep the last story's picture, drawn in
    /// the new story's frame (feedback #133). A photo already in memory shows at once (one moving from the
    /// edition's incoming layer to its own, or into a story, mustn't flash grey while it's fetched again).
    private var image: UIImage? { PhotoMemory.picture(url, fetched) }

    var body: some View {
        // The small one gives way to the picture in place: the same photo, sharper.
        let shown: UIImage? = image ?? PhotoMemory.picture(url.map(PhotoMemory.small), small)
        ZStack {
            Color(white: 0.12)
            if let shown {
                Image(uiImage: shown)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
                    .id(url)
            }
        }
        .animation(.easeOut(duration: 0.25), value: shown != nil)
        // Again when the app comes back, if the picture hasn't come: iOS stops a download when it stops the app.
        .task(id: Ask(url: url, away: scenePhase == .background, inFront: inFront)) {
            guard let url, scenePhase != .background else { return }
            if image == nil { await ImageLoader.turn(url, after: inFront) }
            await again(upTo: 20) {
                // One in memory is held on to: memory can let go of it while it's on screen.
                if let image {
                    if fetched?.url != url { fetched = PhotoMemory.Fetched(url: url, image: image) }
                    return true
                }
                guard let picture = await ImageLoader.shared.image(url), !Task.isCancelled else { return false }
                fetched = PhotoMemory.Fetched(url: url, image: picture)
                return true
            }
        }
        .task(id: Ask(url: url, away: scenePhase == .background, inFront: inFront)) {
            guard let url, scenePhase != .background else { return }
            if image == nil { await ImageLoader.turn(url, after: inFront) }
            await again(upTo: 20) {
                if image != nil || small?.url == PhotoMemory.small(url) { return true }
                guard let picture = await ImageLoader.shared.small(url), !Task.isCancelled else { return false }
                small = PhotoMemory.Fetched(url: PhotoMemory.small(url), image: picture)
                return true
            }
        }
    }

    /// Tries until it's done or the view is gone: after a second, then two, four, and so on up to `most`.
    private func again(upTo most: Double, _ done: @MainActor () async -> Bool) async {
        var wait: Double = 1
        while !Task.isCancelled {
            if await done() { return }
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            wait = min(most, wait * 2)
        }
    }
}

/// What a picture's fetch depends on: another photo, the app going to the background or coming back, and the photo in
/// front of it, if it's faded out behind one.
private struct Ask: Equatable {
    let url: URL?
    let away: Bool
    let inFront: URL?
}

private struct PhotoInFrontKey: EnvironmentKey {
    static let defaultValue: URL? = nil
}

extension EnvironmentValues {
    /// The photo on screen, for a picture faded out behind it, which waits for it to come (`View.fetching(_:behind:)`).
    var photoInFront: URL? {
        get { self[PhotoInFrontKey.self] }
        set { self[PhotoInFrontKey.self] = newValue }
    }
}

extension View {
    /// Gets a photo's view its photo, analyzed: first if it's on screen; faded out behind another (`front`), once that one
    /// has come. A story's photos were all asked for at once, and on a slow connection none came (feedback #187).
    func fetching(_ photo: Photo?, behind front: Photo?) -> some View {
        modifier(PhotoTurn(photo: photo, front: front))
    }
}

private struct PhotoTurn: ViewModifier {
    let photo: Photo?
    let front: Photo?

    private struct Place: Equatable {
        let src: String?
        let front: URL?
    }

    func body(content: Content) -> some View {
        let ahead: URL? = front.flatMap { f in
            f.src != photo?.src && f.src.hasPrefix("http") ? URL(string: f.src) : nil
        }
        content
            .environment(\.photoInFront, ahead)
            .task(id: Place(src: photo?.src, front: ahead)) { @MainActor in
                guard let photo else { return }
                if ahead == nil {
                    await PhotoLab.shared.see(photo)
                } else {
                    PhotoLab.shared.want([photo])
                }
            }
    }
}

/// Photos fetched this session, readable at once from any view.
enum PhotoMemory {
    static let cache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.totalCostLimit = 160 * 1024 * 1024
        return cache
    }()

    static func image(_ url: URL?) -> UIImage? {
        guard let url else { return nil }
        return cache.object(forKey: url as NSURL)
    }

    /// The small picture's place in memory, beside the photo's own.
    static func small(_ url: URL) -> URL { URL(string: url.absoluteString + "#small") ?? url }

    /// A picture fetched for a view, kept with its address.
    struct Fetched {
        let url: URL
        let image: UIImage
    }

    /// The picture a view shows for `url`: the one it fetched if that was for this address, or the one in
    /// memory. Never a picture fetched for another address.
    static func picture(_ url: URL?, _ fetched: Fetched?) -> UIImage? {
        guard let url else { return nil }
        if let fetched, fetched.url == url { return fetched.image }
        return image(url)
    }
}

/// Fetches and shrinks photos, once each: two views asking for the same photo share one download.
actor ImageLoader {
    static let shared = ImageLoader()

    /// The longest side kept: enough for the framing's zoom on the largest phones.
    static let maxPixels = PhotoAddress.full

    private var inFlight: [URL: Task<UIImage?, Never>] = [:]
    /// A download that stops for 15 seconds is given up, and asked for again while its photo is on screen: one under way
    /// when iOS stopped the app may never say that it's dead.
    static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = nil
        config.timeoutIntervalForRequest = 15
        #if DEBUG
        PhotoTest.use(in: config)
        #endif
        return URLSession(configuration: config)
    }()

    private static let folder: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    /// The photos of the reader's saved and clipped stories (and their writers' headshots), kept where iOS
    /// doesn't clear them, so those stories can be read offline (the owner, Dec. 8, 2026). Not backed up: they
    /// can be fetched again.
    private static let keptFolder: URL = {
        var dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("kept-photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? dir.setResourceValues(values)
        return dir
    }()

    private var keepNext: [URL]?
    private var keeping = false

    /// Keeps these photos on the phone for good, fetching any it doesn't have yet, and lets go of the ones no
    /// longer wanted. Without a connection, what can't be fetched now is fetched the next time (the app calls
    /// this as saved and clipped stories change, and each time it comes back).
    func keep(_ urls: [URL]) async {
        keepNext = urls
        guard !keeping else { return }
        keeping = true
        while let next = keepNext {
            keepNext = nil
            await keepNow(next)
        }
        keeping = false
    }

    private func keepNow(_ urls: [URL]) async {
        let fm = FileManager.default
        var wanted: [String: URL] = [:]
        for url in urls { wanted[Self.name(url)] = url }
        if let present = try? fm.contentsOfDirectory(atPath: Self.keptFolder.path) {
            for name in present where wanted[name] == nil {
                try? fm.removeItem(at: Self.keptFolder.appendingPathComponent(name))
            }
        }
        for (name, url) in wanted.sorted(by: { $0.key < $1.key }) {
            let file = Self.keptFolder.appendingPathComponent(name)
            if fm.fileExists(atPath: file.path) { continue }
            // Already fetched for the screen: copied over.
            let cached = Self.folder.appendingPathComponent(name)
            if fm.fileExists(atPath: cached.path), (try? fm.copyItem(at: cached, to: file)) != nil { continue }
            guard let image = await Self.fetch(url), let jpeg = image.jpegData(compressionQuality: 0.85) else { continue }
            try? jpeg.write(to: file, options: .atomic)
        }
    }

    func image(_ url: URL) async -> UIImage? {
        if let hit = PhotoMemory.image(url) { return hit }
        if let task = inFlight[url] { return await task.value }
        let task = Task.detached(priority: .userInitiated) { () -> UIImage? in
            let kept = Self.keptFolder.appendingPathComponent(Self.name(url))
            if let data = try? Data(contentsOf: kept), let image = Self.decode(data) { return image }
            let file = Self.folder.appendingPathComponent(Self.name(url))
            if let data = try? Data(contentsOf: file), let image = Self.decode(data) { return image }
            guard let image = await Self.fetch(url) else { return nil }
            if let jpeg = image.jpegData(compressionQuality: 0.85) {
                try? jpeg.write(to: file, options: .atomic)
            }
            return image
        }
        inFlight[url] = task
        let image = await task.value
        inFlight[url] = nil
        if let image, let cg = image.cgImage {
            PhotoMemory.cache.setObject(image, forKey: url as NSURL, cost: cg.bytesPerRow * cg.height)
        }
        return image
    }

    /// The small picture, for a photo on screen or about to be while the one to keep comes. Nil if the phone has the
    /// photo already, or there's no small one to be had.
    func small(_ url: URL) async -> UIImage? {
        let key: URL = PhotoMemory.small(url)
        if let hit = PhotoMemory.image(key) { return hit }
        if let task = inFlight[key] { return await task.value }
        if PhotoMemory.image(url) != nil || Self.has(url) { return nil }
        let task = Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard case .at(let address) = await PhotoAddresses.shared.address(url, side: PhotoAddress.small),
                  case .came(let data) = await Self.load(address) else { return nil }
            return Self.shrink(data)
        }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil
        if let image, let cg = image.cgImage {
            PhotoMemory.cache.setObject(image, forKey: key as NSURL, cost: cg.bytesPerRow * cg.height)
        }
        return image
    }

    /// Returns when it's this photo's turn: at once if it's on the phone or nothing is in front of it, or once the photo in
    /// front has come (or hasn't in a minute).
    static func turn(_ url: URL, after front: URL?) async {
        guard let front, front != url, !has(url) else { return }
        let limit: Date = Date().addingTimeInterval(60)
        while !Task.isCancelled, PhotoMemory.image(front) == nil, Date() < limit {
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
    }

    /// The photo is on the phone.
    static func has(_ url: URL) -> Bool {
        [keptFolder, folder].contains { FileManager.default.fileExists(atPath: $0.appendingPathComponent(name(url)).path) }
    }

    /// The photo from adn.com, at the size the app keeps; its original if it can't be had at a size.
    private static func fetch(_ url: URL) async -> UIImage? {
        switch await PhotoAddresses.shared.address(url, side: maxPixels) {
        case .at(let sized):
            switch await load(sized) {
            case .came(let data):
                if let image = shrink(data) { return image }
            case .refused:
                PhotoAddresses.shared.forget(url)
            case .lost:
                // The connection: the original, twenty times the size, would do no better.
                return nil
            }
        case .later:
            return nil
        case .original:
            break
        }
        guard case .came(let data) = await load(url) else { return nil }
        return shrink(data)
    }

    private enum Load { case came(Data), refused, lost }

    private static func load(_ url: URL) async -> Load {
        guard let (data, response) = try? await session.data(from: url) else { return .lost }
        return (response as? HTTPURLResponse)?.statusCode ?? 200 == 200 ? .came(data) : .refused
    }

    private static func name(_ url: URL) -> String {
        SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined() + ".jpg"
    }

    /// The photo at no more than `maxPixels` on its longest side, upright, decoded now rather than on screen.
    private static func shrink(_ data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// A photo already shrunk: decoded now rather than on screen.
    private static func decode(_ data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        else { return nil }
        return UIImage(cgImage: cg)
    }
}
