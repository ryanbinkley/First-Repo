import EditionsCore
import SwiftUI
import UIKit

/// Colors: adn.com's for text (measured on its story pages), the mockup's for cards and buttons.
enum Theme {
    /// The mockup's card paper.
    static let paper = Color(hex: 0xFAFAF8)
    /// adn.com's headlines, story text, subheads and author bios.
    static let black = Color(hex: 0x000000)
    /// adn.com's text color: section labels, headlines in lists, related stories.
    static let ink = Color(hex: 0x232B39)
    /// adn.com's bylines and dates.
    static let gray = Color(hex: 0x575757)
    /// adn.com's links and author names.
    static let link = Color(hex: 0x3D4460)
    static let rule = Color(hex: 0xE3E3E0)
    /// Buttons, as in the mockup: off, saved (gold) and clipped (blue).
    static let buttonBorder = Color(hex: 0xD5D5D1)
    static let buttonInk = Color(hex: 0x1A1A1A)
    static let savedBorder = Color(hex: 0xC9A04A)
    static let savedFill = Color(hex: 0xFBF3E0)
    static let savedInk = Color(hex: 0x8A5A00)
    static let clipInk = Color(hex: 0x1D5A96)
    static let clipFill = Color(hex: 0xE8EFF6)
    /// The mockup's Read button.
    static let readFill = Color(hex: 0x141414)
    /// Caption text on its dark glass card.
    static let captionInk = Color(hex: 0xF3F3F1)
    static let cardRadius: CGFloat = 10
    static let captionRadius: CGFloat = 8
    /// The mockup's cards are 362 points wide on a 390-point screen.
    static let sideMargin: CGFloat = 14
    /// adn.com's space after each paragraph, subhead and section label.
    static let paragraphGap: CGFloat = 24
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// adn.com's type, measured at phone width on its story and home pages (Dec. 5, 2026): PT Serif for
/// headlines, section labels, subheads, captions and author bios; Lato for story text, bylines and dates.
/// Sizes are in points (a CSS pixel on an iPhone), line heights as adn.com sets them.
struct TextStyle {
    let fontName: String
    let size: CGFloat
    let lineHeight: CGFloat

    /// The section label over a story's headline ("Anchorage"): PT Serif bold 18/25.2.
    static let overline = TextStyle(fontName: "PTSerif-Bold", size: 18, lineHeight: 25.2)
    /// A story's headline: PT Serif bold 28/33.6.
    static let headline = TextStyle(fontName: "PTSerif-Bold", size: 28, lineHeight: 33.6)
    /// A headline on the home page, used on the edition card: PT Serif bold 20/22.
    static let cardHeadline = TextStyle(fontName: "PTSerif-Bold", size: 20, lineHeight: 22)
    /// A story's summary: adn.com's description, 15 points (in Lato, adn.com's sans).
    static let dek = TextStyle(fontName: "Lato-Regular", size: 15, lineHeight: 18)
    /// Bylines and dates: Lato 14/21.
    static let byline = TextStyle(fontName: "Lato-Regular", size: 14, lineHeight: 21)
    /// Story text: Lato 20/32.
    static let body = TextStyle(fontName: "Lato-Regular", size: 20, lineHeight: 32)
    /// Subheads in a story: PT Serif bold 28/36.4.
    static let subhead = TextStyle(fontName: "PTSerif-Bold", size: 28, lineHeight: 36.4)
    /// Photo captions, with the credit: PT Serif 14/22.4.
    static let caption = TextStyle(fontName: "PTSerif-Regular", size: 14, lineHeight: 22.4)
    /// The author's name and bio at the end of a story: PT Serif 14/21, the name bold.
    static let authorName = TextStyle(fontName: "PTSerif-Bold", size: 14, lineHeight: 21)
    static let authorBio = TextStyle(fontName: "PTSerif-Regular", size: 14, lineHeight: 21)
    /// A box's heading ("Most read by subscribers"): PT Serif bold 18/25.2.
    static let boxHeading = TextStyle(fontName: "PTSerif-Bold", size: 18, lineHeight: 25.2)
    /// A list's heading ("Latest"): PT Serif bold 24/26.4. The Rabbit Hole and the edition's end.
    static let listHeading = TextStyle(fontName: "PTSerif-Bold", size: 24, lineHeight: 26.4)
    /// A story in a list ("Most read"): PT Serif 16/25.6.
    static let listItem = TextStyle(fontName: "PTSerif-Regular", size: 16, lineHeight: 25.6)
    /// Buttons, in Lato bold.
    static let button = TextStyle(fontName: "Lato-Bold", size: 14, lineHeight: 21)
    /// Small capitals labels (adn.com's "Log in"): Lato bold 12, set in capitals.
    static let label = TextStyle(fontName: "Lato-Bold", size: 12, lineHeight: 15)

