import CryptoKit
import ImageIO
import SwiftUI
import UIKit

/// A photo from adn.com. The feed links full-size photos (often 6,000 pixels wide and several megabytes), so
/// each is shrunk once to what a phone screen needs, then kept: in memory for the session and on the phone
/// (in the caches folder, which iOS can clear) for the next launch. Saved and clipped stories' photos are kept
/// where iOS doesn't clear them, so those stories read offline (`ImageLoader.keep`).
struct RemotePicture: View {
    let url: URL?
    @Environment(\.scenePhase) private var scenePhase
    /// The picture fetched, with the address it was fetched for.
    @State private var fetched: PhotoMemory.Fetched?

    /// What shows: the picture for this address, never one fetched for another. A view kept on screen while its
    /// photo changes (the iPad edition's photo as the deck turns) used to keep the last story's picture, drawn in
    /// the new story's frame (feedback #133). A photo already in memory shows at once (one moving from the
    /// edition's incoming layer to its own, or into a story, mustn't flash grey while it's fetched again).
    private var image: UIImage? { PhotoMemory.picture(url, fetched) }

    var body: some View {
        ZStack {
            Color(white: 0.12)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
                    .id(url)
            }
        }
        .animation(.easeOut(duration: 0.25), value: image != nil)
        // Again when the app comes back, if the picture hasn't come: iOS stops a download when it stops the app.
        .task(id: Ask(url: url, behind: scenePhase == .background)) {
            guard let url, image == nil else { return }
            let picture = await ImageLoader.shared.image(url)
            guard !Task.isCancelled, let picture else { return }
            fetched = PhotoMemory.Fetched(url: url, image: picture)
        }
    }
}

/// What a picture's fetch depends on: another photo, or the app going to the background or coming back.
private struct Ask: Equatable {
    let url: URL?
    let behind: Bool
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
    static let maxPixels = 2600

    private var inFlight: [URL: Task<UIImage?, Never>] = [:]
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = nil
        config.timeoutIntervalForRequest = 30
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
            guard let (data, response) = try? await session.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode ?? 200 == 200,
                  let image = Self.shrink(data), let jpeg = image.jpegData(compressionQuality: 0.85) else { continue }
            try? jpeg.write(to: file, options: .atomic)
        }
    }

    func image(_ url: URL) async -> UIImage? {
        if let hit = PhotoMemory.image(url) { return hit }
        if let task = inFlight[url] { return await task.value }
        let session = self.session
        let task = Task.detached(priority: .userInitiated) { () -> UIImage? in
            let kept = Self.keptFolder.appendingPathComponent(Self.name(url))
            if let data = try? Data(contentsOf: kept), let image = Self.decode(data) { return image }
            let file = Self.folder.appendingPathComponent(Self.name(url))
            if let data = try? Data(contentsOf: file), let image = Self.decode(data) { return image }
            guard let (data, response) = try? await session.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode ?? 200 == 200,
                  let image = Self.shrink(data) else { return nil }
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
