import SwiftUI

/// The mockup's colors.
enum Theme {
    static let paper = Color(hex: 0xFAFAF8)
    static let ink = Color(hex: 0x141414)
    static let body = Color(hex: 0x2A2A2A)
    static let muted = Color(hex: 0x6B6B6B)
    static let rule = Color(hex: 0xE3E3E0)
    static let link = Color(hex: 0x1D5A96)
    static let cardRadius: CGFloat = 10
    static let sideMargin: CGFloat = 12
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// The small uppercase section label above a headline.
struct Kicker: View {
    let text: String
    var color: Color = Theme.muted

    var body: some View {
        Text(text.uppercased())
            .font(.system(.caption2, weight: .bold))
            .tracking(1.4)
            .foregroundStyle(color)
    }
}

extension View {
    /// A paper card, as in the mockup.
    func paperCard(padding: EdgeInsets = EdgeInsets(top: 24, leading: 22, bottom: 26, trailing: 22)) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }
}
