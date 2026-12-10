import XCTest
@testable import EditionsCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The scenery behind the end of an edition: morning shots for the Early Edition, evening ones for the Late,
/// a different one each day. Made-up photos.
final class SceneryTests: XCTestCase {
    var anchorage: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Anchorage")!
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        anchorage.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func scene(_ id: String, _ light: Scenery.Light) -> Scenery {
        Scenery(id: id, url: "https://example.com/resizer/v2/\(id).jpg?auth=x", width: 4000, height: 2666,
                light: light, hand: HandFraming(zoom: 0.51, focusX: 0.4, focusY: 0.5), caption: "Made up")
    }

    lazy var all: [Scenery] = [scene("m2", .morning), scene("e1", .evening), scene("m1", .morning),
                               scene("e2", .evening), scene("m3", .morning)]

    func testTheEarlyEditionEndsOnMorningAndTheLateOnEvening() {
        XCTAssertEqual(Scenery.light(for: .early, at: at(10, 19), calendar: anchorage), .morning)
        XCTAssertEqual(Scenery.light(for: .late, at: at(10, 8), calendar: anchorage), .evening)
        // A Daily Edition, and More of Today, by the time: before 2 p.m., morning.
        XCTAssertEqual(Scenery.light(for: .daily, at: at(10, 7), calendar: anchorage), .morning)
        XCTAssertEqual(Scenery.light(for: .daily, at: at(10, 13, 59), calendar: anchorage), .morning)
        XCTAssertEqual(Scenery.light(for: .daily, at: at(10, 17), calendar: anchorage), .evening)
        XCTAssertEqual(Scenery.light(for: nil, at: at(10, 14), calendar: anchorage), .evening)
    }

    func testEachDayTheNextInTurnAndTheSameAllDay() {
        let days: [String] = (10...16).compactMap {
            Scenery.pick(all, light: .morning, on: at($0, 7), calendar: anchorage)?.id
        }
        // Through all three morning shots in turn, in the order of their IDs, then around again.
        XCTAssertEqual(Set(days.prefix(3)), ["m1", "m2", "m3"])
        XCTAssertEqual(days[3], days[0])
        let order = ["m1", "m2", "m3"]
        for (a, b) in zip(days, days.dropFirst()) {
            XCTAssertEqual(order[(order.firstIndex(of: a)! + 1) % 3], b)
        }
        // The same from early morning to late at night, and whatever order the list came in.
        let morning = Scenery.pick(all, light: .morning, on: at(10, 0, 5), calendar: anchorage)
        XCTAssertEqual(Scenery.pick(Array(all.reversed()), light: .morning, on: at(10, 23, 55), calendar: anchorage),
                       morning)
        // Evening shots for the Late Edition.
        XCTAssertEqual(Scenery.pick(all, light: .evening, on: at(10, 17), calendar: anchorage)?.light, .evening)
    }

    func testWithNoneInItsLightAnotherRatherThanNone() {
        let mornings = all.filter { $0.light == .morning }
        XCTAssertEqual(Scenery.pick(mornings, light: .evening, on: at(10, 17), calendar: anchorage)?.light, .morning)
        XCTAssertNil(Scenery.pick([], light: .evening, on: at(10, 17), calendar: anchorage))
    }

    func testAsAPhotoItsFramedAsTheArtBankSays() {
        let p = scene("m1", .morning).photo
        XCTAssertEqual(p.src, "https://example.com/resizer/v2/m1.jpg?auth=x&width=1600")
        XCTAssertEqual(p.hand, HandFraming(zoom: 0.51, focusX: 0.4, focusY: 0.5))
        XCTAssertEqual(p.width, 4000)
        XCTAssertEqual(p.kind, .scene)
        var bare = scene("m2", .morning)
        bare.url = "https://example.com/resizer/v2/m2.jpg"
        XCTAssertEqual(bare.photo.src, "https://example.com/resizer/v2/m2.jpg?width=1600")
    }

    func testReadFromTheArtBanksRows() throws {
        let json = """
        [{"photo_id": "m1", "url": "https://example.com/m1.jpg", "width": 4000, "height": 2666, "zoom": 0.51,
          "focus_x": 0.4, "focus_y": 0.55, "light": "morning", "caption": "Made up"},
         {"photo_id": "x1", "url": "https://example.com/x1.jpg", "width": 4000, "height": 2666, "zoom": 1,
          "focus_x": 0.5, "focus_y": 0.5, "light": null, "caption": null},
         {"photo_id": "x2", "url": "https://example.com/x2.jpg", "width": 4000, "height": 2666, "zoom": 1,
          "focus_x": 0.5, "focus_y": 0.5, "light": "noon", "caption": ""},
         {"photo_id": "e1", "url": "https://example.com/e1.jpg", "width": 3000, "height": 2000, "zoom": null,
          "focus_x": null, "focus_y": null, "light": "evening", "caption": ""}]
        """
        let list = try XCTUnwrap(Scenery.list(from: Data(json.utf8)))
        // A row without a light it knows is left out.
        XCTAssertEqual(list.map(\.id), ["m1", "e1"])
        XCTAssertEqual(list[0].hand, HandFraming(zoom: 0.51, focusX: 0.4, focusY: 0.55))
        XCTAssertEqual(list[1].hand, HandFraming(zoom: 1, focusX: 0.5, focusY: 0.5))
        XCTAssertEqual(list[1].light, .evening)
        XCTAssertNil(Scenery.list(from: Data("{\"message\": \"no\"}".utf8)))
        // Kept on the phone as it came.
        let back = try JSONDecoder().decode([Scenery].self, from: JSONEncoder().encode(list))
        XCTAssertEqual(back, list)
    }

    func testTheRequestReadsOnlyApprovedScenery() throws {
        let c = CDP.Config(url: URL(string: "https://example.supabase.co")!, key: "sb_publishable_test")
        let s = CDP.Session(accessToken: "access", refreshToken: "refresh", expiresAt: Date(timeIntervalSince1970: 0),
                            readerID: "reader")
        let r = CDP.scenery(c, s)
        XCTAssertEqual(r.httpMethod, "GET")
        XCTAssertNil(r.httpBody)
        let url = try XCTUnwrap(r.url?.absoluteString)
        XCTAssertTrue(url.hasPrefix("https://example.supabase.co/rest/v1/art_bank?"))
        XCTAssertTrue(url.contains("use=eq.scenery"))
        XCTAssertTrue(url.contains("status=eq.approved"))
        XCTAssertTrue(url.contains("light"))
        XCTAssertEqual(r.value(forHTTPHeaderField: "Authorization"), "Bearer access")
        XCTAssertEqual(r.value(forHTTPHeaderField: "apikey"), "sb_publishable_test")
    }
}
