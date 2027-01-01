import EditionsCore
import Foundation

/// Where each photo comes from at the size the app needs (`PhotoAddress`; the owner, Dec. 31, 2026, feedback #187). The
/// feeds link the photographers' originals, 9 MB for a typical lead photo; adn.com's resizer gives them at a size, for a
/// photo's signature, which adn.com's pages carry. Its homepage is read along with the feed, for the lead photos; the
/// other photos' signatures come from their story's page, read once, when the first of them is wanted. They're kept on
/// the phone. A photo whose signature can't be had comes as its original, as before.
final class PhotoAddresses: @unchecked Sendable {
    static let shared = PhotoAddresses()

    private struct Entry: Codable {
        var signature: String
        var at: Date
    }

    private let lock = NSLock()
    private var known: [String: Entry] = [:]
    /// Each photo's story, and its shape, by file.
    private var stories: [String: (page: URL, shape: PhotoAddress.Shape)] = [:]
    /// Pages being read, and those read this session (a story's page isn't read twice for the same photo).
    private var reading: [URL: Task<Void, Never>] = [:]
    private var read: Set<URL> = []
    /// How many times in a row a page couldn't be reached.
    private var missed: [URL: Int] = [:]

    private static let home = URL(string: "https://www.adn.com/")!
    /// The signatures kept: a month's.
    private static let keepFor: TimeInterval = 30 * 86400

    private static var file: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("photo-signatures.json")
    }

    private init() {
        if let data = try? Data(contentsOf: Self.file),
           let saved = try? JSONDecoder().decode([String: Entry].self, from: data) {
            known = saved
        }
    }

    /// The stories whose photos may be wanted: where to find those photos' signatures.
    func note(_ list: [Story]) {
        lock.withLock {
            for s in list where s.link.hasPrefix(Self.home.absoluteString) {
                guard let page = URL(string: s.link) else { continue }
                for p in s.imgs {
                    if let file = PhotoAddress.file(p.src) { stories[file] = (page, PhotoAddress.Shape(p)) }
                }
            }
        }
    }

    /// adn.com's homepage, for the lead photos of the stories in its feed: read as the feed is fetched.
    func readHome() {
        lock.withLock { _ = read.remove(Self.home) }
        _ = start(Self.home)
    }

    /// The signatures in a page the app has read for something else.
    func learn(html: String) {
        let found: [String: String] = PhotoAddress.signatures(html: html)
        guard !found.isEmpty else { return }
        let now = Date()
        let data: Data? = lock.withLock {
            for (file, signature) in found { known[file] = Entry(signature: signature, at: now) }
            known = known.filter { now.timeIntervalSince($0.value.at) < Self.keepFor }
            return try? JSONEncoder().encode(known)
        }
        try? data?.write(to: Self.file, options: .atomic)
    }

    enum Place {
        /// At the size asked for.
        case at(URL)
        /// Only its own address will do.
        case original
        /// Its signature couldn't be asked for: the connection. To be tried again, rather than the original, which is
        /// twenty times the size (until the page has been out of reach three times).
        case later
    }

    /// Where the photo is at `side` pixels on its longest side.
    func address(_ url: URL, side: Int) async -> Place {
        func place(_ address: String?) -> Place { address.flatMap { URL(string: $0) }.map { Place.at($0) } ?? Place.original }
        let src: String = url.absoluteString
        guard let file = PhotoAddress.file(src) else { return place(PhotoAddress.sized(src, side: side)) }
        var signature: String? = self.signature(file)
        if signature == nil, let home = lock.withLock({ reading[Self.home] }) {
            await home.value
            signature = self.signature(file)
        }
        let story = lock.withLock { stories[file] }
        if signature == nil, let story {
            await start(story.page)?.value
            signature = self.signature(file)
            if signature == nil, lock.withLock({ (1..<3).contains(missed[story.page] ?? 0) }) { return .later }
        }
        return place(PhotoAddress.sized(src, side: side, shape: story?.shape ?? PhotoAddress.Shape(), signature: signature))
    }

    /// The resizer refused this photo's signature: it's asked for again.
    func forget(_ url: URL) {
        guard let file = PhotoAddress.file(url.absoluteString) else { return }
        lock.withLock {
            known[file] = nil
            if let page = stories[file]?.page { read.remove(page) }
        }
    }

    private func signature(_ file: String) -> String? { lock.withLock { known[file]?.signature } }

    /// Reads a page once, however many photos wait for it; one that doesn't answer is asked again the next time. Nil: it
    /// has been read.
    private func start(_ page: URL) -> Task<Void, Never>? {
        lock.withLock {
            if let task = reading[page] { return task }
            guard !read.contains(page) else { return nil }
            let task = Task.detached(priority: .userInitiated) {
                let request = URLRequest(url: page, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
                let got = try? await ImageLoader.session.data(for: request)
                if let (data, response) = got, (response as? HTTPURLResponse)?.statusCode == 200 {
                    self.learn(html: String(decoding: data, as: UTF8.self))
                }
                self.lock.withLock {
                    self.reading[page] = nil
                    if got == nil {
                        self.missed[page, default: 0] += 1
                    } else {
                        self.missed[page] = nil
                        self.read.insert(page)
                    }
                }
            }
            reading[page] = task
            return task
        }
    }
}
