// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

/// Thingforge's colors as roles (forge D-63, `docs/ui-rules.md` rules 30–32). A screen asks for
/// a role (`theme.job.done`, `theme.dataSeries[0]`, `.tint`), never a value, so a theme or a
/// complexion changes every screen at once.
///
/// Each role has a contract class, as in forge's role tokens:
/// - **brand hook:** a theme sets it (the tint, the tint's text, the job and printer states,
///   data series, the heat scale);
/// - **app surface:** a theme may change it (card and panel fills), and none does yet;
/// - **platform locked:** it follows iOS and is never themed (text, backgrounds, separators,
///   destructive red, and the switch's green).
///
/// The **System** theme points every role at iOS's own color and sets no tint, so it follows
/// iOS's restyles. **Thingforge** sets the hooks from forge's tokens and the complexion.
public struct ForgeTheme: Sendable, Hashable, Identifiable {
    public enum Kind: String, CaseIterable, Identifiable, Sendable {
        case system, thingforge
        public var id: String { rawValue }
        public var name: LocalizedStringResource { self == .system ? "System" : "Thingforge" }
    }

    /// The colors of a job's states: a print, a slice, an upload, a scan.
    public struct JobColors: Sendable, Hashable {
        public var inProgress: Color
        public var paused: Color
        public var done: Color
        public var failed: Color

        public init(inProgress: Color, paused: Color, done: Color, failed: Color) {
            self.inProgress = inProgress
            self.paused = paused
            self.done = done
            self.failed = failed
        }
    }

    /// The colors of a printer's states, as `PrinterStateBadge` shows them.
    public struct PrinterColors: Sendable, Hashable {
        public var offline: Color
        public var idle: Color
        public var heating: Color
        public var printing: Color
        public var paused: Color
        public var done: Color
        public var error: Color

        public init(offline: Color, idle: Color, heating: Color, printing: Color, paused: Color, done: Color, error: Color) {
            self.offline = offline
            self.idle = idle
            self.heating = heating
            self.printing = printing
            self.paused = paused
            self.done = done
            self.error = error
        }
    }

    public let kind: Kind
    public var id: Kind { kind }
    /// The tint, for actions, selection, links and the confirm check (rule 30). nil leaves
    /// iOS's own: the app's accent color.
    public var accent: Color?
    /// The tint for text on the page's background, where the tint itself is too light to read.
    /// nil is the tint.
    public var accentText: Color?
    public var job: JobColors
    public var printer: PrinterColors
    /// Charts' series, in order: never the tint, so data stays apart from actions (rule 32).
    public var dataSeries: [Color]
    /// Cold to hot, for temperatures (the heat scale).
    public var heat: [Color]
    /// The complexion the theme was built with; the System theme still takes its type and
    /// density, but none of its colors.
    public var complexion: Complexion

    public init(kind: Kind, accent: Color?, accentText: Color?, job: JobColors, printer: PrinterColors,
                dataSeries: [Color], heat: [Color], complexion: Complexion) {
        self.kind = kind
        self.accent = accent
        self.accentText = accentText
        self.job = job
        self.printer = printer
        self.dataSeries = dataSeries
        self.heat = heat
        self.complexion = complexion
    }

    /// iOS's own colors for every role, nothing set.
    public static func system(_ complexion: Complexion = .standard) -> ForgeTheme {
        ForgeTheme(
            kind: .system, accent: nil, accentText: nil,
            job: JobColors(inProgress: .blue, paused: .indigo, done: .green, failed: .red),
            printer: PrinterColors(offline: .gray, idle: .secondary, heating: .orange, printing: .blue, paused: .indigo,
                                   done: .green, error: .red),
            dataSeries: [.blue, .green, .orange, .purple, .teal, .pink],
            heat: [.blue, .gray, .orange, .red],
            complexion: complexion)
    }

    /// Thingforge's tokens, with the complexion's tint.
    public static func thingforge(_ complexion: Complexion = .standard) -> ForgeTheme {
        ForgeTheme(
            kind: .thingforge, accent: Color(complexion.accent), accentText: Color(complexion.accentText),
            job: JobColors(inProgress: Color(Tokens.Color.Printer.printing), paused: Color(Tokens.Color.Printer.paused),
                           done: Color(Tokens.Color.Printer.done), failed: Color(Tokens.Color.Printer.error)),
            printer: PrinterColors(offline: Color(Tokens.Color.Printer.offline), idle: Color(Tokens.Color.Printer.idle),
                                   heating: Color(Tokens.Color.Printer.heating), printing: Color(Tokens.Color.Printer.printing),
                                   paused: Color(Tokens.Color.Printer.paused), done: Color(Tokens.Color.Printer.done),
                                   error: Color(Tokens.Color.Printer.error)),
            dataSeries: Tokens.Color.Data.all.map { Color($0) },
            heat: Tokens.Brand.Temperature.all.map { Color($0) },
            complexion: complexion)
    }

