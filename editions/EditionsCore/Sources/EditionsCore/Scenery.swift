import Foundation

/// The photo behind the end of an edition: Alaska scenery with no news in it, a different one each day (the
/// owner, Dec. 10, 2026, of the end-card photos: "I think they could all work. Rotate through them. We could
/// also use any other non-specific epic scenery shots"). Morning and midday shots end the Early Edition,
/// afternoon and evening ones the Late ("For the morning edition, we can use shots that evoke mid-day, or
/// morning. And afternoon evening shots for the late edition").
///
/// They're ADN photos, so they're kept in the art bank in our CDP (`use` = scenery), not in the app: the list
/// can change without a new build, and the phone keeps the last one it got.
public struct Scenery: Codable, Hashable, Sendable {
    public enum Light: String, Codable, Sendable, CaseIterable {
        /// Morning and midday: the Early Edition's.
        case morning
        /// Afternoon and evening: the Late Edition's.
        case evening
    }

    public var id: String
    /// Its adn.com resizer address, without a size.
    public var url: String
    public var width: Double
    public var height: Double
    public var light: Light
    /// How it's framed behind the end card, set for each photo in the art bank.
    public var hand: HandFraming
    public var caption: String

    public init(id: String, url: String, width: Double, height: Double, light: Light, hand: HandFraming,
                caption: String = "") {
        self.id = id
        self.url = url
        self.width = width
        self.height = height
        self.light = light
        self.hand = hand
        self.caption = caption
    }

    /// The width it's loaded at: sharp on a phone's screen as the end card shows it.
    public static let loadWidth = 1600

    /// As a photo, framed as the art bank says.
    public var photo: Photo {
        let joiner: String = url.contains("?") ? "&" : "?"
        return Photo(src: url + joiner + "width=\(Self.loadWidth)", width: width, height: height, kind: .scene,
                     caption: caption, hand: hand)
    }

    /// The light for an edition: morning for the Early Edition, evening for the Late. A Daily Edition, or More
    /// of Today (`edition` nil), goes by the time it's for: morning before 2 p.m.
    public static func light(for edition: EditionSchedule.Edition?, at date: Date,
                             calendar: Calendar = .current) -> Light {
        switch edition {
        case .early: return .morning
        case .late: return .evening
        case .daily, nil: return calendar.component(.hour, from: date) < 14 ? .morning : .evening
        }
    }

    /// The one for an edition of the day of `date`, in `light`: a different one each day, in turn through all
    /// of them (in the order of their IDs, so it's the same on every phone that day). With none in that light,
    /// one of the others, rather than none. Nil if there are none at all.
    public static func pick(_ all: [Scenery], light: Light, on date: Date,
                            calendar: Calendar = .current) -> Scenery? {
        let sorted: [Scenery] = all.sorted { $0.id < $1.id }
        let lit: [Scenery] = sorted.filter { $0.light == light }
        let pool: [Scenery] = lit.isEmpty ? sorted : lit
        guard !pool.isEmpty else { return nil }
        let day: Int = dayNumber(date, calendar: calendar)
        return pool[((day % pool.count) + pool.count) % pool.count]
    }

    /// Days since Jan. 1, 1970, on the phone's calendar: the same all day, one more each day.
    static func dayNumber(_ date: Date, calendar: Calendar) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        guard let noon = utc.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: 12)) else {
            return 0
        }
        return Int((noon.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    /// Our CDP's answer: the art bank's scenery rows. A row without a light, or without a size, is left out.
    /// Nil if the answer isn't a list of rows.
    public static func list(from data: Data) -> [Scenery]? {
        guard let rows = try? JSONDecoder().decode([Row].self, from: data) else { return nil }
        return rows.compactMap { r in
            guard let light = r.light.flatMap(Light.init(rawValue:)), r.width > 0, r.height > 0,
                  r.url.hasPrefix("https://") else { return nil }
            return Scenery(id: r.photo_id, url: r.url, width: r.width, height: r.height, light: light,
                           hand: HandFraming(zoom: r.zoom ?? 1, focusX: r.focus_x ?? 0.5, focusY: r.focus_y ?? 0.5),
                           caption: r.caption ?? "")
        }
    }

    private struct Row: Decodable {
        let photo_id: String
        let url: String
        let width: Double
        let height: Double
        let zoom: Double?
        let focus_x: Double?
        let focus_y: Double?
        let light: String?
        let caption: String?
    }
}