    /// The fonts the app ships (Editions/Fonts), and any that didn't load.
    static let fontNames = ["PTSerif-Regular", "PTSerif-Bold", "PTSerif-Italic", "PTSerif-BoldItalic",
                            "Lato-Regular", "Lato-Bold", "Lato-Italic", "Lato-BoldItalic"]
    static var missingFonts: [String] { fontNames.filter { UIFont(name: $0, size: 12) == nil } }

    var uiFont: UIFont { UIFont(name: fontName, size: size) ?? .systemFont(ofSize: size) }
    var font: Font { .custom(fontName, fixedSize: size) }

    /// The same style in another weight or slant of its family (Lato-Bold, PTSerif-Italic...).
    func variant(bold: Bool, italic: Bool) -> TextStyle {
        let family = fontName.components(separatedBy: "-").first ?? fontName
        let face = bold && italic ? "BoldItalic" : bold ? "Bold" : italic ? "Italic" : "Regular"
        return TextStyle(fontName: "\(family)-\(face)", size: size, lineHeight: lineHeight)
    }

    /// The space SwiftUI adds between lines to reach the line height (it can only add space).
    var lineSpacing: CGFloat { max(0, lineHeight - uiFont.lineHeight) }
}

extension View {
    /// Text in one of adn.com's styles. For line heights tighter than the font's own (the headlines), use
    /// `StyledLabel`.
    func textStyle(_ style: TextStyle, color: Color) -> some View {
        self
            .font(style.font)
            .lineSpacing(style.lineSpacing)
            .foregroundStyle(color)
    }

    /// A paper card, as in the mockup.
    func paperCard(padding: EdgeInsets = EdgeInsets(top: 24, leading: 22, bottom: 26, trailing: 22)) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }
}

/// Text set with an exact line height, including heights tighter than the font's own (PT Serif's is 1.325
/// times its size; adn.com sets headlines at 1.2 and 1.1), which SwiftUI's Text can't do.
struct StyledLabel: UIViewRepresentable {
    let text: String
    let style: TextStyle
    let color: Color
    var identifier: String? = nil
    var isHeader = false
    /// At most this many lines (0: as many as it takes).
    var maxLines = 0

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.numberOfLines = maxLines
        label.lineBreakMode = .byWordWrapping
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.required, for: .vertical)
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        let font = style.uiFont
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = style.lineHeight
        paragraph.maximumLineHeight = style.lineHeight
        let attributed = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: UIColor(color),
            .paragraphStyle: paragraph,
            // Centers the glyphs in each line, as a browser does with its line height.
            .baselineOffset: (style.lineHeight - font.lineHeight) / 4,
        ])
        // Only when it changed: setting the text makes the label ask for a new layout, and doing that on every
        // update can keep SwiftUI laying out forever.
        if label.attributedText != attributed { label.attributedText = attributed }
        if label.numberOfLines != maxLines { label.numberOfLines = maxLines }
        if label.accessibilityIdentifier != identifier { label.accessibilityIdentifier = identifier }
        let traits: UIAccessibilityTraits = isHeader ? [.staticText, .header] : .staticText
        if label.accessibilityTraits != traits { label.accessibilityTraits = traits }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView label: UILabel, context: Context) -> CGSize? {
        let width = proposal.width ?? 10_000
        let size = label.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: proposal.width ?? ceil(size.width), height: ceil(size.height))
    }
}

/// "4 min read · 3 photos", as on the mockup's cards. (Built in steps: a one-line version with nested `?:` and
/// `+` took Xcode 16's compiler forever.)
func readingMeta(_ story: Story) -> String {
    var parts: [String] = ["\(story.mins) min read"]
    let n: Int = story.imgs.count
    if n == 1 {
        parts.append("1 photo")
    } else if n > 1 {
        parts.append("\(n) photos")
    }
    return parts.joined(separator: " · ")
}

/// The section label over a headline, in adn.com's style.
struct Kicker: View {
    let text: String
    var color: Color = Theme.ink

    var body: some View {
        Text(text)
            .textStyle(.overline, color: color)
    }
}