    public static func of(_ kind: Kind, _ complexion: Complexion = .standard) -> ForgeTheme {
        kind == .system ? .system(complexion) : .thingforge(complexion)
    }

    /// The color along the heat scale for a temperature as a fraction of its target (0 cold, 1 at
    /// target and above).
    public func heat(at fraction: Double) -> Color {
        guard heat.count > 1 else { return heat.first ?? .orange }
        let clamped = min(max(fraction, 0), 1)
        let index = Int((clamped * Double(heat.count - 1)).rounded())
        return heat[index]
    }
}

/// How much room the kit's own patterns give their parts. It scales our spacing tokens inside
/// patterns, never Apple's insets, and picks iOS's own list section spacing.
public enum Density: String, CaseIterable, Identifiable, Sendable, Hashable {
    case compact, regular, roomy
    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .compact: "Compact"
        case .regular: "Regular"
        case .roomy: "Roomy"
        }
    }

    /// The factor our spacing tokens are scaled by.
    public var scale: Double {
        switch self {
        case .compact: Tokens.Density.compact
        case .regular: Tokens.Density.regular
        case .roomy: Tokens.Density.roomy
        }
    }

    /// A spacing token at this density, on whole points: `density.space(Tokens.Spacing.m)`.
    public func space(_ token: Double) -> Double { (token * scale).rounded() }
}

/// A complexion: one coherent look inside the Thingforge theme, setting color (the tint and its
/// text), type (the Type lab's choices, per text role) and density. Alex picks one at
/// checkpoint 0b; the others are kept as Gallery switches until then. Values come from forge's
/// `design/tokens/complexion.tokens.json`.
public struct Complexion: Sendable, Hashable, Identifiable {
    public let id: String
    public let name: LocalizedStringResource
    /// One line on its character.
    public let summary: LocalizedStringResource
    public let accent: AdaptiveColor
    public let accentText: AdaptiveColor
    public let density: Density
    /// The type overrides it sets, by role; a role it leaves out is iOS's text style as designed.
    public let type: [TextRole: TextOverride]

    public init(id: String, name: LocalizedStringResource, summary: LocalizedStringResource, accent: AdaptiveColor,
                accentText: AdaptiveColor, density: Density, type: [TextRole: TextOverride]) {
        self.id = id
        self.name = name
        self.summary = summary
        self.accent = accent
        self.accentText = accentText
        self.density = density
        self.type = type
    }

    public static func == (a: Complexion, b: Complexion) -> Bool { a.id == b.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

public extension EnvironmentValues {
    /// The theme everything inside is drawn in; set once at the root with `forgeTheme(_:complexion:)`.
    @Entry var forgeTheme: ForgeTheme = .thingforge()
    /// The complexion's density, for spacing inside the kit's patterns.
    @Entry var forgeDensity: Density = .regular
}

public extension View {
    /// Draws everything inside in a theme and complexion: the tint, the roles in `\.forgeTheme`,
    /// the complexion's type overrides (on top of which `textOverrides(_:all:)` can still set
    /// more) and its density. Switches keep iOS's green whatever the tint (rule 30).
    func forgeTheme(_ kind: ForgeTheme.Kind, complexion: Complexion = .standard) -> some View {
        modifier(ThemeModifier(theme: .of(kind, complexion)))
    }
}

private struct ThemeModifier: ViewModifier {
    let theme: ForgeTheme

    func body(content: Content) -> some View {
        content
            .toggleStyle(SystemSwitchToggleStyle())
            .tint(theme.accent)
            .environment(\.forgeTheme, theme)
            .environment(\.forgeDensity, theme.complexion.density)
            #if os(iOS)
            .listSectionSpacing(theme.complexion.density == .compact ? .compact : .default)
            #endif
            .textOverrides(theme.complexion.type)
            // TipKit's popover tips are presented outside the view's tint and otherwise draw their
            // image in iOS's blue.
            .tipImageStyle(theme.accent ?? .accentColor)
    }
}

/// A toggle exactly as iOS draws it where it is, with the switch in iOS's green whatever tint the
/// theme sets (rule 30: one accent, and toggles stay system green, as they do in Fitness's lime).
/// The label keeps the theme's tint, so a toggle in a menu stays a menu item with its icon in the
/// accent. A `.toggleStyle` set closer to a toggle (a button toggle) still wins.
public struct SystemSwitchToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        SystemSwitch(configuration: configuration)
    }
}

