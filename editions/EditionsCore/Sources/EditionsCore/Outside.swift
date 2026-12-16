import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The end card's line about outside today: the daylight (worked out on the phone) and the weather (the
/// National Weather Service's forecast), for a town (the owner, Dec. 10, 2026: "could have one sentence with the
/// weather"). Anchorage for now; a reader's own town later.
public struct Town: Hashable, Sendable {
    public var name: String
    public var latitude: Double
    /// East positive (Alaska's are negative).
    public var longitude: Double
    public var timeZone: String

    public init(name: String, latitude: Double, longitude: Double, timeZone: String = "America/Anchorage") {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.timeZone = timeZone
    }

    public static let anchorage = Town(name: "Anchorage", latitude: 61.2181, longitude: -149.9003)

    public var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: timeZone) ?? .current
        return c
    }
}

/// Sunrise, sunset and the length of the day, by the sunrise equation (the sun's middle 0.833° below the
/// horizon, for refraction and its size): within a minute or two of the almanac's times in Alaska.
public enum Daylight {
    public struct Day: Hashable, Sendable {
        public var sunrise: Date?
        public var sunset: Date?
        /// Seconds of daylight: 0 in the polar night, a whole day under the midnight sun.
        public var length: Double
    }

    /// The day of `date` (on the town's calendar) in `town`.
    public static func day(_ date: Date, in town: Town) -> Day {
        let c = town.calendar.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let noon = utc.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: 12)) ?? date
        let jd: Double = noon.timeIntervalSince1970 / 86400 + 2_440_587.5
        let n: Double = (jd - 2_451_545.0 - 0.0009).rounded(.up)
        let jStar: Double = n + 0.0009 - town.longitude / 360
        let m: Double = (357.5291 + 0.985_600_28 * jStar).truncatingRemainder(dividingBy: 360)
        let mr: Double = m * .pi / 180
        let center: Double = 1.9148 * sin(mr) + 0.0200 * sin(2 * mr) + 0.0003 * sin(3 * mr)
        let lambda: Double = (m + center + 180 + 102.9372).truncatingRemainder(dividingBy: 360)
        let lr: Double = lambda * .pi / 180
        let transit: Double = 2_451_545.0 + jStar + 0.0053 * sin(mr) - 0.0069 * sin(2 * lr)
        let sinD: Double = sin(lr) * sin(23.4397 * .pi / 180)
        let cosD: Double = cos(asin(sinD))
        let phi: Double = town.latitude * .pi / 180
        let cosW: Double = (sin(-0.833 * .pi / 180) - sin(phi) * sinD) / (cos(phi) * cosD)
        if cosW > 1 { return Day(sunrise: nil, sunset: nil, length: 0) }
        if cosW < -1 { return Day(sunrise: nil, sunset: nil, length: 86400) }
        let w: Double = acos(cosW) * 180 / .pi
        func moment(_ j: Double) -> Date { Date(timeIntervalSince1970: (j - 2_440_587.5) * 86400) }
        return Day(sunrise: moment(transit - w / 360), sunset: moment(transit + w / 360),
                   length: 2 * w / 15 * 3600)
    }

    /// Seconds of daylight more (or less, below 0) than the day before.
    public static func change(_ date: Date, in town: Town) -> Double {
        let yesterday: Date = town.calendar.date(byAdding: .day, value: -1, to: date) ?? date
        return day(date, in: town).length - day(yesterday, in: town).length
    }

    /// "5 hours 40 minutes" (to the nearest minute).
    public static func lengthText(_ seconds: Double) -> String {
        let total = Int((seconds / 60).rounded())
        let hours = total / 60, minutes = total % 60
        return "\(hours) \(hours == 1 ? "hour" : "hours") \(minutes) \(minutes == 1 ? "minute" : "minutes")"
    }

    /// "2 minutes 19 seconds less than yesterday", or nil for the same.
    public static func changeText(_ date: Date, in town: Town) -> String? {
        let d: Double = change(date, in: town)
        let secs = Int(abs(d).rounded())
        guard secs >= 1 else { return nil }
        let m = secs / 60, r = secs % 60
        var amount = ""
        if m > 0 { amount = "\(m) \(m == 1 ? "minute" : "minutes")" }
        if r > 0 { amount += (amount.isEmpty ? "" : " ") + "\(r) \(r == 1 ? "second" : "seconds")" }
        return "\(amount) \(d > 0 ? "more" : "less") than yesterday"
    }

    /// "5 hours 40 minutes of daylight in Anchorage, 2 minutes 19 seconds less than yesterday." Without
    /// `naming`, the town is left out (where it's said already, as on the iPad's weather card).
    public static func line(_ date: Date, in town: Town, naming: Bool = true) -> String {
        let today = day(date, in: town)
        let place: String = naming ? " in \(town.name)" : ""
        if today.length <= 0 { return "No sunrise\(place) today." }
        if today.length >= 86400 { return "The sun doesn’t set\(place) today." }
        var s = lengthText(today.length) + " of daylight" + place
        if let c = changeText(date, in: town) { s += ", " + c }
        return s + "."
    }
}

