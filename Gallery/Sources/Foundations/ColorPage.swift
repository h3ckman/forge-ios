// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

extension FoundationsView {
    /// Every color role as a swatch, resolved in the current appearance, theme and contrast,
    /// with its contrast ratio against its usual ground (WCAG 2 relative luminance, rule 41).
    /// Tapping a swatch shows it in Light and Dark, each with standard and increased contrast.
    struct ColorPage: View {
        @Environment(\.colorScheme) private var scheme
        @Environment(\.colorSchemeContrast) private var contrast
        @Environment(\.horizontalSizeClass) private var sizeClass
        @Environment(\.dynamicTypeSize) private var typeSize
        @Environment(GallerySettings.self) private var settings: GallerySettings?
        @State private var shown: ColorRole?
        @State private var shownGroup = "all"
        @State private var failingOnly = false

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                    Text("Now: \(scheme == .dark ? Text("Dark") : Text("Light")) · \(contrast == .increased ? Text("Increased contrast") : Text("Standard contrast")) · \(Text(theme.name)) theme. Ratios are worked out from the colors as they resolve right now; tap a swatch for every appearance.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if shownGroup == "all", !failingOnly {
                        Block(Text("In this theme"), note: Text("The tint as Tune's Theme and Complexion set it now, and the product colors screens take straight from ForgeTokens: a job's states, printer states, chart series and the heat scale.")) {
                            ThemeRoleStrip()
                        }
                    }
                    ForEach(ColorGroup.all.filter { shownGroup == "all" || $0.id == shownGroup }) { group in
                        let roles = group.roles.filter { !failingOnly || !passes($0) }
                        if !roles.isEmpty {
                            Block(Text(group.name), note: Text(group.note)) {
                                LazyVGrid(columns: columns, alignment: .leading, spacing: Tokens.Spacing.m) {
                                    ForEach(roles) { role in
                                        Button { shown = role } label: {
                                            Swatch(role: role, tint: tint)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("foundations.color.\(role.id)")
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
            }
            .background(Backdrop.groupedBackground)
            .sheet(item: $shown) { role in
                ColorDetail(role: role, tint: tint)
            }
            .pageControls("Color") {
                Picker("Roles", selection: $shownGroup) {
                    Text("All").tag("all")
                    ForEach(ColorGroup.all) { Text($0.name).tag($0.id) }
                }
                Toggle("Below the pass mark only", isOn: $failingOnly)
            }
        }

        /// Whether a role meets its pass mark as it resolves now.
        private func passes(_ role: ColorRole) -> Bool {
            role.ratio(dark: scheme == .dark, increased: contrast == .increased, tint: tint) >= role.threshold
        }

        /// The tint the Gallery's theme sets, as UIKit resolves it.
        private var tint: ThemeTint { ThemeTint(theme: theme, complexion: settings?.complexion ?? .ember) }

        private var theme: GallerySettings.Theme { settings?.theme ?? .thingforge }

        private var columns: [GridItem] {
            if typeSize.isAccessibilitySize { return [GridItem(.flexible())] }
            return [GridItem(.adaptive(minimum: sizeClass == .regular ? 180 : 150), spacing: Tokens.Spacing.m, alignment: .top)]
        }
    }
}

// MARK: - Roles

/// Where a role's color comes from.
private enum ColorSource: Sendable {
    case system(SystemColor)
    case token(AdaptiveColor)
    case fixed(TokenColor)
    case tint

    /// The color for views, following the environment by itself.
    var style: AnyShapeStyle {
        switch self {
        case .system(let system): AnyShapeStyle(Color(uiColor: system.uiColor))
        case .token(let adaptive): AnyShapeStyle(adaptive)
        case .fixed(let token): AnyShapeStyle(Color(token))
        case .tint: AnyShapeStyle(.tint)
        }
    }

    /// The color as it resolves in one appearance.
    @MainActor func resolved(dark: Bool, increased: Bool, tint: ThemeTint) -> RGBA {
        switch self {
        case .system(let system): RGBA(system.uiColor, dark: dark, increased: increased)
        case .token(let adaptive): RGBA(adaptive.resolved(dark: dark, increasedContrast: increased))
        case .fixed(let token): RGBA(token)
        case .tint: tint.resolved(dark: dark, increased: increased)
        }
    }
}

/// The system colors SwiftUI names, by their UIKit equivalents so every appearance resolves.
private enum SystemColor: Sendable {
    case label, secondaryLabel, tertiaryLabel, background, groupedBackground, groupedSurface, separator, red, green

    var uiColor: UIColor {
        switch self {
        case .label: .label
        case .secondaryLabel: .secondaryLabel
        case .tertiaryLabel: .tertiaryLabel
        case .background: .systemBackground
        case .groupedBackground: .systemGroupedBackground
        case .groupedSurface: .secondarySystemGroupedBackground
        case .separator: .separator
        case .red: .systemRed
        case .green: .systemGreen
        }
    }
}

/// The tint as the look sets it: iOS's own blue for System; the app's AccentColor (forge's
/// `color.accent`) for Thingforge, or a complexion candidate's.
private struct ThemeTint {
    let theme: GallerySettings.Theme
    var complexion: Complexion = .ember

    @MainActor func resolved(dark: Bool, increased: Bool) -> RGBA {
        switch theme {
        case .system: RGBA(.systemBlue, dark: dark, increased: increased)
        case .thingforge:
            if let accent = complexion.accent { RGBA(UIColor(accent), dark: dark, increased: increased) }
            else { RGBA(Tokens.Color.accent.resolved(dark: dark, increasedContrast: increased)) }
        }
    }
}

private struct ColorRole: Identifiable, Sendable {
    /// What the role is for, which sets what its ratio is measured against.
    enum Kind: Sendable {
        /// Text or symbols: measured against the ground it sits on.
        case text
        /// Fills, borders and symbols: 3:1 is enough (rule 41).
        case graphic
        /// A background: measured with the main text on it.
        case ground
    }

    let id: String
    let name: LocalizedStringResource
    let code: String
    let note: LocalizedStringResource
    let color: ColorSource
    let kind: Kind
    /// The ground for text and graphics; the text for a ground.
    let partner: ColorSource

    var foreground: ColorSource { kind == .ground ? partner : color }
    var background: ColorSource { kind == .ground ? color : partner }

    @MainActor func ratio(dark: Bool, increased: Bool, tint: ThemeTint) -> Double {
        let ground = background.resolved(dark: dark, increased: increased, tint: tint)
        return foreground.resolved(dark: dark, increased: increased, tint: tint).over(ground).contrast(with: ground)
    }

    /// The pass mark that applies.
    var threshold: Double { kind == .graphic ? 3 : 4.5 }
}

private struct ColorGroup: Identifiable, Sendable {
    let id: String
    let name: LocalizedStringResource
    let note: LocalizedStringResource
    let roles: [ColorRole]

    private static let surface = ColorSource.system(.groupedSurface)
    private static let tokenSurface = ColorSource.token(Tokens.Color.surface)
    private static let tokenBackground = ColorSource.token(Tokens.Color.background)

    static let all: [ColorGroup] = [
        ColorGroup(id: "system", name: "System roles", note: "iOS's own colors, by the names SwiftUI gives them. The System theme points every role here.", roles: [
            ColorRole(id: "primary", name: "Primary", code: ".primary", note: "Main text and symbols.",
                       color: .system(.label), kind: .text, partner: surface),
            ColorRole(id: "secondary", name: "Secondary", code: ".secondary", note: "Supporting text: subtitles, units, metadata.",
                       color: .system(.secondaryLabel), kind: .text, partner: surface),
            ColorRole(id: "tertiary", name: "Tertiary", code: ".tertiary", note: "Hints and chevrons; never what someone has to read.",
                       color: .system(.tertiaryLabel), kind: .text, partner: surface),
            ColorRole(id: "tint", name: "Tint", code: ".tint", note: "Actions, selection, links and the confirm check: never body text (rule 30). The theme sets it.",
                       color: .tint, kind: .text, partner: surface),
            ColorRole(id: "grouped-background", name: "Grouped background", code: "Backdrop.groupedBackground", note: "Behind a grouped page (rule 31).",
                       color: .system(.groupedBackground), kind: .ground, partner: .system(.label)),
            ColorRole(id: "grouped-surface", name: "Grouped surface", code: "Backdrop.groupedSurface", note: "Cards and grouped rows on a grouped page: solid (rule 33).",
                       color: .system(.groupedSurface), kind: .ground, partner: .system(.label)),
            ColorRole(id: "separator", name: "Separator", code: "Color(uiColor: .separator)", note: "Hairlines between rows. Decoration: no contrast needed.",
                       color: .system(.separator), kind: .graphic, partner: surface),
            ColorRole(id: "destructive", name: "Destructive", code: "Button(role: .destructive)", note: "Red is only for destructive actions (rule 30).",
                       color: .system(.red), kind: .text, partner: surface),
            ColorRole(id: "toggle", name: "Toggle on", code: "Toggle", note: "Toggles stay green, whatever the theme (rule 30).",
                       color: .system(.green), kind: .graphic, partner: surface),
        ]),
        ColorGroup(id: "thingforge", name: "Thingforge roles", note: "Our tokens (Tokens.Color), for our own things. Each has a value for Light and Dark, with and without increased contrast.", roles: [
            ColorRole(id: "accent", name: "Accent", code: "Tokens.Color.accent", note: "Ember: fills, symbols, large or bold text.",
                       color: .token(Tokens.Color.accent), kind: .graphic, partner: tokenSurface),
            ColorRole(id: "accent-text", name: "Accent text", code: "Tokens.Color.accentText", note: "The accent for small text and links.",
                       color: .token(Tokens.Color.accentText), kind: .text, partner: tokenSurface),
            ColorRole(id: "on-accent", name: "On accent", code: "Tokens.Color.onAccent", note: "Text and symbols on the accent and on status fills.",
                       color: .token(Tokens.Color.onAccent), kind: .text, partner: .token(Tokens.Color.accent)),
            ColorRole(id: "background", name: "Background", code: "Tokens.Color.background", note: "Behind everything; true black in Dark (rule 34).",
                       color: .token(Tokens.Color.background), kind: .ground, partner: .token(Tokens.Color.Text.primary)),
            ColorRole(id: "surface", name: "Surface", code: "Tokens.Color.surface", note: "Cards and panels on the background.",
                       color: .token(Tokens.Color.surface), kind: .ground, partner: .token(Tokens.Color.Text.primary)),
            ColorRole(id: "surface-secondary", name: "Surface, secondary", code: "Tokens.Color.surfaceSecondary", note: "Wells and grouped rows inside a surface.",
                       color: .token(Tokens.Color.surfaceSecondary), kind: .ground, partner: .token(Tokens.Color.Text.primary)),
            ColorRole(id: "outline", name: "Outline", code: "Tokens.Color.outline", note: "Separators and outlines.",
                       color: .token(Tokens.Color.outline), kind: .graphic, partner: tokenSurface),
            ColorRole(id: "text-primary", name: "Text", code: "Tokens.Color.Text.primary", note: "Main text.",
                       color: .token(Tokens.Color.Text.primary), kind: .text, partner: tokenBackground),
            ColorRole(id: "text-secondary", name: "Text, secondary", code: "Tokens.Color.Text.secondary", note: "Units, captions, metadata.",
                       color: .token(Tokens.Color.Text.secondary), kind: .text, partner: tokenBackground),
        ]),
        ColorGroup(id: "status", name: "Status", note: "Results and checks, always with a symbol or a word too (rule 42).", roles: [
            ColorRole(id: "success", name: "Success", code: "Tokens.Color.Status.success", note: "Something worked or passed a check.",
                       color: .token(Tokens.Color.Status.success), kind: .text, partner: tokenSurface),
            ColorRole(id: "warning", name: "Warning", code: "Tokens.Color.Status.warning", note: "Needs attention; nothing failed.",
                       color: .token(Tokens.Color.Status.warning), kind: .text, partner: tokenSurface),
            ColorRole(id: "critical", name: "Critical", code: "Tokens.Color.Status.critical", note: "Failed, dangerous or destructive.",
                       color: .token(Tokens.Color.Status.critical), kind: .text, partner: tokenSurface),
        ]),
        ColorGroup(id: "printer", name: "Printer states", note: "Thingforge's own, never standing in for the accent (rule 32).", roles: [
            ColorRole(id: "printer-idle", name: "Idle", code: "Tokens.Color.Printer.idle", note: "Connected and ready.",
                       color: .token(Tokens.Color.Printer.idle), kind: .text, partner: tokenSurface),
            ColorRole(id: "printer-heating", name: "Heating", code: "Tokens.Color.Printer.heating", note: "Heaters warming up.",
                       color: .token(Tokens.Color.Printer.heating), kind: .text, partner: tokenSurface),
            ColorRole(id: "printer-printing", name: "Printing", code: "Tokens.Color.Printer.printing", note: "A print is running.",
                       color: .token(Tokens.Color.Printer.printing), kind: .text, partner: tokenSurface),
            ColorRole(id: "printer-paused", name: "Paused", code: "Tokens.Color.Printer.paused", note: "A print is paused.",
                       color: .token(Tokens.Color.Printer.paused), kind: .text, partner: tokenSurface),
            ColorRole(id: "printer-done", name: "Done", code: "Tokens.Color.Printer.done", note: "The print finished.",
                       color: .token(Tokens.Color.Printer.done), kind: .text, partner: tokenSurface),
            ColorRole(id: "printer-error", name: "Error", code: "Tokens.Color.Printer.error", note: "Stopped with an error.",
                       color: .token(Tokens.Color.Printer.error), kind: .text, partner: tokenSurface),
            ColorRole(id: "printer-offline", name: "Offline", code: "Tokens.Color.Printer.offline", note: "No connection.",
                       color: .token(Tokens.Color.Printer.offline), kind: .text, partner: tokenSurface),
        ]),
        ColorGroup(id: "job", name: "Job states", note: "A print, a slice, an upload or a scan: Tokens.Color.Job, the printer states they share.", roles: [
            ColorRole(id: "job-in-progress", name: "In progress", code: "Tokens.Color.Job.inProgress", note: "Running now.",
                       color: .token(Tokens.Color.Job.inProgress), kind: .text, partner: tokenSurface),
            ColorRole(id: "job-paused", name: "Paused", code: "Tokens.Color.Job.paused", note: "Waiting for you.",
                       color: .token(Tokens.Color.Job.paused), kind: .text, partner: tokenSurface),
            ColorRole(id: "job-done", name: "Done", code: "Tokens.Color.Job.done", note: "Finished well.",
                       color: .token(Tokens.Color.Job.done), kind: .text, partner: tokenSurface),
            ColorRole(id: "job-failed", name: "Failed", code: "Tokens.Color.Job.failed", note: "Stopped with an error.",
                       color: .token(Tokens.Color.Job.failed), kind: .text, partner: tokenSurface),
        ]),
        ColorGroup(id: "data", name: "Data series", note: "Charts' series in order: Tokens.Color.Data.all. Never the tint, so data stays apart from actions (rule 32); graphics, 3:1.", roles: Tokens.Color.Data.all.enumerated().map { index, color in
            ColorRole(id: "data-\(index + 1)", name: "Series \(index + 1)", code: "Tokens.Color.Data.all[\(index)]",
                      note: "One value for both appearances.", color: .fixed(color), kind: .graphic, partner: tokenSurface)
        }),
        ColorGroup(id: "brand", name: "Brand", note: "From the app icon's cooling gradient: ember, bronze, gray, steel (Tokens.Brand).", roles: [
            ColorRole(id: "brand-secondary", name: "Bronze", code: "Tokens.Brand.secondary", note: "Warm accents, symbols, chart series; bold or large text only.",
                       color: .token(Tokens.Brand.secondary), kind: .graphic, partner: tokenSurface),
            ColorRole(id: "brand-tertiary", name: "Steel", code: "Tokens.Brand.tertiary", note: "Cool accents, at-rest states, text.",
                       color: .token(Tokens.Brand.tertiary), kind: .text, partner: tokenSurface),
            ColorRole(id: "ember-glow", name: "Ember glow", code: "Tokens.Brand.emberGlow", note: "Where the hot line glows: a highlight, never text.",
                       color: .fixed(Tokens.Brand.emberGlow), kind: .graphic, partner: tokenBackground),
            ColorRole(id: "ember-line", name: "Ember line", code: "Tokens.Brand.emberLine", note: "The layer being laid: a highlight, never text.",
                       color: .fixed(Tokens.Brand.emberLine), kind: .graphic, partner: tokenBackground),
            ColorRole(id: "heat-1", name: "Heat: cold", code: "Tokens.Brand.Temperature.stop1", note: "Steel, at room temperature.",
                       color: .token(Tokens.Brand.Temperature.stop1), kind: .graphic, partner: tokenSurface),
            ColorRole(id: "heat-2", name: "Heat: warming", code: "Tokens.Brand.Temperature.stop2", note: "Gray, warming.",
                       color: .token(Tokens.Brand.Temperature.stop2), kind: .graphic, partner: tokenSurface),
            ColorRole(id: "heat-3", name: "Heat: warm", code: "Tokens.Brand.Temperature.stop3", note: "Bronze, warm.",
                       color: .token(Tokens.Brand.Temperature.stop3), kind: .graphic, partner: tokenSurface),
            ColorRole(id: "heat-4", name: "Heat: at target", code: "Tokens.Brand.Temperature.stop4", note: "Ember, at the target.",
                       color: .token(Tokens.Brand.Temperature.stop4), kind: .graphic, partner: tokenSurface),
        ]),
    ]
}

// MARK: - Color maths

/// A color's sRGB components, 0 to 1.
private struct RGBA {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
        self.alpha = min(max(alpha, 0), 1)
    }

    init(_ token: TokenColor) {
        self.init(red: token.red, green: token.green, blue: token.blue, alpha: token.opacity)
    }

    /// A UIKit color as it resolves in one appearance.
    @MainActor init(_ color: UIColor, dark: Bool, increased: Bool) {
        let traits = UITraitCollection { traits in
            traits.userInterfaceStyle = dark ? .dark : .light
            traits.accessibilityContrast = increased ? .high : .normal
        }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
        self.init(red: r, green: g, blue: b, alpha: a)
    }

    /// This color laid over an opaque ground.
    func over(_ ground: RGBA) -> RGBA {
        RGBA(red: red * alpha + ground.red * (1 - alpha), green: green * alpha + ground.green * (1 - alpha),
             blue: blue * alpha + ground.blue * (1 - alpha), alpha: 1)
    }

    /// WCAG 2's relative luminance.
    var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// WCAG 2's contrast ratio, 1 to 21.
    func contrast(with other: RGBA) -> Double {
        let a = luminance, b = other.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    var hex: String {
        func byte(_ c: Double) -> String {
            let v = Int((c * 255).rounded())
            return (v < 16 ? "0" : "") + String(v, radix: 16, uppercase: true)
        }
        let rgb = "#" + byte(red) + byte(green) + byte(blue)
        return alpha < 1 ? rgb + " · \(Int((alpha * 100).rounded()))%" : rgb
    }

    var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha) }
}

// MARK: - Views

/// A role's swatch: the color on its ground, its name and code, and its ratio now.
private struct Swatch: View {
    let role: ColorRole
    let tint: ThemeTint
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            sample
                .frame(height: 76)
                .clipShape(ConcentricRectangle())
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(role.name).font(.headline)
                Text(verbatim: role.code)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
            RatioMark(ratio: role.ratio(dark: scheme == .dark, increased: contrast == .increased, tint: tint),
                      threshold: role.threshold, measuresText: role.kind == .ground)
        }
        .padding(Tokens.Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .containerShape(.rect(cornerRadius: Tokens.Radius.xl))
        .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Shows the color in every appearance."))
    }

