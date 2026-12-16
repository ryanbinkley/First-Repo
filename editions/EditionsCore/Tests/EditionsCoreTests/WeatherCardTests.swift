import XCTest
@testable import EditionsCore

/// The iPad's weather card on the edition screen (the owner, Dec. 16, 2026: "today's weather in Anchorage"):
/// the forecast now and next, in words, with its symbols, and the day's sun. Made-up forecasts in the National
/// Weather Service's shape.
final class WeatherCardTests: XCTestCase {
    let town = Town.anchorage

    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        town.calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    let forecast = """
    {"properties":{"periods":[
      {"number":1,"name":"This Afternoon","startTime":"2026-12-10T12:00:00-09:00","endTime":"2026-12-10T18:00:00-09:00",
       "isDaytime":true,"temperature":28,"temperatureUnit":"F","shortForecast":"Light Snow Likely",
       "windSpeed":"5 to 10 mph","windDirection":"NW",
       "probabilityOfPrecipitation":{"unitCode":"wmoUnit:percent","value":60}},
      {"number":2,"name":"Tonight","startTime":"2026-12-10T18:00:00-09:00","endTime":"2026-12-11T06:00:00-09:00",
       "isDaytime":false,"temperature":12,"temperatureUnit":"F","shortForecast":"Mostly Cloudy",
       "windSpeed":"0 mph","windDirection":"","probabilityOfPrecipitation":{"unitCode":"wmoUnit:percent","value":null}},
      {"number":3,"name":"Friday","startTime":"2026-12-11T06:00:00-09:00","endTime":"2026-12-11T18:00:00-09:00",
       "isDaytime":true,"temperature":24,"temperatureUnit":"F","shortForecast":"Partly Sunny"},
      {"number":4,"name":"Friday Night","startTime":"2026-12-11T18:00:00-09:00","endTime":"2026-12-12T06:00:00-09:00",
       "isDaytime":false,"temperature":9,"temperatureUnit":"F","shortForecast":"Clear"}]}}
    """

    func testNowAndTheTwoAfter() throws {
        let periods = try XCTUnwrap(Weather.periods(Data(forecast.utf8)))
        XCTAssertEqual(Weather.today(periods, now: at(2026, 12, 10, 13)).map(\.name),
                       ["This Afternoon", "Tonight", "Friday"])
        XCTAssertEqual(Weather.today(periods, now: at(2026, 12, 10, 20)).map(\.name),
                       ["Tonight", "Friday", "Friday Night"])
        XCTAssertEqual(Weather.today(periods, now: at(2026, 12, 11, 19)).map(\.name), ["Friday Night"])
        XCTAssertEqual(Weather.today(periods, now: at(2026, 12, 13)), [])
        XCTAssertEqual(Weather.current(periods, now: at(2026, 12, 10, 20))?.name, "Tonight")
    }

    func testTheCardsWords() throws {
        let periods = try XCTUnwrap(Weather.periods(Data(forecast.utf8)))
        let afternoon = periods[0], night = periods[1], friday = periods[2], late = periods[3]
        XCTAssertEqual(Weather.name(afternoon), "This afternoon")
        XCTAssertEqual(Weather.name(late), "Friday night")
        XCTAssertEqual(Weather.forecast(afternoon), "Light snow likely")
        XCTAssertEqual(Weather.temperature(afternoon), "High 28°")
        XCTAssertEqual(Weather.temperature(night), "Low 12°")
        XCTAssertEqual(afternoon.chance, 60)
        XCTAssertNil(night.chance)
        XCTAssertNil(friday.chance)
        XCTAssertEqual(Weather.details(afternoon), "60% chance · NW wind 5 to 10 mph")
        // No wind and no chance given: nothing more to say.
        XCTAssertNil(Weather.details(night))
        XCTAssertNil(Weather.details(friday))
        XCTAssertEqual(Weather.details(Weather.Period(name: "Today", temperature: 30, isDaytime: true,
                                                      shortForecast: "Sunny", windSpeed: "15 mph")),
                       "Wind 15 mph")
        // The end card's line is as it was.
        XCTAssertEqual(Weather.line(afternoon, in: town), "This afternoon in Anchorage: light snow likely, high 28°.")
    }

