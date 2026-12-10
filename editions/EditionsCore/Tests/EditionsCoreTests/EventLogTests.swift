import XCTest
@testable import EditionsCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The phone's log for our CDP, and the requests it makes (editions/supabase). Made-up data.
final class EventLogTests: XCTestCase {
    func event(_ kind: String, story: String? = nil, data: [String: EventValue] = [:]) -> ReaderEvent {
        ReaderEvent(at: Date(timeIntervalSince1970: 1_796_600_000.25), kind: kind, storyID: story, appVersion: "0.1 (170)", data: data)
    }

    func testEventDetailsKeepTheirKind() throws {
        let data: [String: EventValue] = ["yes": .flag(true), "no": .flag(false), "one": .number(1), "zero": .number(0),
                                          "half": .number(0.5), "word": .text("edition"), "ids": .list(["a", "b"])]
        let back = try JSONDecoder().decode([String: EventValue].self, from: JSONEncoder().encode(data))
        XCTAssertEqual(back, data)
        XCTAssertEqual(EventValue.rounded(0.1 + 0.2), .number(0.3))
    }

    func testTheLogKeepsWhatIsntSentYet() throws {
        var log = EventLog()
        let events = (0..<250).map { event("card_shown", data: ["position": .number(Double($0))]) }
        events.forEach { log.add($0) }
        XCTAssertEqual(log.nextEvents.count, EventLog.batch)
        XCTAssertEqual(log.nextEvents.first, events[0])
        // Sent: those go, and one recorded meanwhile stays.
        let sent = Set(log.nextEvents.map(\.id))
        log.add(event("more_tapped"))
        log.sent(events: sent)
        XCTAssertEqual(log.events.count, 51)
        XCTAssertEqual(log.events.last?.kind, "more_tapped")
        // It survives being saved and read back.
        let back = try JSONDecoder().decode(EventLog.self, from: JSONEncoder().encode(log))
        XCTAssertEqual(back.events, log.events)
    }

    func testTheLogKeepsAtMostItsLimitDroppingTheOldest() {
        var log = EventLog()
        for i in 0..<(EventLog.keep + 5) { log.add(ReaderEvent(kind: "x_\(i % 3)", appVersion: "t")) }
        XCTAssertEqual(log.events.count, EventLog.keep)
        XCTAssertEqual(log.events.first?.kind, "x_2", "the first five went")
    }

    // MARK: - Requests

    let config = CDP.Config(url: URL(string: "https://example.supabase.co")!, key: "sb_publishable_test")
    let session = CDP.Session(accessToken: "access", refreshToken: "refresh",
                              expiresAt: Date(timeIntervalSince1970: 1_796_603_600), readerID: "reader-1")

    func json(_ r: URLRequest) throws -> Any {
        let body: Data = try XCTUnwrap(r.httpBody)
        return try JSONSerialization.jsonObject(with: body)
    }

    func rows(_ r: URLRequest) throws -> [[String: Any]] {
        let any: Any = try json(r)
        return try XCTUnwrap(any as? [[String: Any]])
    }

    func testSettingsMustBeComplete() {
        XCTAssertNotNil(CDP.Config(url: "https://example.supabase.co", key: "k"))
        XCTAssertNil(CDP.Config(url: "", key: "k"))
        XCTAssertNil(CDP.Config(url: "http://example.supabase.co", key: "k"))
        XCTAssertNil(CDP.Config(url: "https://example.supabase.co", key: " "))
    }