    /// Drawn with the live colors, so the environment resolves them.
    @ViewBuilder private var sample: some View {
        let color = role.color.style
        let partner = role.partner.style
        switch role.kind {
        case .ground:
            ZStack {
                Rectangle().fill(color)
                Text(verbatim: "Aa").font(.title2.bold()).foregroundStyle(partner)
            }
        case .text:
            ZStack {
                Rectangle().fill(partner)
                HStack(spacing: Tokens.Spacing.s) {
                    Text(verbatim: "Aa").font(.title2.bold())
                    Image(systemName: "printer.fill").font(.title3)
                }
                .foregroundStyle(color)
            }
        case .graphic:
            ZStack {
                Rectangle().fill(partner)
                Capsule().fill(color).padding(.horizontal, Tokens.Spacing.l).frame(height: Tokens.Spacing.xl)
            }
        }
    }
}

/// A ratio, with a symbol and words for whether it passes (rule 42: never color alone).
private struct RatioMark: View {
    let ratio: Double
    let threshold: Double
    var measuresText = false

    var body: some View {
        HStack(spacing: Tokens.Spacing.xs) {
            Image(systemName: symbol)
                .foregroundStyle(passes ? AnyShapeStyle(Tokens.Color.Status.success) : AnyShapeStyle(Tokens.Color.Status.warning))
            Text(verbatim: ratio.formatted(.number.precision(.fractionLength(1))) + ":1")
                .monospacedDigit()
                .fontWeight(.semibold)
            Text(level).foregroundStyle(.secondary)
        }
        .font(.caption)
        .accessibilityElement(children: .combine)
    }

