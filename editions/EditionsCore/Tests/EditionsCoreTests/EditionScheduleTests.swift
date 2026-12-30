import XCTest
@testable import EditionsCore

/// The reader's editions and when they come (edition-engine.md; the owner, Dec. 6, 2026: reminders when the
/// Early and Late editions are ready, at times the reader sets).
final class EditionScheduleTests: XCTestCase {
    /// A clock nine hours behind UTC, with no clock changes.
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: -9 * 3600)!
        return c
    }()

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    func testItStartsWithTwoEditionsAt7And5WithReminders() {
        let s = EditionSchedule()
        XCTAssertEqual(s.plan, .two)
        XCTAssertEqual(s.early, 7 * 60)
        XCTAssertEqual(s.late, 17 * 60)
        XCTAssertEqual(s.reminders, [.early, .late, .daily])
        XCTAssertEqual(s.editions.map(\.edition), [.early, .late])
        XCTAssertEqual(s.reminded.map(\.at), [7 * 60, 17 * 60])
        XCTAssertEqual(EditionSchedule.Edition.early.size, 8)
        XCTAssertEqual(EditionSchedule.Edition.daily.size, 16)
    }

    /// The edition on screen is the last one due: the Early from its time until the Late's, the Late until the
    /// next morning's Early.
    func testTheEditionDueIsTheLastToStart() {
        var s = EditionSchedule()
        s.set(.early, to: 7 * 60 + 30)
        let cases: [(Date, EditionSchedule.Edition, Date)] = [
            (at(7, 7, 29), .late, at(6, 17)),
            (at(7, 7, 30), .early, at(7, 7, 30)),
            (at(7, 12), .early, at(7, 7, 30)),
            (at(7, 16, 59), .early, at(7, 7, 30)),
            (at(7, 17), .late, at(7, 17)),
            (at(7, 23, 59), .late, at(7, 17)),
            (at(1, 2), .late, at(30, 17, month: 11)),
        ]
        for (date, edition, start) in cases {
            let slot = s.slot(at: date, calendar: calendar)
            XCTAssertEqual(slot.edition, edition, "\(date)")
            XCTAssertEqual(slot.start, start, "\(date)")
        }
    }

    func testTheNextEditionIsTheFirstToStartAfter() {
        let s = EditionSchedule()
        XCTAssertEqual(s.next(after: at(7, 6), calendar: calendar), .init(edition: .early, start: at(7, 7)))
        XCTAssertEqual(s.next(after: at(7, 7), calendar: calendar), .init(edition: .late, start: at(7, 17)))
        XCTAssertEqual(s.next(after: at(7, 18), calendar: calendar), .init(edition: .early, start: at(8, 7)))
    }

    /// One Daily Edition, in the morning or the afternoon.
    func testADailyEditionComesOnceADayAtItsTime() {
        var s = EditionSchedule(plan: .daily)
        s.set(.daily, to: 16 * 60)
        XCTAssertEqual(s.daily, 16 * 60, "the afternoon is allowed")
        XCTAssertEqual(s.editions.map(\.edition), [.daily])
        XCTAssertEqual(s.slot(at: at(7, 15), calendar: calendar), .init(edition: .daily, start: at(6, 16)))
        XCTAssertEqual(s.slot(at: at(7, 16), calendar: calendar), .init(edition: .daily, start: at(7, 16)))
        XCTAssertEqual(s.next(after: at(7, 16), calendar: calendar), .init(edition: .daily, start: at(8, 16)))
        XCTAssertEqual(s.reminded.map(\.edition), [.daily])
    }

    /// Each time stays within its edition's hours: 7 to 11 a.m. for the Early, 3 to 7 p.m. for the Late.
    func testTimesStayWithinTheirHours() {
        var s = EditionSchedule()
        s.set(.early, to: 12 * 60)
        XCTAssertEqual(s.early, 11 * 60)
        s.set(.early, to: 5 * 60)
        XCTAssertEqual(s.early, 7 * 60)
        s.set(.late, to: 14 * 60)
        XCTAssertEqual(s.late, 15 * 60)
        s.set(.late, to: 22 * 60)
        XCTAssertEqual(s.late, 19 * 60)
        s.set(.daily, to: 14 * 60)
        XCTAssertEqual(s.daily, 15 * 60)
        s.set(.daily, to: 12 * 60)
        XCTAssertEqual(s.daily, 11 * 60)
        s.set(.early, to: 8 * 60 + 45)
        XCTAssertEqual(s.early, 8 * 60 + 45, "any minute within the hours")
    }

    /// Kept on the phone: a missing or unreadable part takes its starting value.
    func testItIsKeptAndReadBack() throws {
        var s = EditionSchedule(plan: .daily, daily: 16 * 60 + 15, reminders: [.daily])
        s.set(.early, to: 9 * 60)
        let back = try JSONDecoder().decode(EditionSchedule.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back, s)
        XCTAssertEqual(try JSONDecoder().decode(EditionSchedule.self, from: Data("{}".utf8)), EditionSchedule())
        let odd = try JSONDecoder().decode(EditionSchedule.self, from: Data("{\"plan\":\"x\",\"early\":100}".utf8))
        XCTAssertEqual(odd.plan, .two)
        XCTAssertEqual(odd.early, 7 * 60)
    }

    /// An edition made ready in the background is shown as it is for two hours; then newer stories are looked for first,
    /// unless the reader has had it on screen. One made from stories fetched before its time is always made again.
    func testAnEditionMadeReadyWaitsTwoHours() {
        let slot = EditionSchedule.Slot(edition: .late, start: at(7, 17))
        func again(_ fetched: Date?, unopened: Bool, _ now: Date) -> Bool {
            EditionSchedule.needsNewStories(slot, fetched: fetched, unopened: unopened, now: now)
        }
        XCTAssertFalse(again(at(7, 17, 5), unopened: true, at(7, 17, 6)))
        XCTAssertFalse(again(at(7, 17, 5), unopened: true, at(7, 19, 5)))
        XCTAssertTrue(again(at(7, 17, 5), unopened: true, at(7, 19, 6)))
        XCTAssertTrue(again(at(7, 17, 5), unopened: true, at(7, 21)))
        XCTAssertFalse(again(at(7, 17, 5), unopened: false, at(7, 21)), "the reader has opened it")
        XCTAssertTrue(again(at(7, 16, 55), unopened: false, at(7, 17, 1)), "from before its time")
        XCTAssertTrue(again(nil, unopened: false, at(7, 17, 1)))
        XCTAssertFalse(again(at(7, 17), unopened: true, at(7, 17)))
    }

    /// iOS is asked to wake the app at the next edition's time, or soon if the one due now isn't ready.
    func testIOSIsAskedToWakeTheAppAtTheNextEdition() {
        let s = EditionSchedule()
        XCTAssertEqual(s.wake(after: at(7, 9), ready: true, calendar: calendar), at(7, 17))
        XCTAssertEqual(s.wake(after: at(7, 17, 2), ready: true, calendar: calendar), at(8, 7))
        XCTAssertEqual(s.wake(after: at(7, 17, 2), ready: false, calendar: calendar), at(7, 17, 17))
        XCTAssertEqual(s.wake(after: at(7, 16, 50), ready: false, calendar: calendar), at(7, 17), "not past the next one")
        let daily = EditionSchedule(plan: .daily, daily: 8 * 60)
        XCTAssertEqual(daily.wake(after: at(7, 8, 5), ready: true, calendar: calendar), at(8, 8))
    }

    func testTimesReadAsOnAClock() {
        XCTAssertEqual(EditionSchedule.clock(7 * 60), "7:00 a.m.")
        XCTAssertEqual(EditionSchedule.clock(17 * 60 + 30), "5:30 p.m.")
        XCTAssertEqual(EditionSchedule.clock(11 * 60 + 5), "11:05 a.m.")
        XCTAssertEqual(EditionSchedule.clock(12 * 60), "12:00 p.m.")
    }

    /// On the day the clocks go forward, the Early Edition still comes at 7 on the clock.
    func testTheClockChangeKeepsTheTime() throws {
        guard let zone = TimeZone(identifier: "America/Anchorage") else {
            throw XCTSkip("no time zone data on this machine")
        }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        let s = EditionSchedule()
        let morning = c.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 8))!
        let slot = s.slot(at: morning, calendar: c)
        XCTAssertEqual(slot.edition, .early)
        XCTAssertEqual(c.component(.hour, from: slot.start), 7)
        XCTAssertEqual(c.component(.day, from: slot.start), 8)
        let before = s.slot(at: c.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 6))!, calendar: c)
        XCTAssertEqual(before.edition, .late)
        XCTAssertEqual(c.component(.hour, from: before.start), 17)
        XCTAssertEqual(c.component(.day, from: before.start), 7)
    }
}
