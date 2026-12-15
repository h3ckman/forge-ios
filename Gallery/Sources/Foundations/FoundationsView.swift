// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Foundations: color, type, spacing and shapes, symbols, motion, haptics and glass, each in
/// the current environment. Every page follows Tune (appearance, theme,
/// contrast, text size, motion), so a foundation is always judged as it will be seen.
struct FoundationsView: View {
    /// A foundation, with its own page.
    enum Topic: String, CaseIterable, Identifiable, Hashable {
        case color, type, spacing, symbols, motion, haptics, glass, overlays, art
        var id: String { rawValue }

        var name: LocalizedStringResource {
            switch self {
            case .color: "Color"
            case .type: "Type"
            case .spacing: "Spacing and Shapes"
            case .symbols: "Symbols"
            case .motion: "Motion"
            case .haptics: "Haptics"
            case .glass: "Glass"
            case .overlays: "Overlays"
            case .art: "Art"
            }
        }

        var summary: LocalizedStringResource {
            switch self {
            case .color: "Every role as a swatch, with its contrast worked out live."
            case .type: "The text styles, scrubbed through all twelve sizes."
            case .spacing: "Our spacing steps, and corners concentric with their containers."
            case .symbols: "The symbol language, playing, and every rendering mode."
            case .motion: "Each motion token, played, and its Reduce Motion version."
            case .haptics: "Every haptic we use, one button each."
            case .glass: "Regular, clear, tinted and interactive glass over five backdrops."
            case .overlays: "Each overlay treatment over five backdrops, and the pick for the camera, the plate and photos."
            case .art: "The generated art for personal touches, by category, with seed and color."
            }
        }

        var systemImage: String {
            switch self {
            case .color: "paintpalette.fill"
            case .type: "textformat.size"
            case .spacing: "square.dashed.inset.filled"
            case .symbols: "star.square.on.square.fill"
            case .motion: "wind"
            case .haptics: "iphone.radiowaves.left.and.right"
            case .glass: "drop.fill"
            case .overlays: "square.on.square.intersection.dashed"
            case .art: "paintbrush.pointed.fill"
            }
        }

        var color: Color {
            switch self {
            case .color: .orange
            case .type: .blue
            case .spacing: .teal
            case .symbols: .purple
            case .motion: .pink
            case .haptics: .indigo
            case .glass: .cyan
            case .overlays: .mint
            case .art: .yellow
            }
        }
    }

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                    Text("iOS's own colors, type, symbols, motion and glass, and Thingforge's tokens on top. Every page follows \(EnvironmentSheet.title), so you see each one as it will be seen.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: columns, alignment: .leading, spacing: Tokens.Spacing.l) {
                        ForEach(Topic.allCases) { topic in
                            NavigationLink(value: topic) { TopicCard(topic: topic) }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("foundations.\(topic.rawValue)")
                        }
                    }
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
            }
            .background(Backdrop.groupedBackground)
            .navigationTitle("Foundations")
            .navigationDestination(for: Topic.self) { topic in
                page(topic)
                    .navigationTitle(Text(topic.name))
                    .navigationBarTitleDisplayMode(.large)
            }
        }
    }

    @ViewBuilder private func page(_ topic: Topic) -> some View {
        switch topic {
        case .color: ColorPage()
        case .type: TypePage()
        case .spacing: SpacingPage()
        case .symbols: SymbolsPage()
        case .motion: MotionPage()
        case .haptics: HapticsPage()
        case .glass: GlassPage()
        case .overlays: OverlayStudyPage()
        case .art: ArtFoundationPage()
        }
    }

    private var columns: [GridItem] {
        if typeSize.isAccessibilitySize { return [GridItem(.flexible(), alignment: .top)] }
        return sizeClass == .regular
            ? [GridItem(.adaptive(minimum: 240, maximum: 360), spacing: Tokens.Spacing.l, alignment: .top)]
            : Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.m, alignment: .top), count: 2)
    }
}

/// A foundation's card: a live miniature of the page, its tile, name and one line.
private struct TopicCard: View {
    let topic: FoundationsView.Topic

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            TopicMiniature(topic: topic)
                .frame(maxWidth: .infinity)
                .frame(height: 112)
                .background(Backdrop.groupedBackground)
                .clipShape(ConcentricRectangle())
                .accessibilityHidden(true)
            HStack(spacing: Tokens.Spacing.s) {
                IconTile(systemImage: topic.systemImage, color: topic.color, size: .small)
                Text(topic.name).font(.headline).lineLimit(2)
            }
            Text(topic.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3, reservesSpace: true)
        }
        .padding(Tokens.Spacing.s)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .containerShape(.rect(cornerRadius: Tokens.Radius.xl))
        .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .combine)
    }
}

