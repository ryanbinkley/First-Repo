import CryptoKit
import ImageIO
import SwiftUI
import UIKit

/// A photo from adn.com. The feed links full-size photos (often 6,000 pixels wide and several megabytes), so
/// each is shrunk once to what a phone screen needs, then kept: in memory for the session and on the phone
/// (in the caches folder, which iOS can clear) for the next launch.
struct RemotePicture: View {
    let url: URL?
    @State private var image: UIImage?

    /// A photo already in memory shows at once (one moving from the edition's incoming layer to its own, or
    /// into a story, mustn't flash grey while it's fetched again).
    init(url: URL?) {
        self.url = url
        _image = State(initialValue: PhotoMemory.image(url))
    }

    var body: some View {
        ZStack {
            Color(white: 0.12)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.25), value: image != nil)
        .task(id: url) {
            guard let url, image == nil else { return }
            image = await ImageLoader.shared.image(url)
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

    func image(_ url: URL) async -> UIImage? {
        if let hit = PhotoMemory.image(url) { return hit }
        if let task = inFlight[url] { return await task.value }
        let session = self.session
        let task = Task.detached(priority: .userInitiated) { () -> UIImage? in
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
