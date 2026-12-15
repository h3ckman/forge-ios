// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

extension FoundationsView {
    /// The text styles at a size you scrub through, starting from the current one, with the
    /// point size iOS gives each at that size, and our type roles on top of them.
    struct TypePage: View {
        @Environment(\.dynamicTypeSize) private var current
        @State private var picked: DynamicTypeSize?
        @Environment(\.sampleLanguage) private var sample
        @Environment(\.sampleConditions) private var conditions
        @Environment(TypeLab.self) private var sharedLab: TypeLab?
        @State private var ownLab = TypeLab()

        private static let sizes = DynamicTypeSize.allCases

        private var size: DynamicTypeSize { picked ?? current }
        /// The app's lab; a page drawn on its own (a preview) gets one of its own.
        private var lab: TypeLab { sharedLab ?? ownLab }

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                    NavigationLink { TypeLabPage(lab: lab) } label: { TypeLabLink(lab: lab) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("foundations.type.lab")
                    scrubber
                    Block(Text("Text styles"), note: Text("The system's styles, at \(Text(size.name)). No fixed sizes anywhere (rule 35).")) {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(AppleTextStyle.allCases, id: \.self) { style in
                                StyleRow(style: style, size: size, sample: sample)
                                if style != AppleTextStyle.allCases.last { Divider() }
                            }
                        }
                        .padding(.horizontal, Tokens.Spacing.l)
                        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
                    }
                    Block(Text("Our type roles"), note: Text("Tokens.Typography: each role is a system style, so it scales the same way. Numbers that change in place use tabular digits.")) {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                            role("title", Tokens.Typography.title, "Ender 3 Pro")
                            role("headline", Tokens.Typography.headline, "Temperature tower")
                            role("numeric", Tokens.Typography.numeric,
                                 "1 h 52 m · \(conditions.number(18.4, fractionDigits: 1)) g · \(conditions.temperature(215)) · \(conditions.length(0.2, fractionDigits: 2))")
                            role("body", Tokens.Typography.body, "Slicing takes about a minute on this plate.")
                            role("callout", Tokens.Typography.callout, "Floating regions on layer 12")
                            role("caption", Tokens.Typography.caption, "OrcaSlicer 2.5.3")
                        }
                        .padding(Tokens.Spacing.l)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
                        .dynamicTypeSize(size)
                    }
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .background(Backdrop.groupedBackground)
            .pageControls("Type") {
                Picker("Sample size", selection: $picked) {
                    Text("Current Size").tag(DynamicTypeSize?.none)
                    ForEach(Self.sizes, id: \.self) { Text($0.name).tag(Optional($0)) }
                }
            }
        }

        private var scrubber: some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                HStack(alignment: .firstTextBaseline) {
                    Text(size.name).font(.headline)
                    Text(verbatim: size.shortName).font(.subheadline.monospaced()).foregroundStyle(.secondary)
                    Spacer()
                    if picked != nil {
                        Button("Current Size") { picked = nil }
                            .font(.subheadline)
                            .accessibilityIdentifier("foundations.type.reset")
                    }
                }
                Slider(value: Binding(get: { Double(Self.sizes.firstIndex(of: size) ?? 3) },
                                      set: { picked = Self.sizes[Int($0.rounded())] }),
                       in: 0...Double(Self.sizes.count - 1), step: 1) {
                    Text("Text size")
                } minimumValueLabel: {
                    Image(systemName: "textformat.size.smaller")
                } maximumValueLabel: {
                    Image(systemName: "textformat.size.larger")
                }
                .accessibilityValue(Text(size.name))
                .accessibilityIdentifier("foundations.type.size")
                Text(size.isAccessibilitySize
                     ? LocalizedStringKey("An accessibility size: rows stack and nothing important truncates (rule 44).")
                     : LocalizedStringKey("Drag through all twelve sizes; the samples below follow, this page doesn't."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(Tokens.Spacing.l)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        }

        private func role(_ name: String, _ role: TypeRole, _ words: String) -> some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(verbatim: "Tokens.Typography.\(name) → .\(role.appleStyle.rawValue)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                Text(verbatim: sample.transform(words)).font(.forge(role))
            }
        }
    }

    /// Our spacing steps, corners concentric with their containers, and our radius and size
    /// tokens for our own things.
    struct SpacingPage: View {
        @State private var inset = 2.0

        private static let steps: [(String, Double)] = [
            ("xxs", Tokens.Spacing.xxs), ("xs", Tokens.Spacing.xs), ("s", Tokens.Spacing.s), ("m", Tokens.Spacing.m),
            ("l", Tokens.Spacing.l), ("xl", Tokens.Spacing.xl), ("xxl", Tokens.Spacing.xxl), ("xxxl", Tokens.Spacing.xxxl),
        ]
        private static let radii: [(String, Double, LocalizedStringResource)] = [
            ("s", Tokens.Radius.s, "Small marks and chips"), ("m", Tokens.Radius.m, "Thumbnails and wells"),
            ("l", Tokens.Radius.l, "Code blocks and tips"), ("xl", Tokens.Radius.xl, "Cards and the stage"),
        ]

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                    Block(Text("Spacing"), note: Text("Tokens.Spacing: the space between and inside our own pieces. Apple's controls and containers size themselves.")) {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                            ForEach(Self.steps, id: \.0) { name, value in
                                HStack(spacing: Tokens.Spacing.m) {
                                    Text(verbatim: name).font(.callout.monospaced()).frame(minWidth: Tokens.Size.hitTarget, alignment: .leading)
                                    RoundedRectangle(cornerRadius: Tokens.Radius.s)
                                        .fill(Tokens.Color.accent)
                                        .frame(width: value * 4, height: Tokens.Spacing.l)
                                    Text(verbatim: "\(Int(value)) pt").font(.callout).monospacedDigit().foregroundStyle(.secondary)
                                    Spacer(minLength: 0)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                        .padding(Tokens.Spacing.l)
                        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
                    }
                    Block(Text("Concentric corners"), note: Text("A shape inside a container takes its corner from the container and the gap between them (ConcentricRectangle), so corners never need a fixed radius (rule 13). Change the gap and watch the inner corner follow.")) {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                            HStack(spacing: Tokens.Spacing.m) {
                                ForEach(0..<3, id: \.self) { offset in
                                    let gap = Self.steps[min(Int(inset) + offset * 2, Self.steps.count - 1)].1
                                    ConcentricRectangle()
                                        .fill(Tokens.Color.accent.opacity(0.85))
                                        .overlay { Text(verbatim: "\(Int(gap))").font(.caption.bold()).foregroundStyle(Tokens.Color.onAccent) }
                                        .padding(gap)
                                        .frame(height: 120)
                                        .background(Tokens.Color.surfaceSecondary, in: .rect(cornerRadius: Tokens.Radius.xl))
                                        .containerShape(.rect(cornerRadius: Tokens.Radius.xl))
                                }
                            }
                            .paced(value: inset)
                            Slider(value: $inset, in: 0...3, step: 1) { Text("Gap") }
                                .accessibilityIdentifier("foundations.spacing.gap")
                        }
                        .padding(Tokens.Spacing.l)
                        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
                    }
                    Block(Text("Our radii"), note: Text("Tokens.Radius, for our own things only. Native controls, bars and sheets keep the system's shapes.")) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                            ForEach(Self.radii, id: \.0) { name, value, use in
                                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                                    RoundedRectangle(cornerRadius: value)
                                        .fill(Tokens.Color.surfaceSecondary)
                                        .strokeBorder(Tokens.Color.outline)
                                        .frame(height: 64)
                                    Text(verbatim: "Radius.\(name) · \(Int(value)) pt").font(.subheadline.weight(.semibold))
                                    Text(use).font(.caption).foregroundStyle(.secondary)
                                }
                                .padding(Tokens.Spacing.s)
                                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
                            }
                        }
                    }
                    Block(Text("Sizes"), note: Text("Tokens.Size: the smallest target, and our own pieces' sizes.")) {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                            sizeRow("hitTarget", Tokens.Size.hitTarget, "Every control's smallest target (rule 43)") {
                                RoundedRectangle(cornerRadius: Tokens.Radius.s)
                                    .strokeBorder(Tokens.Color.accent, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                                    .overlay { Image(systemName: "hand.tap").foregroundStyle(Tokens.Color.accent) }
                                    .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                            }
                            sizeRow("thumbnail", Tokens.Size.thumbnail, "A row's picture") {
                                KitEntries.ModelArt(model: Samples.models[2])
                                    .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
                                    .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                            }
                            sizeRow("statusDot", Tokens.Size.statusDot, "A printer's state dot, beside its word") {
                                Circle().fill(Tokens.Color.Printer.printing)
                                    .frame(width: Tokens.Size.statusDot, height: Tokens.Size.statusDot)
                                    .frame(width: Tokens.Size.hitTarget)
                            }
                        }
                        .padding(Tokens.Spacing.l)
                        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
                    }
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .background(Backdrop.groupedBackground)
            .pageControls("Spacing and Shapes") {
                LabeledContent("Concentric gap") {
                    Slider(value: $inset, in: 0...3, step: 1) { Text("Concentric gap") }
                }
            }
        }

        private func sizeRow(_ name: String, _ value: Double, _ use: LocalizedStringResource,
                             @ViewBuilder sample: () -> some View) -> some View {
            HStack(spacing: Tokens.Spacing.m) {
                sample()
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(verbatim: "Size.\(name) · \(Int(value)) pt").font(.subheadline.weight(.semibold))
                    Text(use).font(.caption).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// The way into the Type lab, with whether its overrides are on.
private struct TypeLabLink: View {
    let lab: TypeLab

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            IconTile(systemImage: "slider.horizontal.3", color: .blue)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text("Type Lab").font(.headline)
                Text("Take size, weight, width, spacing and lines past the system's steps, for all text or one role, and see it across the Gallery.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                status
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(Tokens.Spacing.l)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private var status: some View {
        if lab.isApplied, !lab.isEmpty {
            CardMarks([CardMark(id: "on", title: Text("On across the Gallery · ^[\(lab.count) change](inflect: true)"),
                                systemImage: "checkmark.circle", tone: .positive)])
        } else if !lab.isEmpty {
            CardMarks([CardMark(id: "sample", title: Text("In the lab only · ^[\(lab.count) change](inflect: true)"),
                                systemImage: "flask", tone: .accent)])
        }
    }
}

/// A text style's row: its name, the point size iOS gives it at `size`, and a sample.
private struct StyleRow: View {
    let style: AppleTextStyle
    let size: DynamicTypeSize
    let sample: SampleLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            HStack {
                Text(verbatim: ".\(style.rawValue)").font(.caption.monospaced()).foregroundStyle(.secondary)
                Spacer()
                Text(verbatim: "\(pointSize.formatted(.number.precision(.fractionLength(0...1)))) pt")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Text(verbatim: sample.transform("Benchy on the plate"))
                .font(.system(style.textStyle))
                .dynamicTypeSize(size)
        }
        .padding(.vertical, Tokens.Spacing.m)
        .accessibilityElement(children: .combine)
    }

    /// What iOS sets the style to at this size, read from UIKit rather than copied.
    private var pointSize: Double {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        return UIFont.preferredFont(forTextStyle: uiStyle, compatibleWith: traits).pointSize
    }

    private var uiStyle: UIFont.TextStyle {
        switch style {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .body: .body
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        }
    }
}
