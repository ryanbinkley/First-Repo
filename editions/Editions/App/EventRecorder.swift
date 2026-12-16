import EditionsCore
import Foundation
import Security

/// Records what the reader does and sends it to our own CDP (`editions/supabase`), for the edition engine and
/// for us to see how testers read (`docs/adn-app/edition-engine.md`).
///
/// Events wait in a file on the phone until they're sent, so nothing is lost without a connection. They go in
/// batches: when the app opens, when it goes to the background, and every 50 events. The phone signs in as a
/// guest the first time; the sign-in is kept in the keychain, which stays when the app is deleted, so a
/// reinstall keeps the same reader ID.
///
/// Off for the UI test (the demo stories): nothing is recorded or sent unless `start()` was called.
final class EventRecorder: @unchecked Sendable {
    static let shared = EventRecorder()

    /// Send without waiting for the app to open or close once this many events are waiting.
    private static let sendAt = 50
    /// After a send that didn't go through, the next automatic one waits this long (seconds).
    private static let pause: TimeInterval = 300

    private let lock = NSLock()
    private var on = false
    private var log = EventLog()
    private var unsaved = 0
    private var sending = false
    private var retryAfter = Date.distantPast
    private var profileSent = false
    /// The reader's editions and whether the phone lets the app remind them, for the readers row.
    private var schedule: EditionSchedule?
    private var reminders: String?
    /// The version of onboarding the reader went through, for the readers row.
    private var onboarding: String?
    private var session: CDP.Session?

    /// Where to send: from the app's settings (Config/Editions.xcconfig). Without them, events are kept but
    /// not sent.
    let config: CDP.Config? = {
        let info = Bundle.main.infoDictionary
        return CDP.Config(url: info?["CDPURL"] as? String ?? "", key: info?["CDPKey"] as? String ?? "")
    }()

    private let app: String = Tester.app

    private static var file: URL {
        let dir: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("events.v1.json")
    }

    /// Starts recording, with what's still waiting from before.
    func start() {
        let saved: EventLog? = (try? Data(contentsOf: Self.file)).flatMap { try? JSONDecoder().decode(EventLog.self, from: $0) }
        let signIn: CDP.Session? = GuestSignIn.saved
        locked {
            on = true
            if let saved { log = saved }
            session = signIn
        }
    }

    func record(_ kind: String, story: String? = nil, edition: UUID? = nil, _ data: [String: EventValue] = [:]) {
        let e = ReaderEvent(kind: kind, storyID: story, editionID: edition, appVersion: app, data: data)
        var due = false, keep = false
        locked {
            guard on else { return }
            log.add(e)
            unsaved += 1
            keep = unsaved >= 20
            due = log.events.count >= Self.sendAt
        }
        if keep { save() }
        if due { Task { await self.send(auto: true) } }
    }

    /// The reader's editions and their times, and whether the phone lets the app remind them ("allowed",
    /// "denied", "not asked"; nil: unchanged). The readers row is sent again when they change.
    func setSchedule(_ s: EditionSchedule, reminders r: String?) {
        locked {
            if schedule != s || (r != nil && r != reminders) { profileSent = false }
            schedule = s
            if let r { reminders = r }
        }
    }

    /// The version of onboarding the reader has been through ("1a"); the readers row is sent again.
    func setOnboarding(_ version: String) {
        locked {
            if onboarding != version { profileSent = false }
            onboarding = version
        }
    }

    /// An edition the reader was given, with why each story is in it.
    func edition(_ e: EditionRecord) {
        locked {
            guard on else { return }
            log.add(e)
            unsaved += 1
        }
    }

    /// Writes what's waiting to the phone.
    func save() {
        let data: Data? = locked {
            guard on else { return nil }
            unsaved = 0
            return try? JSONEncoder().encode(log)
        }
        if let data { try? data.write(to: Self.file, options: .atomic) }
    }

    /// Sends what's waiting. `auto`: not asked for by the app opening or closing, so it holds off a while
    /// after a send that didn't go through.
    func send(auto: Bool = false) async {
        guard let config else { return }
        let go: Bool = locked {
            guard on, !sending, !log.isEmpty || !profileSent else { return false }
            if auto, Date() < retryAfter { return false }
            sending = true
            return true
        }
        guard go else { return }
        let ok: Bool = await sendAll(config)
        locked {
            sending = false
            retryAfter = ok ? .distantPast : Date().addingTimeInterval(Self.pause)
        }
        save()
    }

    private func sendAll(_ c: CDP.Config) async -> Bool {
        if !locked({ profileSent }) {
            let (schedule, reminders, onboarding) = locked { (self.schedule, self.reminders, self.onboarding) }
            let p = CDP.Profile(appVersion: app, device: Tester.device, feedbackPhone: Tester.phone,
                                schedule: schedule, reminders: reminders, onboarding: onboarding)
            guard await perform(c, { [CDP.saveProfile(c, $0, p)] }) else { return false }
            locked { profileSent = true }
        }
        // Editions first, then events, a batch at a time.
        while true {
            let batch: [EditionRecord] = locked { log.nextEditions }
            if batch.isEmpty { break }
            guard await perform(c, { CDP.send(c, $0, editions: batch) }) else { return false }
            locked { log.sent(editions: Set(batch.map(\.id))) }
        }
        while true {
            let batch: [ReaderEvent] = locked { log.nextEvents }
            if batch.isEmpty { break }
            guard await perform(c, { [CDP.send(c, $0, events: batch)] }) else { return false }
            locked { log.sent(events: Set(batch.map(\.id))) }
        }
        return true
    }

