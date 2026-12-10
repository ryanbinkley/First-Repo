import Foundation
import EditionsCore

/// adn.com's section feeds (`ADNFeed.sectionFeed`), kept on the phone: a few hundred kilobytes each, so each is
/// fetched again at most once an hour, and downloaded again only when it has changed (its ETag). Without a
/// connection, the copy the phone has.
final class SectionFeeds: @unchecked Sendable {
    static let shared = SectionFeeds()
    /// How long a feed is used before it's fetched again.
    static let maxAge: TimeInterval = 3600
    /// A feed the phone hasn't needed for this long is deleted.
    static let keep: TimeInterval = 7 * 86400

    private let folder: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("section-feeds", isDirectory: true)

    private func file(_ path: String, _ ext: String) -> URL {
        folder.appendingPathComponent(path.replacingOccurrences(of: "/", with: "_") + "." + ext)
    }

    /// The feeds for these paths ("politics", "alaska-news/anchorage"), fetched together, in the same order;
    /// one that can't be had is left out. `cachedOnly`: only the copies on the phone.
    func data(_ paths: [String], cachedOnly: Bool = false, timeout: TimeInterval = 20) async -> [Data] {
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        prune()
        return await withTaskGroup(of: (Int, Data?).self) { group in
            for (k, path) in paths.enumerated() {
                group.addTask { (k, await self.one(path, cachedOnly: cachedOnly, timeout: timeout)) }
            }
            var out: [(Int, Data)] = []
            for await (k, data) in group {
                if let data { out.append((k, data)) }
            }
            return out.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    private func one(_ path: String, cachedOnly: Bool, timeout: TimeInterval) async -> Data? {
        let f: URL = file(path, "xml")
        let cached: Data? = try? Data(contentsOf: f)
        if cachedOnly { return cached }
        let modified: Date? = (try? FileManager.default.attributesOfItem(atPath: f.path))?[.modificationDate] as? Date
        if cached != nil, let modified, Date().timeIntervalSince(modified) < Self.maxAge { return cached }
        guard let url = ADNFeed.sectionFeed(path) else { return cached }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        if cached != nil, let tag = try? String(contentsOf: file(path, "etag"), encoding: .utf8) {
            request.setValue(tag, forHTTPHeaderField: "If-None-Match")
        }
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse else { return cached }
        if http.statusCode == 304, cached != nil {
            // Unchanged: good for another hour.
            for touched in [f, file(path, "etag")] {
                try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: touched.path)
            }
            return cached
        }
        guard http.statusCode == 200, !data.isEmpty else { return cached }
        try? data.write(to: f, options: .atomic)
        if let tag = http.value(forHTTPHeaderField: "ETag") {
            try? tag.write(to: file(path, "etag"), atomically: true, encoding: .utf8)
        }
        return data
    }

    /// Deletes the feeds of sections the phone hasn't needed for a week.
    private func prune() {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: folder.path) else { return }
        let now = Date()
        for name in names {
            let path: String = folder.appendingPathComponent(name).path
            let modified: Date? = (try? fm.attributesOfItem(atPath: path))?[.modificationDate] as? Date
            if let modified, now.timeIntervalSince(modified) > Self.keep { try? fm.removeItem(atPath: path) }
        }
    }
}
