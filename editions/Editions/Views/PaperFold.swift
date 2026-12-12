import EditionsCore
import SwiftUI

/// A card folding like a sheet of paper (the mockup's sheet and paperFold): drawn as four tiles, each showing
/// its quarter of the card. The flap (the bottom half of the folding part, or its top half when it folds away
/// at the top) turns over onto the other half first, then the right half turns over onto the left, leaving a
/// small square. The backs of the paper are off-white; the turning parts darken as they tilt, and the creases
/// show.
///
/// Only `fold.sheetHeight` of the card folds, starting `fold.offset` down it; the rest stays flat. SwiftUI
/// draws in order rather than by depth, so what turns over is drawn last, and past a quarter turn a tile shows
/// its back instead of its face.
struct PaperFold<Content: View>: View {
    let fold: Motion.Fold
    let width: Double
    let height: Double
    @ViewBuilder let content: () -> Content

    private static var paperBack: Color { Color(hex: 0xF1F0EB) }
    /// The mockup's perspective: 1400 points away. (Computed: a generic type can't store a static.)
    private static var distance: Double { 1400 }

    var body: some View {
        let angles = Motion.foldAngles(fold.amount)
        ZStack(alignment: .topLeading) {
            flat
            sheet(angles)
                .offset(y: fold.offset)
        }
        .frame(width: width, height: height, alignment: .topLeading)
    }

    // MARK: - The parts

    private var topFlap: Bool { fold.flap == .top }
    private var flapRow: Int { topFlap ? 0 : 1 }
    private var restRow: Int { topFlap ? 1 : 0 }
    private var halfWidth: Double { width / 2 }
    private var halfHeight: Double { fold.sheetHeight / 2 }

    /// The sheet's real corners are rounded: its top ones if the sheet starts at the card's top, its bottom
    /// ones if it ends at the card's bottom.
    private var roundTop: Bool { !topFlap || fold.sheetHeight >= height - 0.5 }
    private var roundBottom: Bool { topFlap || fold.sheetHeight >= height - 0.5 }

    /// The whole card, as laid out in the column.
    private func page() -> some View {
        content()
            .frame(width: width, height: height, alignment: .top)
    }

    /// The part of the card that doesn't fold.
    @ViewBuilder
    private var flat: some View {
        let top: Double = topFlap ? 0 : fold.sheetHeight
        let tall: Double = topFlap ? fold.offset : height - fold.sheetHeight
        if tall > 0.5 {
            page()
                .mask(alignment: .topLeading) {
                    Rectangle()
                        .frame(width: width, height: tall)
                        .offset(y: top)
                }
        }
    }

    private func sheet(_ a: Motion.FoldAngles) -> some View {
        ZStack(alignment: .topLeading) {
            column(0, a)
            rightColumn(a)
                .rotation3DEffect(.degrees(-a.half), axis: (x: 0, y: 1, z: 0), anchor: .leading,
                                  perspective: perspective(halfWidth, fold.sheetHeight))
                .offset(x: halfWidth)
        }
        .frame(width: width, height: fold.sheetHeight, alignment: .topLeading)
        .compositingGroup()
        .shadow(color: .black.opacity(0.38), radius: 20, y: 18)
    }

    /// A column of the sheet: its half that stays, and the flap turning over onto it.
    private func column(_ col: Int, _ a: Motion.FoldAngles) -> some View {
        ZStack(alignment: .topLeading) {
            restTile(col, tilt: 0, a)
            flapTile(col, a)
        }
        .frame(width: halfWidth, height: fold.sheetHeight, alignment: .topLeading)
    }

    /// The right column turns over onto the left. Past a quarter turn, only the back of its half that stays
    /// shows (the flap is folded under it by then).
    @ViewBuilder
    private func rightColumn(_ a: Motion.FoldAngles) -> some View {
        if a.half > 90 {
            backFace()
                .overlay { shade(a.half, across: true) }
                .clipShape(corners(restRow, 1))
                .offset(y: Double(restRow) * halfHeight)
                .frame(width: halfWidth, height: fold.sheetHeight, alignment: .topLeading)
        } else {
            ZStack(alignment: .topLeading) {
                restTile(1, tilt: a.half, a)
                flapTile(1, a)
            }
            .frame(width: halfWidth, height: fold.sheetHeight, alignment: .topLeading)
        }
    }

