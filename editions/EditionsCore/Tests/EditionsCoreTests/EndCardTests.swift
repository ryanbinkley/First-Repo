import XCTest
@testable import EditionsCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The end card: the reader's day in numbers, the forgiving streak, the surprise it picks, the daylight and the
/// weather line. Made-up stories and forecasts.
final class EndCardTests: XCTestCase {
    let town = Town.anchorage

    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        town.calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    func clock(_ date: Date?) -> String {
        guard let date else { return "-" }
        let c = town.calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour!, c.minute!)
    }

    // MARK: Reading days

    func testADayIsTheSameNumberAllDayAndTheNextIsOneMore() {
        let cal = town.calendar
        let morning = ReadingDays.dayNumber(at(2026, 12, 10, 0), calendar: cal)
        XCTAssertEqual(ReadingDays.dayNumber(at(2026, 12, 10, 23), calendar: cal), morning)
        XCTAssertEqual(ReadingDays.dayNumber(at(2026, 12, 11, 1), calendar: cal), morning + 1)
    }

    func testAStoryReadOverTwoVisitsCountsItsWordsOnce() {
        var r = ReadingDays()
        r.credit(story: "a", wordsRead: 400, seconds: 90, on: 100)
        r.credit(story: "a", wordsRead: 1000, seconds: 200, on: 100)
        // Read less of it on a later visit (all visits together can't go down): nothing more.
        r.credit(story: "a", wordsRead: 900, seconds: 200, on: 101)
        XCTAssertEqual(r.day(100).words, 1000)
        XCTAssertEqual(r.day(100).seconds, 200, accuracy: 0.001)
        XCTAssertEqual(r.day(101).words, 0)
        XCTAssertEqual(r.totalWords, 1000)
    }

    func testPlacesAreKeptInOrderOnce() {
        var r = ReadingDays()
        r.storyRead(place: .matSu, on: 5)
        r.storyRead(place: .anchorage, on: 5)
        r.storyRead(place: .matSu, on: 5)
        r.storyRead(place: nil, on: 5)
        XCTAssertEqual(r.day(5).places, ["mat_su", "anchorage"])
        XCTAssertEqual(r.day(5).stories, 4)
    }

    func testTheStreakCountsDaysReadInARow() {
        var r = ReadingDays()
        for d in 10...14 { r.storyRead(place: nil, on: d) }
        XCTAssertEqual(r.streak(today: 14), 5)
        // Today not read yet: the streak to yesterday stands.
        XCTAssertEqual(r.streak(today: 15), 5)
        // Two days without: it's over.
        XCTAssertEqual(r.streak(today: 16), 0)
    }

    func testOneMissedDayAWeekIsForgiven() {
        var r = ReadingDays()
        // Read days 1-3, missed 4, read 5-8: one miss forgiven, seven days read.
        for d in [1, 2, 3, 5, 6, 7, 8] { r.editionFinished(on: d) }
        XCTAssertEqual(r.streak(today: 8), 7)
        // A second miss within the week isn't forgiven: day 7 is, day 4 isn't (9, 8, 6 and 5 count).
        var s = ReadingDays()
        for d in [1, 2, 3, 5, 6, 8, 9] { s.editionFinished(on: d) }
        XCTAssertEqual(s.streak(today: 9), 4)
        // Two days missed in a row aren't forgiven.
        var t = ReadingDays()
        for d in [1, 2, 5, 6] { t.editionFinished(on: d) }
        XCTAssertEqual(t.streak(today: 6), 2)
    }

    func testMilestones() {
        var r = ReadingDays()
        for d in 1...7 { r.storyRead(place: nil, on: d) }
        XCTAssertTrue(r.streakMilestone(today: 7))
        XCTAssertFalse(r.streakMilestone(today: 6))
        r.credit(story: "a", wordsRead: 9_000, seconds: 1, on: 6)
        XCTAssertNil(r.wordMilestone(today: 6))
        r.credit(story: "b", wordsRead: 2_000, seconds: 1, on: 7)
        XCTAssertEqual(r.wordMilestone(today: 7), 10_000)
    }

    func testOldDaysAreForgottenButTheirWordsStayInTheTotal() {
        var r = ReadingDays()
        r.credit(story: "a", wordsRead: 500, seconds: 1, on: 1)
        r.credit(story: "b", wordsRead: 700, seconds: 1, on: 1 + ReadingDays.keptDays)
        XCTAssertEqual(r.day(1).words, 0)
        XCTAssertEqual(r.totalWords, 1200)
        let data = try! JSONEncoder().encode(r)
        XCTAssertEqual(try! JSONDecoder().decode(ReadingDays.self, from: data), r)
    }

    // MARK: The surprise

    func facts() -> EndCardFacts {
        var f = EndCardFacts()
        f.wordsToday = 2_400
        f.secondsToday = 600
        f.storiesToday = 3
        f.placesToday = [.anchorage, .statewide, .rural]
        f.streak = 4
        f.reporter = true
        f.postcard = true
        f.saved = 2
        return f
    }

    func testCandidatesAreWhatTheReaderHasEarnedToday() {
        XCTAssertEqual(EndCardPick.candidates(facts()),
                       [.wordsRead, .streak, .places, .reporter, .postcard, .rateEdition, .saved])
        var f = EndCardFacts()
        f.wordsToday = 200
        f.streak = 1
        f.placesToday = [.anchorage, .statewide]
        XCTAssertEqual(EndCardPick.candidates(f), [])
        f.rated = true
        f.storiesToday = 2
        XCTAssertEqual(EndCardPick.candidates(f), [])
    }

    func testTheSameEditionAlwaysGetsTheSameSurpriseAndNotLastTimes() {
        let seed = EndCardPick.seed("edition-1")
        let a = EndCardPick.pick(facts(), last: nil, seed: seed)
        XCTAssertEqual(EndCardPick.pick(facts(), last: nil, seed: seed).surprise, a.surprise)
        XCTAssertNotNil(a.surprise)
        for i in 0..<50 {
            let p = EndCardPick.pick(facts(), last: .postcard, seed: EndCardPick.seed("e\(i)"))
            XCTAssertNotEqual(p.surprise, .postcard)
        }
        // Every kind comes up.
        let seen = Set((0..<200).compactMap { EndCardPick.pick(facts(), last: nil, seed: EndCardPick.seed("x\($0)")).surprise })
        XCTAssertEqual(seen.count, EndCardPick.candidates(facts()).count)
    }

    func testAMilestoneComesFirst() {
        var f = facts()
        f.streak = 7
        f.streakMilestone = true
        for i in 0..<20 { XCTAssertEqual(EndCardPick.pick(f, last: .streak, seed: UInt64(i)).surprise, .streak) }
        var g = facts()
        g.wordMilestone = 50_000
        for i in 0..<20 { XCTAssertEqual(EndCardPick.pick(g, last: nil, seed: UInt64(i)).surprise, .wordsRead) }
    }

    func testTheHeldOutShareGetsThePlainCard() {
        let picks = (0..<1000).map { EndCardPick.pick(facts(), last: nil, seed: EndCardPick.seed("h\($0)"), holdOut: 0.1) }
        let held = picks.filter(\.heldOut)
        XCTAssertTrue((60...140).contains(held.count), "\(held.count) of 1000 held out")
        XCTAssertTrue(held.allSatisfy { $0.surprise == nil && !$0.candidates.isEmpty })
        // With only one candidate, it shows even if it was last.
        var f = EndCardFacts()
        f.postcard = true
        XCTAssertEqual(EndCardPick.pick(f, last: .postcard, seed: 1).surprise, .postcard)
        XCTAssertNil(EndCardPick.pick(EndCardFacts(), last: nil, seed: 1).surprise)
    }

    func testWords() {
        XCTAssertEqual(EndCardText.words(3240), "3,240 words today")
        XCTAssertEqual(EndCardText.grouped(1_000_000), "1,000,000")
        XCTAssertEqual(EndCardText.grouped(999), "999")
        XCTAssertEqual(EndCardText.wordsLine(words: 3300, seconds: 840), "About 12 pages of a paperback, in 14 minutes.")
        XCTAssertNil(EndCardText.wordsLine(words: 400, seconds: 100))
        XCTAssertEqual(EndCardText.places([.anchorage, .matSu, .rural]),
                       "You read about Anchorage, the Mat-Su and rural Alaska today.")
        XCTAssertEqual(EndCardText.places([.anchorage, .kenai]), "You read about Anchorage and the Kenai Peninsula today.")
        XCTAssertEqual(facts().namedPlaces, [.anchorage, .rural])
        XCTAssertEqual(EndCardText.saved(1), "1 story saved for later")
        XCTAssertEqual(EndCardText.postcard(12, of: 31), "Postcard 12 of 31")
        XCTAssertEqual(EndCardText.firstSentence("Pat covers the Mat-Su. Before that, Juneau."), "Pat covers the Mat-Su.")
        XCTAssertEqual(EndCardText.streak(5), "5 days in a row")
        var f = EndCardFacts()
        f.daylight = true
        XCTAssertEqual(EndCardPick.candidates(f), [.daylight])
    }

    // MARK: Daylight (the almanac's times for Anchorage, within two minutes)

    func testAnchoragesShortestAndLongestDays() {
        let winter = Daylight.day(at(2026, 12, 21), in: town)
        XCTAssertEqual(clock(winter.sunrise), "10:15")
        XCTAssertEqual(clock(winter.sunset), "15:42")
        XCTAssertEqual(winter.length / 60, 5 * 60 + 27, accuracy: 2)
        let summer = Daylight.day(at(2026, 6, 21), in: town)
        XCTAssertEqual(summer.length / 60, 19 * 60 + 22, accuracy: 2)
        XCTAssertEqual(clock(summer.sunset), "23:43")
    }

    func testTheDaylightLine() {
        XCTAssertEqual(Daylight.lengthText(5 * 3600 + 40 * 60 + 20), "5 hours 40 minutes")
        XCTAssertEqual(Daylight.lengthText(3600 + 60), "1 hour 1 minute")
        XCTAssertEqual(Daylight.changeText(at(2026, 12, 10), in: town), "2 minutes 19 seconds less than yesterday")
        XCTAssertEqual(Daylight.line(at(2026, 12, 10), in: town),
                       "5 hours 40 minutes of daylight in Anchorage, 2 minutes 19 seconds less than yesterday.")
        XCTAssertTrue(Daylight.line(at(2026, 3, 21), in: town).hasSuffix("more than yesterday."))
        // Polar night and midnight sun, far north.
        let north = Town(name: "Utqiaġvik", latitude: 71.29, longitude: -156.79)
        XCTAssertEqual(Daylight.line(at(2026, 12, 21), in: north), "No sunrise in Utqiaġvik today.")
        XCTAssertEqual(Daylight.line(at(2026, 6, 21), in: north), "The sun doesn’t set in Utqiaġvik today.")
    }

    // MARK: Weather (a made-up forecast in the National Weather Service's shape)

    func testTheWeatherLine() throws {
        let points = #"{"properties":{"forecast":"https://api.weather.gov/gridpoints/AFC/1,2/forecast"}}"#
        XCTAssertEqual(Weather.forecastURL(Data(points.utf8))?.absoluteString,
                       "https://api.weather.gov/gridpoints/AFC/1,2/forecast")
        XCTAssertNil(Weather.forecastURL(Data(#"{"properties":{}}"#.utf8)))
        let forecast = """
        {"properties":{"periods":[
          {"number":1,"name":"This Afternoon","startTime":"2026-12-10T12:00:00-09:00","endTime":"2026-12-10T18:00:00-09:00",
           "isDaytime":true,"temperature":28,"temperatureUnit":"F","shortForecast":"Light Snow Likely"},
          {"number":2,"name":"Tonight","startTime":"2026-12-10T18:00:00-09:00","endTime":"2026-12-11T06:00:00-09:00",
           "isDaytime":false,"temperature":12,"temperatureUnit":"F","shortForecast":"Mostly Cloudy"}]}}
        """
        let periods = try XCTUnwrap(Weather.periods(Data(forecast.utf8)))
        XCTAssertEqual(periods.count, 2)
        let afternoon = try XCTUnwrap(Weather.current(periods, now: at(2026, 12, 10, 13)))
        XCTAssertEqual(Weather.line(afternoon, in: town), "This afternoon in Anchorage: light snow likely, high 28°.")
        let night = try XCTUnwrap(Weather.current(periods, now: at(2026, 12, 10, 19)))
        XCTAssertEqual(Weather.line(night, in: town), "Tonight in Anchorage: mostly cloudy, low 12°.")
        XCTAssertNil(Weather.periods(Data(#"{"properties":{"periods":[]}}"#.utf8)))
        let r = Weather.points(town)
        XCTAssertEqual(r.url?.absoluteString, "https://api.weather.gov/points/61.2181,-149.9003")
        XCTAssertEqual(r.value(forHTTPHeaderField: "User-Agent"), Weather.userAgent)
    }
}