/// A small, live taste of each page.
private struct TopicMiniature: View {
    let topic: FoundationsView.Topic
    @Environment(\.forgeMotion) private var motion

    private var plays: Bool { !motion.reduced && motion.speed > 0 }

    var body: some View {
        switch topic {
        case .color:
            HStack(spacing: Tokens.Spacing.xs) {
                ForEach(Array([Tokens.Color.accent, Tokens.Brand.secondary, Tokens.Brand.tertiary, Tokens.Color.Printer.printing,
                               Tokens.Color.Status.success].enumerated()), id: \.offset) { _, color in
                    RoundedRectangle(cornerRadius: Tokens.Radius.m).fill(color).frame(width: 22, height: 56)
                }
            }
        case .type:
            HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
                Text(verbatim: "Aa").font(.largeTitle.bold())
                Text(verbatim: "Aa").font(.title3)
                Text(verbatim: "Aa").font(.caption)
            }
            .dynamicTypeSize(.large)
        case .spacing:
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                ForEach([Tokens.Spacing.s, Tokens.Spacing.l, Tokens.Spacing.xl, Tokens.Spacing.xxxl], id: \.self) { step in
                    Capsule().fill(Tokens.Color.accent).frame(width: step * 2, height: Tokens.Spacing.s)
                }
            }
        case .symbols:
            HStack(spacing: Tokens.Spacing.l) {
                Image(systemName: "flame").symbolEffect(.variableColor.cumulative, isActive: plays)
                    .foregroundStyle(Tokens.Color.Printer.heating)
                Image(systemName: "printer").symbolEffect(.breathe, isActive: plays)
                    .foregroundStyle(Tokens.Color.Printer.printing)
                Image(systemName: "fan").symbolEffect(.rotate, isActive: plays)
                    .foregroundStyle(.secondary)
            }
            .font(.title)
            .dynamicTypeSize(.large)
        case .motion:
            FoundationsView.EasingCurve(easing: Tokens.Motion.Easing.standard)
                .stroke(Tokens.Color.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: 72, height: 56)
        case .haptics:
            Image(systemName: "iphone.radiowaves.left.and.right")
                .font(.largeTitle)
                .symbolEffect(.variableColor.iterative, isActive: plays)
                .foregroundStyle(.tint)
                .dynamicTypeSize(.large)
        case .glass:
            ZStack {
                Backdrop(.photo)
                Image(systemName: "drop.fill")
                    .font(.title2)
                    .padding(Tokens.Spacing.m)
                    .glassEffect(.regular, in: .circle)
                    .dynamicTypeSize(.large)
            }
        case .overlays:
            ZStack(alignment: .bottom) {
                Backdrop(.cameraFeed)
                Text(verbatim: "Hold steady")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, Tokens.Spacing.s)
                    .padding(.vertical, Tokens.Spacing.xs)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.bottom, Tokens.Spacing.s)
                    .dynamicTypeSize(.large)
            }
        case .art:
            Image(systemName: "paintbrush.pointed.fill")
                .font(.largeTitle)
                .symbolRenderingMode(.multicolor)
                .symbolEffect(.breathe, isActive: plays)
                .dynamicTypeSize(.large)
        }
    }
}

extension FoundationsView {
    /// A cubic Bézier easing curve, drawn from (0, 0) at the bottom left to (1, 1) at the top right.
    struct EasingCurve: Shape {
        let easing: CubicBezier

        func path(in rect: CGRect) -> Path {
            func point(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: rect.minX + x * rect.width, y: rect.maxY - y * rect.height)
            }
            var path = Path()
            path.move(to: point(0, 0))
            path.addCurve(to: point(1, 1), control1: point(easing.x1, easing.y1), control2: point(easing.x2, easing.y2))
            return path
        }
    }

    /// A foundation page's section: a header and the content under it.
    struct Block<Content: View>: View {
        let title: Text
        let note: Text?
        let content: Content

        init(_ title: Text, note: Text? = nil, @ViewBuilder content: () -> Content) {
            self.title = title
            self.note = note
            self.content = content()
        }

        var body: some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    SectionHeader(title)
                    if let note {
                        note.font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                content
            }
        }
    }
}