private struct SystemSwitch: View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.forgeTheme) private var theme

    var body: some View {
        Toggle(isOn: configuration.$isOn) {
            configuration.label.tint(theme.accent)
        }
        .toggleStyle(.automatic)
        .tint(.green)
    }
}

// MARK: - The candidates, from forge's complexion tokens

public extension Complexion {
    /// The icon's own orange on iOS's type as designed, at regular density: the closest to the system.
    static let ember = Complexion(
        id: "ember", name: "Ember", summary: "The icon's orange on iOS's own type. Closest to the system.",
        accent: Tokens.Complexion.Ember.accent, accentText: Tokens.Complexion.Ember.accentText,
        density: Density(token: Tokens.Complexion.Ember.density), type: [:])

    /// An instrument panel: steel blue, wide semibold headings, monospaced numbers, compact rows.
    static let steel = Complexion(
        id: "steel", name: "Steel", summary: "An instrument panel: steel blue, wide headings, monospaced numbers, compact rows.",
        accent: Tokens.Complexion.Steel.accent, accentText: Tokens.Complexion.Steel.accentText,
        density: Density(token: Tokens.Complexion.Steel.density),
        type: [
            .title: TextOverride(weight: .init(token: Tokens.Complexion.Steel.Text.Title.weight),
                                 width: .init(percent: Tokens.Complexion.Steel.Text.Title.width)),
            .header: TextOverride(weight: .init(token: Tokens.Complexion.Steel.Text.Header.weight),
                                  width: .init(percent: Tokens.Complexion.Steel.Text.Header.width)),
            .number: TextOverride(design: .init(family: Tokens.Complexion.Steel.Text.Number.family)),
        ])

    /// A maker's bench: warm bronze, rounded type throughout with heavy titles, roomy spacing.
    static let bronze = Complexion(
        id: "bronze", name: "Bronze", summary: "A maker's bench: warm bronze, rounded type, heavy titles, room to breathe.",
        accent: Tokens.Complexion.Bronze.accent, accentText: Tokens.Complexion.Bronze.accentText,
        density: Density(token: Tokens.Complexion.Bronze.density),
        type: [
            .title: TextOverride(weight: .init(token: Tokens.Complexion.Bronze.Text.Title.weight),
                                 design: .init(family: Tokens.Complexion.Bronze.Text.Title.family)),
            .header: TextOverride(weight: .init(token: Tokens.Complexion.Bronze.Text.Header.weight),
                                  design: .init(family: Tokens.Complexion.Bronze.Text.Header.family)),
            .body: TextOverride(design: .init(family: Tokens.Complexion.Bronze.Text.Body.family)),
            .caption: TextOverride(design: .init(family: Tokens.Complexion.Bronze.Text.Caption.family)),
            .button: TextOverride(weight: .init(token: Tokens.Complexion.Bronze.Text.Button.weight),
                                  design: .init(family: Tokens.Complexion.Bronze.Text.Button.family)),
            .number: TextOverride(weight: .init(token: Tokens.Complexion.Bronze.Text.Number.weight),
                                  design: .init(family: Tokens.Complexion.Bronze.Text.Number.family)),
        ])

    /// Every candidate, in the order Tune shows them.
    static let all: [Complexion] = [.ember, .steel, .bronze]

    /// The complexion used until one is picked.
    static let standard = ember

    static func named(_ id: String) -> Complexion? { all.first { $0.id == id } }
}

extension Density {
    /// The density a token's scale stands for.
    init(token scale: Double) {
        self = scale < 1 ? .compact : scale > 1 ? .roomy : .regular
    }
}

extension Font.Weight {
    /// A CSS weight (100…900) as the nearest SwiftUI weight.
    init(token weight: Double) {
        let weights: [(Double, Font.Weight)] = [(100, .ultraLight), (200, .thin), (300, .light), (400, .regular),
                                                (500, .medium), (600, .semibold), (700, .bold), (800, .heavy), (900, .black)]
        self = weights.min { abs($0.0 - weight) < abs($1.0 - weight) }!.1
    }
}

extension Font.Width {
    /// A width in percent of normal (CSS `font-stretch`) as SwiftUI's nearest width.
    init(percent: Double) {
        self = percent < 90 ? (percent < 80 ? .compressed : .condensed) : percent > 110 ? .expanded : .standard
    }
}

extension Font.Design {
    /// A CSS generic family (`ui-rounded`, `ui-serif`, `ui-monospace`, `system-ui`) as the system design.
    init(family: String) {
        switch family {
        case "ui-rounded": self = .rounded
        case "ui-serif": self = .serif
        case "ui-monospace": self = .monospaced
        default: self = .default
        }
    }
}
