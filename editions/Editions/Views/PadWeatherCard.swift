import EditionsCore
import SwiftUI

/// Today's weather in Anchorage on the iPad's edition screen (the owner, Dec. 16, 2026: "can you also build a
/// card that lives on the main edition screen in iPad. It should be on the left (where sidecars live) and should
/// be today's weather in Anchorage. It gets covered by the sidecar when a story opens."). A paper card at the foot
/// of the details card's place, as wide as it, so the details card covers it as it lands, and leaves it showing as
/// it flies back. The National Weather Service's forecast now and the two periods after it (the store keeps the
/// last forecast, for a launch offline), and the day's sun, worked out on the iPad. Until a forecast has come, the
/// sun alone.
struct PadWeatherCard: View {
    @Environment(EditionStore.self) private var store
    let pad: PadLayout

    var body: some View {
        // Every few minutes: a forecast period that has gone by gives way to the next, and the day to the next.
        TimelineView(.periodic(from: .now, by: 300)) { context in
            card(now: context.date)
        }
    }

    private func card(now: Date) -> some View {
        let town: Town = EditionStore.town
        let periods: [Weather.Period] = store.weatherToday(at: now)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(town.name.uppercased()) WEATHER")
                    .tracking(1)
                    .textStyle(.label, color: Theme.gray)
                Spacer(minLength: 8)
                Text(APStyle.day(now, in: town))
                    .font(.custom("Lato-Regular", fixedSize: 12))
                    .foregroundStyle(Theme.gray)
            }
            if let p = periods.first {
                current(p)
                    .padding(.top, 12)
                if periods.count > 1 {
                    rule
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(periods.dropFirst()), id: \.self) { q in
                            later(q)
                        }
                    }
                }
            }
            rule
            sun(now: now, in: town)
        }
        .padding(EdgeInsets(top: 18, leading: 22, bottom: 18, trailing: 22))
        .frame(width: pad.infoCard.width, alignment: .leading)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 18, y: 12)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("pad-weather")
    }

    /// The forecast going on now: its picture, the temperature, what it'll be like, and the rest it says.
    private func current(_ p: Weather.Period) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: Weather.symbol(p))
                    .symbolRenderingMode(.hierarchical)
                    .font(.system(size: 38, weight: .regular))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 50)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(p.temperature)°")
                            .font(.custom("PTSerif-Bold", fixedSize: 40))
                            .foregroundStyle(Theme.black)
                        Text(p.isDaytime ? "High" : "Low")
                            .font(.custom("Lato-Bold", fixedSize: 13))
                            .foregroundStyle(Theme.gray)
                    }
                    Text(Weather.forecast(p))
                        .font(.custom("PTSerif-Bold", fixedSize: 18))
                        .foregroundStyle(Theme.black)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text([Weather.name(p), Weather.details(p)].compactMap { $0 }.joined(separator: " · "))
                .textStyle(.byline, color: Theme.gray)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// A forecast after it, on one line: "Tonight ☁ Mostly cloudy  Low 15°".
    private func later(_ q: Weather.Period) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(Weather.name(q))
                .font(.custom("Lato-Bold", fixedSize: 14))
                .foregroundStyle(Theme.ink)
                .frame(width: 112, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Image(systemName: Weather.symbol(q))
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: 15))
                .foregroundStyle(Theme.ink)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(Weather.forecast(q))
                .font(.custom("Lato-Regular", fixedSize: 14))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 6)
            Text(Weather.temperature(q))
                .font(.custom("Lato-Bold", fixedSize: 14))
                .foregroundStyle(Theme.black)
        }
    }

    /// Sunrise, sunset, and the length of the day against yesterday's (`Daylight`).
    private func sun(now: Date, in town: Town) -> some View {
        let day: Daylight.Day = Daylight.day(now, in: town)
        return VStack(alignment: .leading, spacing: 4) {
            if let rise = day.sunrise, let down = day.sunset {
                HStack(spacing: 16) {
                    sunTime("sunrise", "Sunrise \(APStyle.time(rise, in: town))")
                    sunTime("sunset", "Sunset \(APStyle.time(down, in: town))")
                }
            }
            Text(Daylight.line(now, in: town, naming: false))
                .font(.custom("Lato-Regular", fixedSize: 13))
                .lineSpacing(2)
                .foregroundStyle(Theme.gray)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func sunTime(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: 13))
                .foregroundStyle(Theme.ink)
                .accessibilityHidden(true)
            Text(text)
                .font(.custom("Lato-Bold", fixedSize: 13))
                .foregroundStyle(Theme.ink)
        }
    }

    private var rule: some View {
        Rectangle()
            .fill(Theme.rule)
            .frame(height: 1)
            .padding(.vertical, 12)
    }
}