    func testSymbols() {
        func symbol(_ s: String, day: Bool = true) -> String {
            Weather.symbol(Weather.Period(name: "Today", temperature: 30, isDaytime: day, shortForecast: s))
        }
        XCTAssertEqual(symbol("Light Snow Likely"), "cloud.snow")
        XCTAssertEqual(symbol("Snow Showers"), "cloud.snow")
        XCTAssertEqual(symbol("Rain And Snow"), "cloud.sleet")
        XCTAssertEqual(symbol("Freezing Drizzle"), "cloud.sleet")
        XCTAssertEqual(symbol("Rain Showers Likely"), "cloud.rain")
        XCTAssertEqual(symbol("Chance Thunderstorms"), "cloud.bolt.rain")
        XCTAssertEqual(symbol("Patchy Fog"), "cloud.fog")
        XCTAssertEqual(symbol("Areas Of Smoke"), "smoke")
        XCTAssertEqual(symbol("Partly Sunny"), "cloud.sun")
        XCTAssertEqual(symbol("Partly Cloudy", day: false), "cloud.moon")
        XCTAssertEqual(symbol("Mostly Cloudy"), "cloud")
        XCTAssertEqual(symbol("Sunny"), "sun.max")
        XCTAssertEqual(symbol("Clear", day: false), "moon.stars")
        XCTAssertEqual(symbol("Breezy"), "wind")
        XCTAssertEqual(symbol("Something New"), "thermometer.medium")
    }

    /// The made-up forecast the UI test's demo stories show: it covers the next day, whenever the test runs.
    func testTheDemoForecast() {
        let now = at(2026, 12, 10, 13)
        let demo = Weather.demo(now: now)
        XCTAssertEqual(Weather.today(demo, now: now).count, 3)
        XCTAssertEqual(Weather.today(demo, now: now.addingTimeInterval(20 * 3600)).count, 1)
    }

    // MARK: The sun

    func testTimesInAPStyle() {
        XCTAssertEqual(APStyle.time(at(2026, 12, 16, 10, 13), in: town), "10:13 a.m.")
        XCTAssertEqual(APStyle.time(at(2026, 12, 16, 15, 0), in: town), "3 p.m.")
        XCTAssertEqual(APStyle.time(at(2026, 12, 16, 15, 5), in: town), "3:05 p.m.")
        XCTAssertEqual(APStyle.time(at(2026, 12, 16, 12, 0), in: town), "noon")
        XCTAssertEqual(APStyle.time(at(2026, 12, 16, 0, 0), in: town), "midnight")
        XCTAssertEqual(APStyle.time(at(2026, 12, 16, 0, 30), in: town), "12:30 a.m.")
        // To the nearest minute.
        XCTAssertEqual(APStyle.time(at(2026, 12, 16, 10, 13).addingTimeInterval(40), in: town), "10:14 a.m.")
        XCTAssertEqual(APStyle.day(at(2026, 12, 16), in: town), "Wednesday, Dec. 16")
        XCTAssertEqual(APStyle.day(at(2026, 9, 3), in: town), "Thursday, Sept. 3")
        XCTAssertEqual(APStyle.day(at(2026, 6, 21), in: town), "Sunday, June 21")
    }

    func testTheDaylightLineWithoutTheTown() {
        XCTAssertEqual(Daylight.line(at(2026, 12, 10), in: town, naming: false),
                       "5 hours 40 minutes of daylight, 2 minutes 19 seconds less than yesterday.")
        let north = Town(name: "Utqiaġvik", latitude: 71.2906, longitude: -156.7886)
        XCTAssertEqual(Daylight.line(at(2026, 12, 21), in: north, naming: false), "No sunrise today.")
    }
}
