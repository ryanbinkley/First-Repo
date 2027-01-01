import EditionsCore
import Foundation

/// Lead art for stories the feed gives no photo, read from their pages on adn.com and kept on the phone
/// (the owner, Dec. 6, 2026, feedback #41: use adn.com's lead art, even a file photo; a story with none stays
/// out of the editions). When the feed comes in, each such story's page is read once, all at the same time
/// and for a few seconds at most, so the editions aren't held up; what's found is kept, so a saved feed shows
/// it at the next launch. A page with no lead art is read again after `recheck`.
final class LeadArts: @unchecked Sendable {
    static let shared = LeadArts()

    struct Entry: Codable {
        var art: LeadArt.Found?
        var checked: Date
    }

    private let lock = NSLock()
    private var known: [String: Entry] = [:]
    static let recheck: TimeInterval = 3 * 60 * 60
    /// How long the feed waits for the pages.
    static let wait: TimeInterval = 6

    private static var file: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("lead-art.json")
    }

    private init() {
        if let data = try? Data(contentsOf: Self.file),
           let saved = try? JSONDecoder().decode([String: Entry].self, from: data) {
            known = saved
        }
    }

    /// The stories with the lead art the phone already has.
    func kept(_ stories: [Story]) -> [Story] {
        let known: [String: Entry] = lock.withLock { self.known }
        return stories.map { s in
            guard s.imgs.isEmpty, let art = known[s.id]?.art else { return s }
            return LeadArt.adding(art, to: s)
        }
    }

    /// The stories with their lead art: what the phone has, and, for the rest without a photo, what their pages
    /// on adn.com give within `wait` seconds.
    func filled(_ stories: [Story]) async -> [Story] {
        let now = Date()
        let known: [String: Entry] = lock.withLock { self.known }
        let due: [Story] = LeadArt.wanted(stories).filter { s in
            guard let e = known[s.id] else { return true }
            return e.art == nil && now.timeIntervalSince(e.checked) > Self.recheck
        }
        if !due.isEmpty {
            let found: [(String, LeadArt.Found?)] = await withTaskGroup(of: (String, LeadArt.Found?)?.self) { group in
                for s in due {
                    guard let url = URL(string: s.link) else { continue }
                    let id: String = s.id
                    group.addTask {
                        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData,
                                                 timeoutInterval: Self.wait)
                        guard let (data, response) = try? await URLSession.shared.data(for: request) else { return nil }
                        guard (response as? HTTPURLResponse)?.statusCode == 200 else { return (id, nil) }
                        let html = String(decoding: data, as: UTF8.self)
                        PhotoAddresses.shared.learn(html: html)
                        return (id, LeadArt.found(html: html))
                    }
                }
                var out: [(String, LeadArt.Found?)] = []
                for await r in group {
                    if let r { out.append(r) }
                }
                return out
            }
            lock.withLock {
                for (id, art) in found { self.known[id] = Entry(art: art, checked: now) }
                // Only today's stories are worth keeping.
                let ids = Set(stories.map(\.id))
                self.known = self.known.filter { ids.contains($0.key) }
            }
            save()
        }
        return kept(stories)
    }

    private func save() {
        let snapshot: [String: Entry] = lock.withLock { known }
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: Self.file, options: .atomic)
        }
    }
}