/// Times and dates as the AP writes them, on the town's clock.
public enum APStyle {
    /// "10:13 a.m.", "3 p.m.", "noon", "midnight", to the nearest minute.
    public static func time(_ date: Date, in town: Town) -> String {
        let rounded = Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60).rounded() * 60)
        let c = town.calendar.dateComponents([.hour, .minute], from: rounded)
        let h: Int = c.hour ?? 0, m: Int = c.minute ?? 0
        if m == 0 && h == 12 { return "noon" }
        if m == 0 && h == 0 { return "midnight" }
        let h12: Int = h % 12 == 0 ? 12 : h % 12
        let minutes: String = m == 0 ? "" : (m < 10 ? ":0\(m)" : ":\(m)")
        return "\(h12)\(minutes) \(h < 12 ? "a.m." : "p.m.")"
    }

    /// "Wednesday, Dec. 16"
    public static func day(_ date: Date, in town: Town) -> String {
        let days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        let months = ["Jan.", "Feb.", "March", "April", "May", "June", "July", "Aug.", "Sept.", "Oct.", "Nov.", "Dec."]
        let c = town.calendar.dateComponents([.weekday, .month, .day], from: date)
        let weekday: String = days[max(0, min(6, (c.weekday ?? 1) - 1))]
        let month: String = months[max(0, min(11, (c.month ?? 1) - 1))]
        return "\(weekday), \(month) \(c.day ?? 1)"
    }
}

/// The National Weather Service's forecast for a town: a free public service, asked from the phone.
public enum Weather {
    /// NWS asks callers to name themselves.
    public static let userAgent = "ADN Editions (iPhone app)"

    /// The forecast office's grid point for the town; its `forecast` address is the forecast.
    public static func points(_ town: Town) -> URLRequest {
        let url = URL(string: String(format: "https://api.weather.gov/points/%.4f,%.4f", town.latitude, town.longitude))!
        return request(url)
    }

    public static func request(_ url: URL) -> URLRequest {
        var r = URLRequest(url: url)
        r.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        r.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        r.timeoutInterval = 15
        return r
    }

    /// The forecast's address, from the points answer.
    public static func forecastURL(_ data: Data) -> URL? {
        struct Points: Decodable {
            struct Properties: Decodable { let forecast: String? }
            let properties: Properties
        }
        guard let p = try? JSONDecoder().decode(Points.self, from: data), let s = p.properties.forecast,
              s.hasPrefix("https://") else { return nil }
        return URL(string: s)
    }

    /// One stretch of the forecast: "This Afternoon", "Tonight".
    public struct Period: Codable, Hashable, Sendable {
        public var name: String
        public var temperature: Int
        public var isDaytime: Bool
        public var shortForecast: String
        public var endTime: String?
        /// "5 to 10 mph", "NW"
        public var windSpeed: String?
        public var windDirection: String?
        public var probabilityOfPrecipitation: Amount?

        /// A number the forecast gives with its unit, or none.
        public struct Amount: Codable, Hashable, Sendable {
            public var value: Double?

            public init(value: Double?) { self.value = value }
        }

        public init(name: String, temperature: Int, isDaytime: Bool, shortForecast: String, endTime: String? = nil,
                    windSpeed: String? = nil, windDirection: String? = nil, chance: Int? = nil) {
            self.name = name
            self.temperature = temperature
            self.isDaytime = isDaytime
            self.shortForecast = shortForecast
            self.endTime = endTime
            self.windSpeed = windSpeed
            self.windDirection = windDirection
            self.probabilityOfPrecipitation = chance.map { Amount(value: Double($0)) }
        }

        /// The chance of rain or snow, in percent, when there's one.
        public var chance: Int? {
            guard let v = probabilityOfPrecipitation?.value, v >= 1 else { return nil }
            return Int(v.rounded())
        }
    }

