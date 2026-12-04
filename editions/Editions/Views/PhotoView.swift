import EditionsCore
import SwiftUI

/// A photo, framed by EditionsCore's `Framing` (the mockup's frameFor) for this screen. When the photo doesn't
/// fill the screen, a blurred, darkened copy of it fills the rest.
struct PhotoView: View {
    let photo: Photo?
    let screen: ScreenSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black
            if let photo {
                let frame = Framing.frame(photo, on: screen)
                if !frame.fillsScreen {
                    Picture(photo: photo, fill: true)
                        .frame(width: screen.width, height: screen.height)
                        .clipped()
                        .blur(radius: 28)
                        .overlay { Color.black.opacity(0.35) }
                }
                Picture(photo: photo, fill: false)
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.x, y: frame.y)
            }
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .clipped()
        .accessibilityElement()
        .accessibilityLabel(photo?.caption ?? "")
        .accessibilityHidden(photo?.caption.isEmpty ?? true)
    }
}

/// The picture itself: a demo drawing, or the photo from the web.
private struct Picture: View {
    let photo: Photo
    let fill: Bool

    var body: some View {
        if photo.src.hasPrefix("demo:") {
            DemoPicture(photo: photo)
        } else {
            AsyncImage(url: URL(string: photo.src)) { phase in
                if let image = phase.image {
                    if fill {
                        image.resizable().scaledToFill()
                    } else {
                        image.resizable()
                    }
                } else {
                    Color(white: 0.12)
                }
            }
        }
    }
}

/// A stand-in for a photo: a soft gradient, a dashed box around the region of interest, and a dot on the
/// subject, so the framing can be seen working before there are real photos.
struct DemoPicture: View {
    let photo: Photo

    private static let palettes: [(Color, Color)] = [
        (Color(hex: 0x2E4A62), Color(hex: 0xC98B5A)),
        (Color(hex: 0x3B5641), Color(hex: 0xB9C7A3)),
        (Color(hex: 0x4A3B5C), Color(hex: 0xD9A2A0)),
        (Color(hex: 0x23394F), Color(hex: 0x8FB3C9)),
        (Color(hex: 0x5B4632), Color(hex: 0xE0C08A)),
        (Color(hex: 0x2F3E46), Color(hex: 0x84A98C)),
    ]

    private var palette: (Color, Color) {
        let number = Int(photo.src.split(separator: ":").dropFirst().first ?? "") ?? 0
        return Self.palettes[number % Self.palettes.count]
    }

    var body: some View {
        GeometryReader { g in
            let w = Double(g.size.width), h = Double(g.size.height)
            let r = photo.region
            let dot = min(w, h) * 0.09
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [palette.0, palette.1], startPoint: .top, endPoint: .bottom)
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.white.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    .frame(width: (r.x1 - r.x0) * w, height: (r.y1 - r.y0) * h)
                    .offset(x: r.x0 * w, y: r.y0 * h)
                if photo.kind == .subject, let ax = photo.anchorX, let ay = photo.anchorY {
                    Circle()
                        .fill(Color.white.opacity(0.85))
                        .frame(width: dot, height: dot)
                        .offset(x: ax * w - dot / 2, y: ay * h - dot / 2)
                }
            }
        }
    }
}