    /// The art bank's scenery for the end of an edition (`Scenery`), read signed in. Nil without a connection
    /// or the app's settings for our CDP.
    func scenery() async -> [Scenery]? {
        guard let c = config, var s = await signedIn(c) else { return nil }
        for attempt in 0..<2 {
            let (data, status) = await Self.load(CDP.scenery(c, s))
            if status == 401, attempt == 0, let renewed = await renew(c, s) {
                s = renewed
                continue
            }
            guard (200..<300).contains(status), let data else { return nil }
            return Scenery.list(from: data)
        }
        return nil
    }

    /// The story service's stories at these addresses (`CDP.linkedStories`), as an RSS feed; nil without a
    /// connection, the app's settings for our CDP, or an answer.
    func linkedStories(_ addresses: [String]) async -> Data? {
        await storyService { c, s in CDP.linkedStories(c, s, addresses: addresses) }
    }

    /// The videos in these stories, from the story service (`Video.parse` reads the answer); nil without a
    /// connection or when it doesn't answer.
    func videos(_ addresses: [String]) async -> Data? {
        await storyService { c, s in CDP.videos(c, s, addresses: addresses) }
    }

    /// A feedback note sent to the relay (`CDP.feedback`), signed in: the relay's answer and its status (0: no
    /// connection, or the app has no settings for our CDP).
    func feedback(json: Data, screenshot: Data?) async -> (data: Data?, status: Int) {
        guard let c = config, var s = await signedIn(c) else { return (nil, 0) }
        for attempt in 0..<2 {
            let (data, status) = await Self.load(CDP.feedback(c, s, json: json, screenshot: screenshot))
            if status == 401, attempt == 0, let renewed = await renew(c, s) {
                s = renewed
                continue
            }
            return (data, status)
        }
        return (nil, 401)
    }

    /// A request to the story service, signed in, renewing the sign-in once if it has run out.
    private func storyService(_ make: (CDP.Config, CDP.Session) -> URLRequest) async -> Data? {
        guard let c = config, var s = await signedIn(c) else { return nil }
        for attempt in 0..<2 {
            let (data, status) = await Self.load(make(c, s))
            if status == 401, attempt == 0, let renewed = await renew(c, s) {
                s = renewed
                continue
            }
            guard (200..<300).contains(status), let data else { return nil }
            return data
        }
        return nil
    }

    /// Sends the requests in order, signed in, signing in or renewing the sign-in as needed. False if one
    /// didn't go through (no connection, or refused).
    private func perform(_ c: CDP.Config, _ make: (CDP.Session) -> [URLRequest]) async -> Bool {
        guard var s = await signedIn(c) else { return false }
        for attempt in 0..<2 {
            var expired = false
            for r in make(s) {
                let status: Int = await Self.load(r).status
                if status == 401 {
                    expired = true
                    break
                }
                guard (200..<300).contains(status) else { return false }
            }
            if !expired { return true }
            guard attempt == 0, let renewed = await renew(c, s) else { return false }
            s = renewed
        }
        return false
    }

    private func signedIn(_ c: CDP.Config) async -> CDP.Session? {
        if let s = locked({ session }) {
            if !s.expires(within: 120) { return s }
            return await renew(c, s)
        }
        return await newGuest(c)
    }

    private func renew(_ c: CDP.Config, _ s: CDP.Session) async -> CDP.Session? {
        let (data, status) = await Self.load(CDP.refresh(c, s))
        if (200..<300).contains(status), let data, let fresh = try? CDP.session(from: data) {
            keep(fresh)
            return fresh
        }
        // Refused (the sign-in was removed, or can't be renewed): start again as a new guest. Without a
        // connection, try another time.
        guard (400..<500).contains(status) else { return nil }
        return await newGuest(c)
    }

    private func newGuest(_ c: CDP.Config) async -> CDP.Session? {
        let (data, status) = await Self.load(CDP.signUp(c))
        guard (200..<300).contains(status), let data, let s = try? CDP.session(from: data) else { return nil }
        locked { profileSent = false }
        keep(s)
        return s
    }

    private func keep(_ s: CDP.Session) {
        locked { session = s }
        GuestSignIn.saved = s
    }

    private static func load(_ r: URLRequest) async -> (data: Data?, status: Int) {
        guard let (data, response) = try? await URLSession.shared.data(for: r) else { return (nil, 0) }
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    private func locked<T>(_ f: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return f()
    }
}

/// The guest sign-in, in the keychain: it stays when the app is deleted, so a reinstall keeps the reader ID.
enum GuestSignIn {
    private static let service = "ADN Editions CDP"
    private static let account = "guest"

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    static var saved: CDP.Session? {
        get {
            var q: [String: Any] = query
            q[kSecReturnData as String] = true
            q[kSecMatchLimit as String] = kSecMatchLimitOne
            var out: AnyObject?
            guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
            return try? JSONDecoder().decode(CDP.Session.self, from: data)
        }
        set {
            SecItemDelete(query as CFDictionary)
            guard let s = newValue, let data = try? JSONEncoder().encode(s) else { return }
            var add: [String: Any] = query
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            SecItemAdd(add as CFDictionary, nil)
        }
    }
}