    /// The forecast's periods, in order.
    public static func periods(_ data: Data) -> [Period]? {
        struct Forecast: Decodable {
            struct Properties: Decodable { let periods: [Period] }
            let properties: Properties
        }
        guard let f = try? JSONDecoder().decode(Forecast.self, from: data), !f.properties.periods.isEmpty
        else { return nil }
        return f.properties.periods
    }

    /// The period going on at `now`: the first that hasn't ended.
    public static func current(_ periods: [Period], now: Date) -> Period? {
        today(periods, now: now).first
    }

    /// The iPad's weather card (the owner, Dec. 16, 2026: "a card that lives on the main edition screen in
    /// iPad ... today's weather in Anchorage"): the period going on at `now` and the two after it ("This
    /// afternoon", "Tonight", "Thursday"). None once the forecast has all gone by.
    public static func today(_ periods: [Period], now: Date) -> [Period] {
        let iso = ISO8601DateFormatter()
        guard let i = periods.firstIndex(where: { p in
            guard let e = p.endTime, let end = iso.date(from: e) else { return true }
            return end > now
        }) else { return [] }
        return Array(periods[i..<min(periods.count, i + 3)])
    }

    /// "This afternoon", "Thursday night": the forecast's name, in a sentence's case.
    public static func name(_ p: Period) -> String {
        p.name.prefix(1).uppercased() + p.name.dropFirst().lowercased()
    }

    /// "Light snow likely"
    public static func forecast(_ p: Period) -> String {
        let s: String = p.shortForecast.lowercased()
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    /// "High 28°", "Low 12°"
    public static func temperature(_ p: Period) -> String {
        "\(p.isDaytime ? "High" : "Low") \(p.temperature)°"
    }

    /// "60% chance · NW wind 5 to 10 mph": what else the forecast says, or nil.
    public static func details(_ p: Period) -> String? {
        var parts: [String] = []
        if let c = p.chance { parts.append("\(c)% chance") }
        if let w = p.windSpeed?.trimmingCharacters(in: .whitespaces), !w.isEmpty, w != "0 mph" {
            let from: String = (p.windDirection ?? "").trimmingCharacters(in: .whitespaces)
            parts.append((from.isEmpty ? "Wind " : "\(from) wind ") + w)
        }
        guard !parts.isEmpty else { return nil }
        var s: String = parts.joined(separator: " · ")
        s = s.prefix(1).uppercased() + s.dropFirst()
        return s
    }

    /// The SF Symbol for a period's forecast: snow, rain, cloud, sun or moon, and so on.
    public static func symbol(_ p: Period) -> String {
        let s: String = p.shortForecast.lowercased()
        func has(_ words: String...) -> Bool { words.contains { s.contains($0) } }
        if has("thunder") { return "cloud.bolt.rain" }
        if has("freezing", "sleet", "wintry", "ice pellets") || (has("rain") && has("snow")) { return "cloud.sleet" }
        if has("snow", "flurries", "blizzard") { return "cloud.snow" }
        if has("rain", "showers", "drizzle") { return "cloud.rain" }
        if has("smoke") { return "smoke" }
        if has("fog", "haze", "mist") { return "cloud.fog" }
        if has("partly", "mostly sunny", "mostly clear") { return p.isDaytime ? "cloud.sun" : "cloud.moon" }
        if has("cloudy", "overcast") { return "cloud" }
        if has("wind", "breezy", "blustery") { return "wind" }
        if has("sunny", "clear", "fair") { return p.isDaytime ? "sun.max" : "moon.stars" }
        return "thermometer.medium"
    }

    /// "This afternoon in Anchorage: light snow likely, high 28°."
    public static func line(_ p: Period, in town: Town) -> String {
        let what: String = p.shortForecast.lowercased()
        return "\(name(p)) in \(town.name): \(what), \(p.isDaytime ? "high" : "low") \(p.temperature)°."
    }

    /// A made-up forecast for the UI test's demo stories (no network): the card's shape, not the weather.
    public static func demo(now: Date) -> [Period] {
        let iso = ISO8601DateFormatter()
        func end(_ hours: Double) -> String { iso.string(from: now.addingTimeInterval(hours * 3600)) }
        return [
            Period(name: "This Afternoon", temperature: 28, isDaytime: true, shortForecast: "Light Snow Likely",
                   endTime: end(3), windSpeed: "5 to 10 mph", windDirection: "N", chance: 60),
            Period(name: "Tonight", temperature: 15, isDaytime: false, shortForecast: "Mostly Cloudy",
                   endTime: end(15)),
            Period(name: "Thursday", temperature: 30, isDaytime: true, shortForecast: "Partly Sunny", endTime: end(27)),
        ]
    }
}
