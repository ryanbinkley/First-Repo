import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Our own light CDP (`editions/supabase`): the requests the phone makes, and reading the answers. The app
/// sends them (EventRecorder); here so they can be tested on Linux.
///
/// The phone signs in as a guest (Supabase's anonymous sign-in) with the project's publishable key, which is
/// meant to be in the app. The sign-in gives it its own reader ID; every row it sends is tied to that ID by
/// the database, and it can read back only its own.
public enum CDP {
    public struct Config: Hashable, Sendable {
        public let url: URL
        /// The project's publishable key (not a secret).
        public let key: String

        public init(url: URL, key: String) {
            self.url = url
            self.key = key
        }

        /// From the app's settings: nil unless both are there and look right.
        public init?(url: String, key: String) {
            let u = url.trimmingCharacters(in: .whitespaces), k = key.trimmingCharacters(in: .whitespaces)
            guard u.hasPrefix("https://"), let parsed = URL(string: u), !k.isEmpty else { return nil }
            self.init(url: parsed, key: k)
        }
    }

    /// A guest sign-in: who the reader is, and the keys that prove it (the access key lasts an hour; the
    /// refresh key gets a new one).
    public struct Session: Codable, Hashable, Sendable {
        public let accessToken: String
        public let refreshToken: String
        public let expiresAt: Date
        public let readerID: String

        public init(accessToken: String, refreshToken: String, expiresAt: Date, readerID: String) {
            self.accessToken = accessToken
            self.refreshToken = refreshToken
            self.expiresAt = expiresAt
            self.readerID = readerID
        }

        public func expires(within seconds: TimeInterval, now: Date = Date()) -> Bool {
            expiresAt.timeIntervalSince(now) < seconds
        }
    }

    /// What the phone tells us about itself (the `readers` row).
    public struct Profile: Hashable, Sendable {
        public let appVersion: String
        /// The model, e.g. "iPhone17,1".
        public let device: String
        /// The ID feedback notes from this phone carry, so notes and reading data can be put side by side.
        public let feedbackPhone: String
        /// The reader's editions and their times, once the app knows them.
        public let schedule: EditionSchedule?
        /// Whether the phone lets the app remind them: "allowed", "denied" or "not asked".
        public let reminders: String?
        /// The version of onboarding the reader went through ("1a"), once they have.
        public let onboarding: String?

        public init(appVersion: String, device: String, feedbackPhone: String, schedule: EditionSchedule? = nil,
                    reminders: String? = nil, onboarding: String? = nil) {
            self.appVersion = appVersion
            self.device = device
            self.feedbackPhone = feedbackPhone
            self.schedule = schedule
            self.reminders = reminders
            self.onboarding = onboarding
        }
    }

    public struct Refused: Error, Equatable {
        public let status: Int
        public init(status: Int) { self.status = status }
    }

    // MARK: - Signing in

    /// A new guest.
    public static func signUp(_ c: Config) -> URLRequest {
        request(c, "auth/v1/signup", body: Data("{}".utf8), session: nil)
    }

    /// A new access key for the same guest.
    public static func refresh(_ c: Config, _ s: Session) -> URLRequest {
        let body: Data = (try? JSONSerialization.data(withJSONObject: ["refresh_token": s.refreshToken])) ?? Data()
        return request(c, "auth/v1/token?grant_type=refresh_token", body: body, session: nil)
    }

    /// The session in a sign-in's answer.
    public static func session(from data: Data, now: Date = Date()) throws -> Session {
        struct Answer: Decodable {
            struct User: Decodable { let id: String }
            let access_token: String
            let refresh_token: String
            let expires_in: Double?
            let expires_at: Double?
            let user: User
        }
        let a = try JSONDecoder().decode(Answer.self, from: data)
        let expires: Date
        if let at = a.expires_at {
            expires = Date(timeIntervalSince1970: at)
        } else {
            expires = now.addingTimeInterval(a.expires_in ?? 3600)
        }
        return Session(accessToken: a.access_token, refreshToken: a.refresh_token, expiresAt: expires,
                       readerID: a.user.id)
    }