    private var passes: Bool { ratio >= threshold }

    private var symbol: String {
        if ratio >= 7 { return "checkmark.seal.fill" }
        return passes ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
    }

    private var level: LocalizedStringResource {
        if measuresText { return ratio >= 4.5 ? "text on it" : "text on it: low" }
        if ratio >= 7 { return "AAA" }
        if ratio >= 4.5 { return "AA" }
        if ratio >= 3 { return threshold <= 3 ? "graphics" : "large text only" }
        return "decoration only"
    }
}

/// A role in every appearance: Light and Dark, each with standard and increased contrast.
private struct ColorDetail: View {
    let role: ColorRole
    let tint: ThemeTint

    /// System, then Thingforge in each complexion.
    private var tintRows: [(name: String, tint: ThemeTint)] {
        [(String(localized: GallerySettings.Theme.system.name), ThemeTint(theme: .system))]
            + Complexion.all.map { ("\(String(localized: GallerySettings.Theme.thingforge.name)) · \(String(localized: $0.name))",
                                    ThemeTint(theme: .thingforge, complexion: $0)) }
    }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                        Text(role.note)
                        Text(verbatim: role.code).font(.callout.monospaced()).foregroundStyle(.secondary)
                    }
                    Grid(horizontalSpacing: Tokens.Spacing.m, verticalSpacing: Tokens.Spacing.m) {
                        if !typeSize.isAccessibilitySize {
                            GridRow {
                                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                                Text("Standard").font(.subheadline.weight(.semibold))
                                Text("Increased contrast").font(.subheadline.weight(.semibold))
                            }
                        }
                        ForEach([false, true], id: \.self) { dark in
                            if typeSize.isAccessibilitySize {
                                GridRow { cell(dark: dark, increased: false) }
                                GridRow { cell(dark: dark, increased: true) }
                            } else {
                                GridRow {
                                    Text(dark ? "Dark" : "Light").font(.subheadline.weight(.semibold))
                                    cell(dark: dark, increased: false)
                                    cell(dark: dark, increased: true)
                                }
                            }
                        }
                    }
                    if case .tint = role.color {
                        FoundationsView.Block(Text("In each theme"), note: Text("The tint is the app's AccentColor; System and the complexion candidates are the Gallery's comparisons.")) {
                            ForEach(tintRows, id: \.name) { row in
                                HStack(spacing: Tokens.Spacing.m) {
                                    Text(row.name).font(.subheadline.weight(.semibold)).frame(minWidth: 96, alignment: .leading)
                                    ForEach([false, true], id: \.self) { dark in
                                        let value = row.tint.resolved(dark: dark, increased: false)
                                        Circle().fill(value.color).frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                                            .overlay(Circle().strokeBorder(.separator))
                                        Text(verbatim: value.hex).font(.caption.monospaced())
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(Tokens.Spacing.l)
            }
            .navigationTitle(Text(role.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func cell(dark: Bool, increased: Bool) -> some View {
        let color = role.color.resolved(dark: dark, increased: increased, tint: tint)
        let partner = role.partner.resolved(dark: dark, increased: increased, tint: tint)
        let ratio = role.ratio(dark: dark, increased: increased, tint: tint)
        let fill = role.kind == .ground ? color : partner
        let mark = role.kind == .ground ? partner : color
        return VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            ZStack {
                fill.color
                if role.kind == .graphic {
                    Capsule().fill(mark.color).padding(.horizontal, Tokens.Spacing.l).frame(height: Tokens.Spacing.xl)
                } else {
                    Text(verbatim: "Aa").font(.title2.bold()).foregroundStyle(mark.color)
                }
            }
            .frame(height: 72)
            .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.l).strokeBorder(.separator))
            if typeSize.isAccessibilitySize {
                Text("\(dark ? Text("Dark") : Text("Light")) · \(increased ? Text("Increased contrast") : Text("Standard"))")
                    .font(.caption.weight(.semibold))
            }
            Text(verbatim: color.hex).font(.caption.monospaced())
            RatioMark(ratio: ratio, threshold: role.threshold, measuresText: role.kind == .ground)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The tint as Tune sets it now, and the product colors from ForgeTokens.
private struct ThemeRoleStrip: View {
    @Environment(\.galleryLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            row(Text("Tint"), [look.tint ?? .accentColor])
            row(Text("Job"), [Tokens.Color.Job.inProgress, Tokens.Color.Job.paused, Tokens.Color.Job.done, Tokens.Color.Job.failed].map { Color($0) })
            row(Text("Printer"), PrinterStateBadge.State.allCases.map { Color($0.color) })
            row(Text("Data"), Tokens.Color.Data.all.map { Color($0) })
            HStack(spacing: Tokens.Spacing.m) {
                Text("Heat").font(.subheadline.weight(.semibold)).frame(width: 72, alignment: .leading)
                LinearGradient(colors: HeatScale.colors, startPoint: .leading, endPoint: .trailing)
                    .frame(height: Tokens.Size.statusDot * 2)
                    .clipShape(.capsule)
            }
            Text("\(Text(look.theme.name)) · \(Text(look.complexion.name)) · \(Text(look.complexion.density.name)) density")
                .font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func row(_ title: Text, _ colors: [Color]) -> some View {
        HStack(spacing: Tokens.Spacing.m) {
            title.font(.subheadline.weight(.semibold)).frame(width: 72, alignment: .leading)
            HStack(spacing: Tokens.Spacing.xs) {
                ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                    Circle().fill(color).frame(width: Tokens.Size.statusDot * 2.4, height: Tokens.Size.statusDot * 2.4)
                        .overlay(Circle().strokeBorder(.separator, lineWidth: 0.5))
                }
            }
        }
    }
}
