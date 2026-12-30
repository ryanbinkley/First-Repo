import EditionsCore
import Foundation
import Observation

/// Staff writers' bios and headshots for the author card, and the newsrooms of writers from elsewhere for the byline,
/// learned from adn.com and kept on the phone (the owner, Dec. 6, 2026: bios rarely change, and only ADN's own staff
/// have them). The first time a story comes with a writer the phone doesn't know, it reads that story's page on
/// adn.com once (EditionsCore's `AuthorPage`) and keeps what it finds: ahead of the reader for the stories in an
/// edition, so nothing changes on the screen as they read. Each writer is checked again after `recheck`, so a changed
/// bio shows within a month and a new writer from their first story. One with no bio there is looked up again on
/// their next story; wire stories, which name their news organization, aren't looked up.
@MainActor
@Observable
final class Authors {
    static let shared = Authors()

    typealias Entry = AuthorPage.Entry

    /// What the phone knows, by `AuthorPage.key` of the name.
    private(set) var known: [String: Entry] = [:]
    /// The stories whose pages are being read, or have been since the app started.
    @ObservationIgnored private var read: Set<String> = []
    static let recheck: TimeInterval = 30 * 24 * 60 * 60

    /// Kept where iOS doesn't clear it, so a saved story's author card reads offline (it was in the caches).
    private static var file: URL {
        let dir: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("authors.json")
    }

    private static var oldFile: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("authors.json")
    }

    private init() {
        if let data = (try? Data(contentsOf: Self.file)) ?? (try? Data(contentsOf: Self.oldFile)),
           let saved = try? JSONDecoder().decode([String: Entry].self, from: data) {
            known = saved
        }
    }

    /// The story's author card, with the bios and headshots the phone has learned.
    func card(for story: Story) -> AuthorCard? {
        guard let card = story.author else { return nil }
        return AuthorPage.filled(card, known: known)
    }

    /// The story's byline, with the newsroom of a writer from elsewhere.
    func byline(for story: Story) -> String { AuthorPage.byline(story.byline, known: known) }

    /// Reads the story's page on adn.com if its byline has a writer the phone doesn't know yet, or hasn't checked
    /// in a month. Without a connection nothing changes, and the next story tries again.
    func learn(_ story: Story) {
        Task { await look(story) }
    }

    /// The same for the stories in an edition, before the reader opens them, one page at a time.
    func learn(ahead stories: [Story]) async {
        for s in stories { await look(s) }
    }

    private func look(_ story: Story) async {
        let link: String = story.link
        guard let card = story.author, let url = URL(string: link), url.host?.hasSuffix("adn.com") == true,
              !read.contains(link) else { return }
        let due: [String] = AuthorPage.due(card, known: known, story: link,
                                           before: Date().addingTimeInterval(-Self.recheck))
        guard !due.isEmpty else { return }
        read.insert(link)
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else {
            read.remove(link)
            return
        }
        let found: [AuthorCard.Person] = await Task.detached(priority: .utility) {
            AuthorPage.people(html: String(decoding: data, as: UTF8.self))
        }.value
        known = AuthorPage.learned(known, found: found, due: due, story: link, at: Date())
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(known) {
            try? data.write(to: Self.file, options: .atomic)
        }
    }
}
