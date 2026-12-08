import EditionsCore
import Foundation
import Observation

/// Staff writers' bios and headshots for the author card, learned from adn.com and kept on the phone (the owner,
/// Dec. 6, 2026: bios rarely change, and only ADN's own staff have them). The first time a story opens with a
/// writer the phone doesn't know, it reads that story's page on adn.com once (EditionsCore's `AuthorPage`) and
/// keeps what it finds. Each writer is checked again after `recheck`, so a changed bio shows within a month and a
/// new writer from their first story. Writers with no bio there (contributors) are remembered too, so they
/// aren't looked up again and again; wire stories, which name their news organization, aren't looked up.
@MainActor
@Observable
final class Authors {
    static let shared = Authors()

    struct Entry: Codable {
        var person: AuthorCard.Person
        var checked: Date
    }

    /// What the phone knows, by `AuthorPage.key` of the name.
    private(set) var known: [String: Entry] = [:]
    @ObservationIgnored private var reading: Set<String> = []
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
        return AuthorPage.filled(card, known: known.mapValues(\.person))
    }

    /// Reads the story's page on adn.com if its byline has a writer the phone doesn't know yet, or hasn't checked
    /// in a month. Without a connection nothing changes, and the next story tries again.
    func learn(_ story: Story) {
        guard let card = story.author, let url = URL(string: story.link), url.host?.hasSuffix("adn.com") == true,
              !reading.contains(story.link) else { return }
        let checked: [String: Date] = known.mapValues(\.checked)
        let due: [String] = AuthorPage.due(card, checked: checked, before: Date().addingTimeInterval(-Self.recheck))
        guard !due.isEmpty else { return }
        reading.insert(story.link)
        let link: String = story.link
        Task {
            defer { reading.remove(link) }
            let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  (response as? HTTPURLResponse)?.statusCode == 200 else { return }
            let found: [AuthorCard.Person] = await Task.detached(priority: .utility) {
                AuthorPage.people(html: String(decoding: data, as: UTF8.self))
            }.value
            let now = Date()
            for person in found {
                known[AuthorPage.key(person.name)] = Entry(person: person, checked: now)
            }
            // In the byline but not on the page: no bio to show; remembered so it isn't looked up again soon.
            let named: Set<String> = Set(found.map { AuthorPage.key($0.name) })
            for name in due where !named.contains(AuthorPage.key(name)) {
                known[AuthorPage.key(name)] = Entry(person: AuthorCard.Person(name: name), checked: now)
            }
            save()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(known) {
            try? data.write(to: Self.file, options: .atomic)
        }
    }
}
