import EditionsCore
import Foundation
import Observation

/// Which edition is on screen.
enum EditionKind: Equatable {
    case morning, moreOfToday, saved, clippings

    var title: String {
        switch self {
        case .morning: return "Morning Edition"
        case .moreOfToday: return "More of Today"
        case .saved: return "Saved Edition"
        case .clippings: return "Clippings Edition"
        }
    }
}

/// The app's state: the stories it has, the edition on screen, and the reader's saved, clipped and read
/// stories (kept on the phone). The rules themselves live in EditionsCore's `Reader`.
@Observable
final class EditionStore {
    let feed: Feed
    private(set) var reader: Reader
    private(set) var kind: EditionKind = .morning
    private(set) var stories: [Story] = []

    private let defaults: UserDefaults
    private static let readerKey = "reader.v1"

    init(feed: Feed, defaults: UserDefaults) {
        self.feed = feed
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.readerKey),
           let saved = try? JSONDecoder().decode(Reader.self, from: data) {
            reader = saved
        } else {
            reader = Reader()
        }
        startMorning()
    }

    var title: String { kind.title }

    func isSaved(_ story: Story) -> Bool { reader.isSaved(story.id) }
    func isClipped(_ story: Story) -> Bool { reader.isClipped(story.id) }
    var savedCount: Int { reader.savedEdition(from: feed.all).count }
    var clippingsCount: Int { reader.clippingsEdition(from: feed.all).count }

    /// The morning edition: saved stories that haven't had their turn, then the morning's stories.
    func startMorning() {
        reader.resetShown()
        show(.morning, fresh: feed.morning)
    }

    func showMoreOfToday() { show(.moreOfToday, fresh: feed.moreOfToday) }

    func showSaved() {
        kind = .saved
        stories = reader.savedEdition(from: feed.all)
    }

    func showClippings() {
        kind = .clippings
        stories = reader.clippingsEdition(from: feed.all)
    }

    func toggleSave(_ story: Story) {
        reader.toggleSave(story.id)
        persist()
    }

    func toggleClip(_ story: Story) {
        reader.toggleClip(story.id)
        persist()
    }

    /// How far the reader is through a story's text (0–1). Only touches the state when the story first
    /// counts as read, so scrolling doesn't redraw every view that reads it.
    func readProgress(_ story: Story, _ progress: Double) {
        guard !reader.isRead(story.id), progress >= Reader.readAt else { return }
        reader.readProgress(story.id, progress)
        persist()
    }

    private func show(_ next: EditionKind, fresh: [Story]) {
        let edition = reader.nextEdition(all: feed.all, fresh: fresh)
        reader.begin(saved: edition.saved, fresh: edition.fresh)
        kind = next
        stories = edition.list
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(reader) {
            defaults.set(data, forKey: Self.readerKey)
        }
    }
}
