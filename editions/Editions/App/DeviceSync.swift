import Foundation
import EditionsCore

/// The reader's place, edition and history, shared with their other devices through iCloud's key-value store
/// (the owner, Dec. 18, 2026: "If i start an edition on the phone, does it pick up at the same place on the
/// iPad? If not can we build that?"). It needs no sign-in and nothing on our servers: iOS keeps the values with
/// the reader's Apple Account and passes them to their other devices signed in to it, usually within seconds
/// to a minute. Without iCloud (signed out, or the app built without its entitlement) nothing is shared and
/// each device keeps its own, as before (docs/device-sync.md).
///
/// Each value is JSON, compressed: the key-value store holds 1 MB in all for the app.
final class DeviceSync {
    static let shared = DeviceSync()

    enum Key: String, CaseIterable {
        /// The reader's edition and where they are in it (`SharedEdition`).
        case edition = "sync.edition.v1"
        /// What they've read, opened, swiped past, saved and clipped (`Reader`).
        case reader = "sync.reader.v1"
        /// Their saved and clipped stories, so the other device has them even once they've left the feed.
        case kept = "sync.kept.v1"
        /// Their editions, times and reminders (`SharedSchedule`).
        case schedule = "sync.schedule.v1"
    }

    /// Largest value written: room for the others in the store's 1 MB.
    static let largest = 400_000

    /// This install, so a device knows its own place from another's.
    let device: String
    /// Called on the main queue when another device's values have come.
    var changed: (() -> Void)?
    private let cloud = NSUbiquitousKeyValueStore.default
    private var started = false

    private init() {
        let defaults = UserDefaults.standard
        if let id = defaults.string(forKey: "device.v1") {
            device = id
        } else {
            device = UUID().uuidString
            defaults.set(device, forKey: "device.v1")
        }
    }

    /// Listens for the other devices' values, and asks iCloud for the latest.
    func start() {
        guard !started else { return }
        started = true
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                               object: cloud, queue: .main) { [weak self] _ in
            self?.changed?()
        }
        cloud.synchronize()
    }

    /// Asks iCloud for the latest (coming back to the app).
    func refresh() { cloud.synchronize() }

    /// Shares `value`, unless it's what's shared already. False if it's too big to share.
    @discardableResult
    func put<T: Codable & Equatable>(_ value: T, _ key: Key) -> Bool {
        // Compared as values: sets and dictionaries come out of JSON in a different order each time.
        if get(T.self, key) == value { return true }
        guard let json = try? JSONEncoder().encode(value),
              let packed = try? (json as NSData).compressed(using: .zlib) as Data,
              packed.count <= Self.largest else { return false }
        cloud.set(packed, forKey: key.rawValue)
        return true
    }

    func get<T: Decodable>(_ type: T.Type, _ key: Key) -> T? {
        guard let packed = cloud.data(forKey: key.rawValue),
              let json = try? (packed as NSData).decompressed(using: .zlib) as Data else { return nil }
        return try? JSONDecoder().decode(T.self, from: json)
    }

    /// How big the shared values are (bytes, compressed), for feedback notes.
    var sizes: String {
        Key.allCases.map { "\($0.rawValue.dropFirst(5)) \(cloud.data(forKey: $0.rawValue)?.count ?? 0)" }
            .joined(separator: ", ")
    }
}

/// The reader's edition and their place in it, shared together so they always agree, with how far into each
/// of its stories they got (`Reading`).
struct SharedEdition: Codable, Equatable {
    var place: ReadingPlace
    var edition: MainEdition
    var readings: [String: Reading]
}

/// The reader's editions, times and reminders, and when they were set (seconds since 2001) and on which device:
/// the later setting wins.
struct SharedSchedule: Codable, Equatable {
    var at: Double
    var device: String
    var schedule: EditionSchedule
}

/// Picking up in a story where the reader was: the views open it and scroll to `top` (a fraction of its text).
struct ResumeRequest: Equatable {
    let id = UUID()
    let story: String
    let top: Double
}