    private func restTile(_ col: Int, tilt: Double, _ a: Motion.FoldAngles) -> some View {
        face(restRow, col)
            .overlay { shade(tilt, across: true) }
            .overlay { creases(restRow, col, a.crease) }
            .clipShape(corners(restRow, col))
            .offset(y: Double(restRow) * halfHeight)
    }

    /// The flap turns about the fold line between the rows: up from the bottom, or down from the top.
    private func flapTile(_ col: Int, _ a: Motion.FoldAngles) -> some View {
        let angle: Double = topFlap ? -a.flap : a.flap
        return Group {
            if a.flap > 90 {
                backFace()
            } else {
                face(flapRow, col)
                    .overlay { creases(flapRow, col, a.crease) }
            }
        }
        .overlay { shade(a.flap, across: false) }
        .clipShape(corners(flapRow, col))
        .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), anchor: topFlap ? .bottom : .top,
                          perspective: perspective(halfWidth, halfHeight))
        .offset(y: Double(flapRow) * halfHeight)
    }

    /// A tile's quarter of the card.
    private func face(_ row: Int, _ col: Int) -> some View {
        let dx: Double = -Double(col) * halfWidth
        let dy: Double = -fold.offset - Double(row) * halfHeight
        return page()
            .offset(x: dx, y: dy)
            .frame(width: halfWidth, height: halfHeight, alignment: .topLeading)
            .clipped()
    }

    private func backFace() -> some View {
        Self.paperBack
            .overlay {
                LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0)], startPoint: .topLeading,
                               endPoint: .center)
            }
            .frame(width: halfWidth, height: halfHeight)
    }

    /// Darker as it tilts away from the light.
    private func shade(_ degrees: Double, across: Bool) -> some View {
        let s: Double = abs(sin(degrees * Double.pi / 180))
        return LinearGradient(colors: [.black.opacity(0.28 * s), .black.opacity(0.1 * s)],
                              startPoint: across ? .leading : .top, endPoint: across ? .trailing : .bottom)
            .allowsHitTesting(false)
    }

    /// The creases along the fold lines: a dark line on the side the paper bends toward.
    private func creases(_ row: Int, _ col: Int, _ c: Double) -> some View {
        let strong: Color = .black.opacity(c)
        let soft: Color = .black.opacity(c * 0.7)
        return ZStack {
            VStack(spacing: 0) {
                if row == 1 {
                    LinearGradient(colors: [strong, .clear], startPoint: .top, endPoint: .bottom).frame(height: 3)
                }
                Spacer(minLength: 0)
                if row == 0 {
                    LinearGradient(colors: [.clear, soft], startPoint: .top, endPoint: .bottom).frame(height: 4)
                }
            }
            HStack(spacing: 0) {
                if col == 1 {
                    LinearGradient(colors: [strong, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 3)
                }
                Spacer(minLength: 0)
                if col == 0 {
                    LinearGradient(colors: [.clear, soft], startPoint: .leading, endPoint: .trailing).frame(width: 4)
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// The tile's shape: rounded at the sheet's real corners.
    private func corners(_ row: Int, _ col: Int) -> UnevenRoundedRectangle {
        let r: CGFloat = Theme.cardRadius
        let tl: CGFloat = row == 0 && col == 0 && roundTop ? r : 0
        let tr: CGFloat = row == 0 && col == 1 && roundTop ? r : 0
        let bl: CGFloat = row == 1 && col == 0 && roundBottom ? r : 0
        let br: CGFloat = row == 1 && col == 1 && roundBottom ? r : 0
        return UnevenRoundedRectangle(topLeadingRadius: tl, bottomLeadingRadius: bl, bottomTrailingRadius: br,
                                      topTrailingRadius: tr, style: .continuous)
    }

    /// SwiftUI's perspective is relative to the turning view's size; this puts the eye `distance` away.
    private func perspective(_ w: Double, _ h: Double) -> CGFloat {
        CGFloat(max(w, h) / Self.distance)
    }
}