    // MARK: - Sending

    /// The reader's row, made or brought up to date.
    public static func saveProfile(_ c: Config, _ s: Session, _ p: Profile) -> URLRequest {
        var row: [String: Any] = ["app_version": p.appVersion, "device": p.device, "feedback_phone": p.feedbackPhone]
        if let e = p.schedule {
            row["plan"] = e.plan.rawValue
            row["early_at"] = clockTime(e.early)
            row["late_at"] = clockTime(e.late)
            row["daily_at"] = clockTime(e.daily)
            var settings: [String: Any] = ["reminders": e.reminders.map(\.rawValue).sorted()]
            if let r = p.reminders { settings["notifications"] = r }
            row["settings"] = settings
        }
        if let o = p.onboarding { row["onboarding_version"] = o }
        let body: Data = (try? JSONSerialization.data(withJSONObject: row, options: [.sortedKeys])) ?? Data()
        return request(c, "rest/v1/readers?on_conflict=id", body: body, session: s,
                       prefer: "resolution=merge-duplicates,return=minimal")
    }

    /// Minutes after midnight as the database's time of day: "17:30:00".
    static func clockTime(_ minutes: Int) -> String {
        let h: Int = minutes / 60, m: Int = minutes % 60
        return (h < 10 ? "0\(h)" : "\(h)") + ":" + (m < 10 ? "0\(m)" : "\(m)") + ":00"
    }

    /// A batch of events. One already sent is ignored.
    public static func send(_ c: Config, _ s: Session, events: [ReaderEvent]) -> URLRequest {
        let rows: [EventRow] = events.map(EventRow.init)
        return request(c, "rest/v1/events?on_conflict=id", body: encode(rows), session: s,
                       prefer: "resolution=ignore-duplicates,return=minimal")
    }

    /// A batch of editions: the editions, then their stories (the database checks each story's edition is the
    /// reader's own, so they go second). Ones already sent are ignored.
    public static func send(_ c: Config, _ s: Session, editions: [EditionRecord]) -> [URLRequest] {
        let rows: [EditionRow] = editions.map(EditionRow.init)
        var stories: [EditionStoryRow] = []
        for e in editions {
            for (i, id) in e.stories.enumerated() {
                stories.append(EditionStoryRow(edition_id: e.id, position: i, story_id: id,
                                               reasons: e.why.indices.contains(i) ? e.why[i].details : [:]))
            }
        }
        var out: [URLRequest] = [
            request(c, "rest/v1/editions?on_conflict=id", body: encode(rows), session: s,
                    prefer: "resolution=ignore-duplicates,return=minimal")
        ]
        if !stories.isEmpty {
            out.append(request(c, "rest/v1/edition_stories?on_conflict=edition_id,position", body: encode(stories),
                               session: s, prefer: "resolution=ignore-duplicates,return=minimal"))
        }
        return out
    }

    // MARK: - Rows, as the database names them