    func testSigningInAsAGuest() throws {
        let r = CDP.signUp(config)
        XCTAssertEqual(r.url?.absoluteString, "https://example.supabase.co/auth/v1/signup")
        XCTAssertEqual(r.httpMethod, "POST")
        XCTAssertEqual(r.value(forHTTPHeaderField: "apikey"), "sb_publishable_test")
        XCTAssertNil(r.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(r.httpBody, Data("{}".utf8))
        let answer = Data(#"{"access_token":"a1","refresh_token":"r1","expires_in":3600,"expires_at":1796603600,"token_type":"bearer","user":{"id":"u-1","is_anonymous":true}}"#.utf8)
        let s = try CDP.session(from: answer)
        XCTAssertEqual(s, CDP.Session(accessToken: "a1", refreshToken: "r1",
                                      expiresAt: Date(timeIntervalSince1970: 1_796_603_600), readerID: "u-1"))
        XCTAssertTrue(s.expires(within: 120, now: Date(timeIntervalSince1970: 1_796_603_500)))
        XCTAssertFalse(s.expires(within: 120, now: Date(timeIntervalSince1970: 1_796_600_000)))
        let refresh = CDP.refresh(config, s)
        XCTAssertEqual(refresh.url?.absoluteString, "https://example.supabase.co/auth/v1/token?grant_type=refresh_token")
        let refreshBody: Any = try json(refresh)
        let body = try XCTUnwrap(refreshBody as? [String: String])
        XCTAssertEqual(body, ["refresh_token": "r1"])
    }

    func testEventsGoAsRowsWithTheSameKeys() throws {
        let edition = UUID()
        let a = event("story_left", story: "S1", data: ["read": .number(0.7), "counts_as_read": .flag(true)])
        let b = ReaderEvent(at: a.at, kind: "app_opened", editionID: edition, appVersion: "0.1 (170)")
        let r = CDP.send(config, session, events: [a, b])
        XCTAssertEqual(r.url?.absoluteString, "https://example.supabase.co/rest/v1/events?on_conflict=id")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Authorization"), "Bearer access")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Prefer"), "resolution=ignore-duplicates,return=minimal")
        let list = try rows(r)
        XCTAssertEqual(list.count, 2)
        let keys: Set<String> = ["id", "at", "kind", "story_id", "edition_id", "app_version", "data"]
        XCTAssertEqual(Set(list[0].keys), keys)
        XCTAssertEqual(Set(list[1].keys), keys, "every row has every key")
        XCTAssertEqual(list[0]["id"] as? String, a.id.uuidString.lowercased())
        XCTAssertEqual(list[0]["at"] as? String, "2026-12-06T23:33:20.250Z")
        XCTAssertEqual(list[0]["story_id"] as? String, "S1")
        XCTAssertTrue(list[1]["story_id"] is NSNull)
        XCTAssertTrue(list[0]["edition_id"] is NSNull)
        XCTAssertEqual(list[1]["edition_id"] as? String, edition.uuidString.lowercased())
        let data = try XCTUnwrap(list[0]["data"] as? [String: Any])
        XCTAssertEqual(data["read"] as? Double, 0.7)
    }

    func testAnEditionGoesWithItsStoriesAndWhyEachIsThere() throws {
        let e = EditionRecord(kind: "morning", startedAt: Date(timeIntervalSince1970: 1_796_600_000), stories: ["S1", "S2"],
                              why: [Why(.top, rank: 1), Why(.saved)])
        let rs = CDP.send(config, session, editions: [e])
        XCTAssertEqual(rs.map { $0.url?.absoluteString ?? "" }, [
            "https://example.supabase.co/rest/v1/editions?on_conflict=id",
            "https://example.supabase.co/rest/v1/edition_stories?on_conflict=edition_id,position",
        ])
        let edition = try rows(rs[0])
        XCTAssertEqual(edition[0]["kind"] as? String, "morning")
        XCTAssertEqual(edition[0]["size"] as? Int, 2)
        let stories = try rows(rs[1])
        XCTAssertEqual(stories.map { $0["position"] as? Int }, [0, 1])
        XCTAssertEqual(stories.map { $0["story_id"] as? String }, ["S1", "S2"])
        XCTAssertEqual((stories[0]["reasons"] as? [String: Any])?["rule"] as? String, "top")
        XCTAssertEqual((stories[1]["reasons"] as? [String: Any])?["rule"] as? String, "saved")
    }

    func testTheReadersRowIsMadeOrUpdated() throws {
        let r = CDP.saveProfile(config, session, CDP.Profile(appVersion: "0.1 (170)", device: "iPhone17,1", feedbackPhone: "ab12cd34"))
        XCTAssertEqual(r.url?.absoluteString, "https://example.supabase.co/rest/v1/readers?on_conflict=id")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Prefer"), "resolution=merge-duplicates,return=minimal")
        let any: Any = try json(r)
        let row = try XCTUnwrap(any as? [String: String])
        XCTAssertEqual(row, ["app_version": "0.1 (170)", "device": "iPhone17,1", "feedback_phone": "ab12cd34"])
    }

    /// The reader's editions, their times and reminders go in the same row (the readers table's plan, times and
    /// settings).
    func testTheReadersRowHasTheirEditions() throws {
        var e = EditionSchedule()
        e.set(.early, to: 8 * 60 + 15)
        e.reminders = [.late]
        let p = CDP.Profile(appVersion: "0.1 (170)", device: "iPhone17,1", feedbackPhone: "ab12cd34", schedule: e,
                            reminders: "allowed", onboarding: "1a")
        let any: Any = try json(CDP.saveProfile(config, session, p))
        let row = try XCTUnwrap(any as? [String: Any])
        XCTAssertEqual(row["onboarding_version"] as? String, "1a")
        XCTAssertEqual(row["plan"] as? String, "two")
        XCTAssertEqual(row["early_at"] as? String, "08:15:00")
        XCTAssertEqual(row["late_at"] as? String, "17:00:00")
        XCTAssertEqual(row["daily_at"] as? String, "07:00:00")
        let settings = try XCTUnwrap(row["settings"] as? [String: Any])
        XCTAssertEqual(settings["reminders"] as? [String], ["late"])
        XCTAssertEqual(settings["notifications"] as? String, "allowed")
        XCTAssertEqual(row["feedback_phone"] as? String, "ab12cd34")
    }
}
