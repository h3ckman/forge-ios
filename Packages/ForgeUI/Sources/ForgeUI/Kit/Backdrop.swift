// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// What sits behind a piece being judged: glass and overlays have to be checked over real
/// content, not only over a plain page (`docs/conventions/ui.md` rule 33). The photos, the texture,
/// the camera feed and the plate are drawn in code, so they're ours and need no assets.
public enum BackdropKind: String, CaseIterable, Sendable, Identifiable {
    case plain, grouped, photo, darkPhoto, busyTexture
    /// A printer camera's picture: a still frame of `PrintFeed`.
    case cameraFeed
    /// The 3D plate: `BuildPlate` with two parts on it.
    case plate
    public var id: String { rawValue }
}

public struct Backdrop: View {
    private let kind: BackdropKind

    public init(_ kind: BackdropKind) { self.kind = kind }

    public var body: some View {
        switch kind {
        case .plain: Rectangle().fill(.background)
        case .grouped: Rectangle().fill(Backdrop.groupedBackground)
        case .photo: Landscape(night: false)
        case .darkPhoto: Landscape(night: true)
        case .busyTexture: LayerTexture()
        case .cameraFeed: PrintFeed(moment: PrintFeed.stillMoment, label: "CAM 1").accessibilityHidden(true)
        case .plate: BuildPlate().accessibilityHidden(true)
        }
    }

    /// The system's grouped background, behind a grouped page (rule 31).
    public static var groupedBackground: Color {
        #if canImport(UIKit)
        Color(uiColor: .systemGroupedBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }

    /// The system's color for a card on a plain background: solid (rule 33).
    public static var plainSurface: Color {
        #if canImport(UIKit)
        Color(uiColor: .secondarySystemBackground)
        #else
        Color(nsColor: .controlBackgroundColor)
        #endif
    }

    /// The system's color for a card or grouped row on a grouped background: solid (rule 33).
    public static var groupedSurface: Color {
        #if canImport(UIKit)
        Color(uiColor: .secondarySystemGroupedBackground)
        #else
        Color(nsColor: .controlBackgroundColor)
        #endif
    }
}

/// A made-up landscape: hills under a sky, by day or by night, with a printer's workshop light.
private struct Landscape: View {
    let night: Bool

    var body: some View {
        Canvas { context, size in
            let sky = night
                ? Gradient(colors: [Color(red: 0.03, green: 0.04, blue: 0.12), Color(red: 0.13, green: 0.10, blue: 0.30)])
                : Gradient(colors: [Color(red: 0.36, green: 0.62, blue: 0.95), Color(red: 0.98, green: 0.80, blue: 0.62)])
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

            if night {
                var random = SeededRandom(seed: 7)
                for _ in 0..<90 {
                    let point = CGPoint(x: random.next() * size.width, y: random.next() * size.height * 0.6)
                    let r = 0.6 + random.next() * 1.4
                    context.fill(Path(ellipseIn: CGRect(x: point.x, y: point.y, width: r, height: r)),
                                 with: .color(.white.opacity(0.4 + random.next() * 0.6)))
                }
            }

            let orb = CGRect(x: size.width * 0.68, y: size.height * 0.16, width: size.width * 0.16, height: size.width * 0.16)
            context.fill(Path(ellipseIn: orb), with: .color(night ? Color(red: 0.95, green: 0.93, blue: 0.82)
                                                             : Color(red: 1, green: 0.93, blue: 0.62)))

            let hills: [(Double, Double, Color)] = night
                ? [(0.58, 0.10, Color(red: 0.10, green: 0.12, blue: 0.24)), (0.70, 0.08, Color(red: 0.06, green: 0.08, blue: 0.16)),
                   (0.82, 0.06, Color(red: 0.03, green: 0.04, blue: 0.08))]
                : [(0.58, 0.10, Color(red: 0.42, green: 0.62, blue: 0.48)), (0.70, 0.08, Color(red: 0.24, green: 0.50, blue: 0.34)),
                   (0.82, 0.06, Color(red: 0.14, green: 0.34, blue: 0.24))]
            for (index, hill) in hills.enumerated() {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: size.height))
                let base = size.height * hill.0
                let steps = 24
                for step in 0...steps {
                    let x = size.width * Double(step) / Double(steps)
                    let wave = sin(Double(step) / Double(steps) * .pi * (2.2 + Double(index)) + Double(index) * 1.3)
                    path.addLine(to: CGPoint(x: x, y: base - wave * size.height * hill.1))
                }
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.closeSubpath()
                context.fill(path, with: .color(hill.2))
            }

            // A lit workshop window on the nearest hill: the one warm spot glass has to cope with.
            let window = CGRect(x: size.width * 0.18, y: size.height * 0.78, width: size.width * 0.06, height: size.height * 0.05)
            context.fill(Path(roundedRect: window, cornerRadius: 2),
                         with: .color(Color(Tokens.Brand.emberGlow).opacity(night ? 1 : 0.7)))
        }
        .accessibilityHidden(true)
    }
}

/// Printed layers seen up close: stripes in the G-code feature colors, the busiest
/// background a control will sit on.
private struct LayerTexture: View {
    var body: some View {
        Canvas { context, size in
            let colors = Tokens.GCode.Feature.byName.keys.sorted().compactMap { Tokens.GCode.Feature.byName[$0] }.map { Color($0) }
            let band = max(6, size.height / 40)
            var random = SeededRandom(seed: 42)
            var y = 0.0
            var row = 0
            while y < size.height {
                var x = -band * 2
                while x < size.width {
                    let width = band * (2 + random.next() * 6)
                    let color = colors[Int(random.next() * Double(colors.count)) % colors.count]
                    let rect = CGRect(x: x + (row.isMultiple(of: 2) ? 0 : band), y: y, width: width, height: band * 0.86)
                    context.fill(Path(roundedRect: rect, cornerRadius: band * 0.43), with: .color(color))
                    x += width + band * 0.2
                }
                y += band
                row += 1
            }
        }
        .accessibilityHidden(true)
    }
}

/// Deterministic numbers in 0..<1, so backdrops draw the same every time (and in snapshots).
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(state >> 11) / Double(1 << 53)
    }
}

#Preview("Backdrops") {
    ScrollView {
        VStack(spacing: Tokens.Spacing.l) {
            ForEach(BackdropKind.allCases) { kind in
                Backdrop(kind).frame(height: 160)
                    .overlay(alignment: .bottomLeading) {
                        Text(verbatim: kind.rawValue).padding(Tokens.Spacing.s).glassEffect().padding(Tokens.Spacing.s)
                    }
                    .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            }
        }
        .padding()
    }
}