    /// Every row in a batch must have the same keys, so missing values are sent as null.
    struct EventRow: Encodable {
        let e: ReaderEvent
        init(_ e: ReaderEvent) { self.e = e }
        enum K: String, CodingKey { case id, at, kind, story_id, edition_id, app_version, data }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: K.self)
            try c.encode(e.id.uuidString.lowercased(), forKey: .id)
            try c.encode(CDP.time(e.at), forKey: .at)
            try c.encode(e.kind, forKey: .kind)
            try c.encode(e.storyID, forKey: .story_id)
            try c.encode(e.editionID?.uuidString.lowercased(), forKey: .edition_id)
            try c.encode(e.appVersion, forKey: .app_version)
            try c.encode(e.data, forKey: .data)
        }
    }

    struct EditionRow: Encodable {
        let e: EditionRecord
        init(_ e: EditionRecord) { self.e = e }
        enum K: String, CodingKey { case id, kind, started_at, size }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: K.self)
            try c.encode(e.id.uuidString.lowercased(), forKey: .id)
            try c.encode(e.kind, forKey: .kind)
            try c.encode(CDP.time(e.startedAt), forKey: .started_at)
            try c.encode(e.stories.count, forKey: .size)
        }
    }

    struct EditionStoryRow: Encodable {
        let edition_id: UUID
        let position: Int
        let story_id: String
        let reasons: [String: EventValue]
        enum K: String, CodingKey { case edition_id, position, story_id, reasons }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: K.self)
            try c.encode(edition_id.uuidString.lowercased(), forKey: .edition_id)
            try c.encode(position, forKey: .position)
            try c.encode(story_id, forKey: .story_id)
            try c.encode(reasons, forKey: .reasons)
        }
    }

    /// The art bank's scenery for the end of an edition (`Scenery`): the approved photos only.
    public static func scenery(_ c: Config, _ s: Session) -> URLRequest {
        let columns = "photo_id,url,width,height,zoom,focus_x,focus_y,light,caption"
        var r = request(c, "rest/v1/art_bank?use=eq.scenery&status=eq.approved&select=" + columns, body: Data(),
                        session: s)
        r.httpMethod = "GET"
        r.httpBody = nil
        return r
    }

    /// The story service (`editions/supabase/functions/story`): the adn.com stories at these addresses
    /// (`ADNFeed.storyLinks`), as an RSS feed shaped like adn.com's section feeds. Signed in, as the events.
    public static func linkedStories(_ c: Config, _ s: Session, addresses: [String]) -> URLRequest {
        let body: Data = (try? JSONSerialization.data(withJSONObject: ["urls": addresses])) ?? Data()
        return request(c, "functions/v1/story", body: body, session: s)
    }

    /// The videos in these stories (at most 20 at a time: an edition's), from the story service: the feeds leave
    /// them out (`Video`).
    public static func videos(_ c: Config, _ s: Session, addresses: [String]) -> URLRequest {
        let body: Data = (try? JSONSerialization.data(withJSONObject: ["videos": addresses])) ?? Data()
        return request(c, "functions/v1/story", body: body, session: s)
    }

    /// A feedback note for the relay (`editions/supabase/functions/feedback`), which adds it to the private
    /// feedback repo with a key that stays on the server: the text of its feedback.json and its screenshot (a
    /// JPEG, or none). Signed in, as the events.
    public static func feedback(_ c: Config, _ s: Session, json: Data, screenshot: Data?) -> URLRequest {
        var fields: [String: Any] = ["feedback": String(decoding: json, as: UTF8.self)]
        fields["screenshot"] = screenshot?.base64EncodedString() ?? NSNull()
        let body: Data = (try? JSONSerialization.data(withJSONObject: fields)) ?? Data()
        var r = request(c, "functions/v1/feedback", body: body, session: s)
        r.timeoutInterval = 90
        return r
    }

    /// A time as the database reads it: "2026-12-06T20:44:29.123Z".
    static func time(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return f.string(from: d)
    }

    private static func encode<T: Encodable>(_ rows: T) -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return (try? e.encode(rows)) ?? Data("[]".utf8)
    }

    private static func request(_ c: Config, _ path: String, body: Data, session: Session?,
                                prefer: String? = nil) -> URLRequest {
        let base: String = c.url.absoluteString.hasSuffix("/") ? c.url.absoluteString : c.url.absoluteString + "/"
        var r = URLRequest(url: URL(string: base + path)!, timeoutInterval: 30)
        r.httpMethod = "POST"
        r.httpBody = body
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue(c.key, forHTTPHeaderField: "apikey")
        if let s = session { r.setValue("Bearer " + s.accessToken, forHTTPHeaderField: "Authorization") }
        if let p = prefer { r.setValue(p, forHTTPHeaderField: "Prefer") }
        return r
    }
}
