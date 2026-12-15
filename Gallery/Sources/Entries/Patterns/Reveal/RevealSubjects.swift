// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// What the printed reveal prints in the Gallery: one per variant.
enum RevealSubject: String, CaseIterable, Identifiable {
    case icon, wordmark, symbol, shape, yourText = "your-text"

    var id: String { rawValue }

    var variant: Variant {
        switch self {
        case .icon:
            Variant(rawValue, "Icon", note: "PrintedMark: the icon's own Icon Composer layers. The glow follows the nozzle, the spark strikes, and it ends on the real artwork.")
        case .wordmark:
            Variant(rawValue, "Wordmark", note: "A stand-in wordmark in SF Pro Rounded, printed letter by letter (By Object) at 6 of 1024 a layer.")
        case .symbol:
            Variant(rawValue, "Symbol", note: "Any SF Symbol: the engine slices what the view draws, so it needs no paths.")
        case .shape:
            Variant(rawValue, "Shape", note: "Vector shapes of our own. Holes and points show the layer steps.")
        case .yourText:
            Variant(rawValue, "Your Text", note: "Type a word and press Return to print it.")
        }
    }

    /// Words print letter by letter, thinner; everything else a layer at a time.
    var isText: Bool { self == .wordmark || self == .yourText }
}

/// The SF Symbols the Symbol variant offers.
enum RevealSymbol: String, CaseIterable {
    case cube = "cube.fill", printer = "printer.fill", hammer = "hammer.fill", trophy = "trophy.fill", flame = "flame.fill"
}

/// Vector shapes of our own for the Shape variant.
enum RevealShape: String, CaseIterable {
    case star = "Star", nut = "Hex Nut", spool = "Spool"
}

/// The typefaces the text variants offer, all iOS's own.
enum RevealTypeface: String, CaseIterable {
    case rounded = "Rounded", serif = "Serif", mono = "Mono", wide = "Wide"

    func font(size: Double) -> Font {
        switch self {
        case .rounded: .system(size: size, weight: .heavy, design: .rounded)
        case .serif: .system(size: size, weight: .bold, design: .serif)
        case .mono: .system(size: size, weight: .bold, design: .monospaced)
        case .wide: .system(size: size, weight: .black).width(.expanded)
        }
    }
}

/// The subject drawn plainly, as it is at rest. The reveal draws it once to find its shape,
/// so it holds still: a change of words or style gets a new identity from the stage.
struct RevealSubjectView: View {
    let subject: RevealSubject
    let words: String
    let symbol: RevealSymbol
    let shape: RevealShape
    let typeface: RevealTypeface
    let side: Double

    var body: some View {
        switch subject {
        case .icon:
            EmptyView()
        case .wordmark, .yourText:
            Text(verbatim: words)
                .font(typeface.font(size: side * 0.2))
                .foregroundStyle(.tint)
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .padding(.vertical, Tokens.Spacing.s)
                .frame(maxWidth: side * 1.6)
        case .symbol:
            Image(systemName: symbol.rawValue)
                .font(.system(size: side * 0.5))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)
                .frame(width: side * 0.8, height: side * 0.8)
        case .shape:
            RevealShapeView(shape: shape)
                .frame(width: side * 0.8, height: side * 0.8)
        }
    }
}

private struct RevealShapeView: View {
    let shape: RevealShape

    var body: some View {
        switch shape {
        case .star:
            StarShape(points: 12, innerRatio: 0.62)
                .fill(LinearGradient(colors: HeatScale.colors.reversed(), startPoint: .top, endPoint: .bottom))
        case .nut:
            HexNutShape()
                .fill(LinearGradient(colors: [Color(Tokens.Brand.tertiary).mix(with: .white, by: 0.35), Color(Tokens.Brand.tertiary),
                                              Color(Tokens.Brand.tertiary).mix(with: .black, by: 0.35)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing),
                      style: FillStyle(eoFill: true))
        case .spool:
            SpoolShape()
                .fill(LinearGradient(colors: Array(Tokens.Color.Data.all.prefix(3)).map { Color($0) },
                                     startPoint: .leading, endPoint: .trailing))
        }
    }
}

/// A star of `points` points, its inner corners `innerRatio` of the way out.
struct StarShape: Shape {
    let points: Int
    let innerRatio: Double

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        var path = Path()
        for index in 0..<(points * 2) {
            let radius = index.isMultiple(of: 2) ? outer : outer * innerRatio
            let angle = Double(index) * .pi / Double(points) - .pi / 2
            let point = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// A hex nut seen head-on: a hexagon with a round hole, drawn even-odd.
struct HexNutShape: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        for index in 0..<6 {
            let angle = Double(index) * .pi / 3
            let point = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        let hole = radius * 0.42
        path.addEllipse(in: CGRect(x: center.x - hole, y: center.y - hole, width: hole * 2, height: hole * 2))
        return path
    }
}

/// A filament spool seen from the side: two flanges, the wound filament between them with
/// grooves between its turns, and the axle through the middle.
struct SpoolShape: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let origin = CGPoint(x: rect.midX - side / 2, y: rect.midY - side / 2)
        func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> CGRect {
            CGRect(x: origin.x + x * side, y: origin.y + y * side, width: width * side, height: height * side)
        }
        let corner = CGSize(width: side * 0.04, height: side * 0.04)
        var path = Path()
        path.addRect(box(0.02, 0.45, 0.96, 0.1))
        path.addRoundedRect(in: box(0.1, 0.02, 0.14, 0.96), cornerSize: corner)
        path.addRoundedRect(in: box(0.76, 0.02, 0.14, 0.96), cornerSize: corner)
        // Seven turns of filament, a hairline apart.
        for turn in 0..<7 {
            path.addRoundedRect(in: box(0.24, 0.13 + Double(turn) * 0.106, 0.52, 0.094), cornerSize: corner)
        }
        return path
    }
}
