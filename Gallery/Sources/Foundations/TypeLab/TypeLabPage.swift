// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The Type lab: a live sample on top, the scope as a horizontal menu, and the controls
/// below, which keep their own type as designed so any experiment can be undone.
struct TypeLabPage: View {
    @Bindable var lab: TypeLab
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.typeSizeOutsideLab) private var outsideSize
    @Environment(\.dynamicTypeSize) private var typeSize

    /// At accessibility sizes the sample scrolls with the controls rather than staying on top.
    private var isLarge: Bool { (outsideSize ?? typeSize).isAccessibilitySize }

    var body: some View {
        GeometryReader { proxy in
            if sizeClass == .regular {
                wide(proxy.size)
            } else {
                narrow(proxy.size)
            }
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle("Type Lab")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Reset All", systemImage: "arrow.counterclockwise") { lab.resetAll() }
                    .disabled(lab.isEmpty)
                    .accessibilityIdentifier("typelab.reset-all")
            }
        }
    }

    private func narrow(_ size: CGSize) -> some View {
        TypeLabControls(lab: lab, showsSample: isLarge)
            .safeAreaBar(edge: .top) {
                VStack(spacing: Tokens.Spacing.s) {
                    if !isLarge {
                        // The sample keeps its natural height until it would take too much of the screen.
                        ViewThatFits(in: .vertical) {
                            TypeLabSample(lab: lab)
                            ScrollView { TypeLabSample(lab: lab) }.scrollBounceBehavior(.basedOnSize)
                        }
                        .frame(maxHeight: size.height * 0.4)
                        .padding(.horizontal, Tokens.Spacing.l)
                    }
                    TypeLabScopeMenu(lab: lab)
                }
                .padding(.top, Tokens.Spacing.s)
            }
    }

    private func wide(_ size: CGSize) -> some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                    TypeLabSample(lab: lab)
                    TypeLabRoles(lab: lab)
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            TypeLabControls(lab: lab, showsSample: false)
                .frame(width: min(max(size.width * 0.42, 340), 480))
        }
        .safeAreaBar(edge: .top) {
            TypeLabScopeMenu(lab: lab).padding(.vertical, Tokens.Spacing.xs)
        }
    }
}

// MARK: - Scope

extension TypeLab.Scope {
    var name: LocalizedStringResource {
        switch self {
        case .all: "Everything"
        case .role(.title): "Titles"
        case .role(.header): "Headers"
        case .role(.body): "Body"
        case .role(.caption): "Captions"
        case .role(.button): "Buttons"
        case .role(.number): "Numbers"
        }
    }

    var detail: LocalizedStringResource {
        switch self {
        case .all: "All text that takes its type from the environment, native controls included, and every role below it."
        case .role(.title): "Page and sheet titles drawn by our own views."
        case .role(.header): "Section headers and card titles."
        case .role(.body): "Summaries, details and status lines."
        case .role(.caption): "Card marks and small notes."
        case .role(.button): "The words on our buttons and chips."
        case .role(.number): "Counts, temperatures, times and code."
        }
    }

    var systemImage: String {
        switch self {
        case .all: "textformat"
        case .role(.title): "textformat.size.larger"
        case .role(.header): "rectangle.topthird.inset.filled"
        case .role(.body): "text.alignleft"
        case .role(.caption): "textformat.size.smaller"
        case .role(.button): "capsule"
        case .role(.number): "number"
        }
    }

    var id: String {
        switch self {
        case .all: "all"
        case .role(let role): role.rawValue
        }
    }

    static let everyScope: [TypeLab.Scope] = [.all] + TextRole.allCases.map { .role($0) }
}

/// Which text the controls change: everything, or one role. A count shows on each scope
/// that has changes.
private struct TypeLabScopeMenu: View {
    @Bindable var lab: TypeLab

    var body: some View {
        HorizontalMenu(TypeLab.Scope.everyScope.map { scope in
            let count = lab.override(for: scope).count
            return HorizontalMenu<TypeLab.Scope>.Item(scope, title: Text(scope.name), systemImage: scope.systemImage, count: count > 0 ? count : nil,
                         accessibilityIdentifier: "typelab.scope.\(scope.id)")
        }, selection: $lab.scope)
        .typeAsDesigned()
    }
}

// MARK: - Sample

/// A Thingforge card with text in every role, under the lab's overrides whether or not they
/// reach the rest of the Gallery. The scope's role is marked.
private struct TypeLabSample: View {
    let lab: TypeLab
    @Environment(\.sampleLanguage) private var sample
    @State private var paused = false

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            HStack(alignment: .center, spacing: Tokens.Spacing.m) {
                IconTile(systemImage: "printer.fill", color: .orange)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(verbatim: sample.transform("Ender 3 Pro"))
                        .textRole(.title).font(.title2.bold()).marked(.title, in: lab.scope)
                    Text(verbatim: sample.transform(paused ? "Paused · Moonraker" : "Printing · Moonraker"))
                        .textRole(.caption).font(.caption).foregroundStyle(.secondary).marked(.caption, in: lab.scope)
                }
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(verbatim: sample.transform("Temperature tower"))
                    .textRole(.header).font(.headline).marked(.header, in: lab.scope)
                Text(verbatim: sample.transform("Layer 84 of 200. The nozzle is holding steady, and the next color change is in twelve minutes."))
                    .textRole(.body).font(.body).marked(.body, in: lab.scope)
            }
            ProgressView(value: 0.42)
            HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.m) {
                Label { Text(verbatim: "215 °C · 42 %") } icon: { Image(systemName: "flame") }
                    .textRole(.number).font(.title3.weight(.semibold)).monospacedDigit().marked(.number, in: lab.scope)
                Spacer(minLength: 0)
            }
            Text(verbatim: sample.transform("PETG · 31 g · OrcaSlicer 2.5.3"))
                .textRole(.caption).font(.caption).foregroundStyle(.secondary).marked(.caption, in: lab.scope)
            HStack(spacing: Tokens.Spacing.s) {
                Button { paused.toggle() } label: {
                    Label { Text(paused ? LocalizedStringKey("Resume") : "Pause").textRole(.button) } icon: {
                        Image(systemName: paused ? "play.fill" : "pause.fill")
                    }
                }
                .actionButton(.secondary)
                .marked(.button, in: lab.scope)
                .accessibilityIdentifier("typelab.sample.pause")
                Button {} label: { Text("Open").textRole(.button) }
                    .actionButton(.primary)
                    .marked(.button, in: lab.scope)
                    .accessibilityIdentifier("typelab.sample.open")
            }
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .textOverrides(lab.roles, all: lab.all)
        .paced(.forge(), value: lab.scope)
        .paced(.forge(), value: paused)
    }
}

/// Each role on its own line, as the lab sets it; tap one to change it.
private struct TypeLabRoles: View {
    @Bindable var lab: TypeLab
    @Environment(\.sampleLanguage) private var sample

    private static let words: [TextRole: (String, Font)] = [
        .title: ("Calibration cube", .title.bold()),
        .header: ("Recent prints", .title3.weight(.semibold)),
        .body: ("Slicing takes about a minute on this plate.", .body),
        .caption: ("CC BY 4.0 · Workshop sample", .caption),
        .button: ("Slice Plate", .body),
        .number: ("1 h 52 m · 18.4 g · 60 °C", .body.monospacedDigit()),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            SectionHeader(Text("Each role"))
                .typeAsDesigned()
            VStack(alignment: .leading, spacing: 0) {
                ForEach(TextRole.allCases) { role in
                    let scope = TypeLab.Scope.role(role)
                    Button { lab.scope = scope } label: {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            HStack(spacing: Tokens.Spacing.xs) {
                                Image(systemName: scope.systemImage)
                                Text(scope.name)
                                if lab.override(for: scope).count > 0 {
                                    Text("^[\(lab.override(for: scope).count) change](inflect: true)")
                                }
                            }
                            .font(.caption)
                            .foregroundStyle(lab.scope == scope ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                            .typeAsDesigned()
                            Text(verbatim: sample.transform(Self.words[role]?.0 ?? ""))
                                .textRole(role)
                                .font(Self.words[role]?.1)
                                .foregroundStyle(.primary)
                        }
                        .padding(.vertical, Tokens.Spacing.m)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(lab.scope == scope ? [.isSelected] : [])
                    .accessibilityIdentifier("typelab.role.\(role.rawValue)")
                    if role != TextRole.allCases.last { Divider() }
                }
            }
            .padding(.horizontal, Tokens.Spacing.l)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            .textOverrides(lab.roles, all: lab.all)
        }
    }
}

private extension View {
    /// A soft tint behind text in the role the lab is changing, so you see what moves.
    func marked(_ role: TextRole, in scope: TypeLab.Scope) -> some View {
        background {
            RoundedRectangle(cornerRadius: Tokens.Radius.s)
                .fill(.tint.opacity(scope == .role(role) ? 0.16 : 0))
                .padding(-Tokens.Spacing.xxs)
        }
    }
}

// MARK: - Controls

private struct TypeLabControls: View {
    @Bindable var lab: TypeLab
    let showsSample: Bool

    var body: some View {
        Form {
            if showsSample {
                Section {
                    TypeLabSample(lab: lab)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            Section {
                Toggle("Apply to the Gallery", isOn: $lab.isApplied)
                    .accessibilityIdentifier("typelab.apply")
            } footer: {
                Text(lab.isApplied
                     ? LocalizedStringKey("Every entry, page and scene uses these overrides now. This page's controls keep their own type, so you can always undo.")
                     : "Only the sample above uses these overrides. Turn this on to see them across the Gallery.")
            }
            Section {
                Label { Text(lab.scope.detail) } icon: { Image(systemName: lab.scope.systemImage) }
                    .foregroundStyle(.secondary)
                Button(role: .destructive) { lab.reset(lab.scope) } label: {
                    Text("Reset \(Text(lab.scope.name))")
                }
                .disabled(lab.current.isEmpty)
                .accessibilityIdentifier("typelab.reset")
            } header: {
                Text("Changing \(Text(lab.scope.name))")
            }
            FontSection(lab: lab)
            SpacingSection(lab: lab)
            LinesSection(lab: lab)
            BehaviorSection(lab: lab)
        }
        .scrollContentBackground(.hidden)
        .typeAsDesigned()
    }
}

private struct FontSection: View {
    @Bindable var lab: TypeLab

    private static let styles: [(Font.TextStyle, LocalizedStringResource)] = [
        (.largeTitle, "Large Title"), (.title, "Title"), (.title2, "Title 2"), (.title3, "Title 3"), (.headline, "Headline"),
        (.subheadline, "Subheadline"), (.body, "Body"), (.callout, "Callout"), (.footnote, "Footnote"),
        (.caption, "Caption"), (.caption2, "Caption 2"),
    ]
    private static let weights: [(Font.Weight, LocalizedStringResource)] = [
        (.ultraLight, "Ultralight"), (.thin, "Thin"), (.light, "Light"), (.regular, "Regular"), (.medium, "Medium"),
        (.semibold, "Semibold"), (.bold, "Bold"), (.heavy, "Heavy"), (.black, "Black"),
    ]
    private static let widths: [(Font.Width, LocalizedStringResource)] = [
        (.compressed, "Compressed"), (.condensed, "Condensed"), (.standard, "Standard"), (.expanded, "Expanded"),
    ]
    private static let designs: [(Font.Design, LocalizedStringResource)] = [
        (.default, "Default"), (.rounded, "Rounded"), (.serif, "Serif"), (.monospaced, "Monospaced"),
    ]

    var body: some View {
        Section {
            SwatchRow(label: "Family") {
                Swatch(title: Text("System"), font: .system(.title2), selected: lab.current.family == nil && lab.current.design != .serif) {
                    lab.current.family = nil
                    if lab.current.design == .serif { lab.current.design = nil }
                }
                .accessibilityIdentifier("typelab.family.system")
                Swatch(title: Text(verbatim: "New York"), font: .system(.title2, design: .serif),
                       selected: lab.current.family == nil && lab.current.design == .serif) {
                    lab.current.family = nil
                    lab.current.design = .serif
                }
                .accessibilityIdentifier("typelab.family.new-york")
                ForEach(TypeLab.families, id: \.self) { family in
                    Swatch(title: Text(verbatim: family), font: .custom(family, size: TypeLab.pointSize(.title2), relativeTo: .title2),
                           selected: lab.current.family == family) {
                        lab.current.family = family
                    }
                    .accessibilityIdentifier("typelab.family.\(family)")
                }
            }
            SwatchRow(label: "Design") {
                Swatch(title: Text("As Designed"), font: .system(.title2), selected: lab.current.design == nil) {
                    lab.current.design = nil
                }
                ForEach(Self.designs, id: \.0) { design, name in
                    Swatch(title: Text(name), font: .system(.title2, design: design), selected: lab.current.design == design) {
                        lab.current.design = design
                    }
                }
            }
            Picker("Text Style", selection: $lab.current.style) {
                Text("As Designed").tag(Font.TextStyle?.none)
                ForEach(Self.styles, id: \.0) { style, name in
                    Text(name).tag(Optional(style))
                }
            }
            .accessibilityIdentifier("typelab.style")
            ValueSlider(title: "Size", value: $lab.current.size, in: 6...96, step: 1,
                        start: TypeLab.pointSize(.body), id: "size") { "\(Int($0)) pt" }
            StepSlider(title: "Weight", options: Self.weights, selection: $lab.current.weight, start: 3, id: "weight")
            StepSlider(title: "Width", options: Self.widths, selection: $lab.current.width, start: 2, id: "width")
        } header: {
            Text("Font")
        } footer: {
            Text("Sizes are at the default text size and still scale with Dynamic Type. Families are Apple's own, installed with iOS.")
        }
    }
}

private struct SpacingSection: View {
    @Bindable var lab: TypeLab

    var body: some View {
        Section("Spacing") {
            ValueSlider(title: "Tracking", value: $lab.current.tracking, in: -2...12, step: 0.5, start: 0, id: "tracking") {
                $0.formatted(.number.precision(.fractionLength(0...1))) + " pt"
            }
            ValueSlider(title: "Leading", value: $lab.current.lineSpacing, in: 0...32, step: 1, start: 0, id: "leading") {
                "+\(Int($0)) pt"
            }
        }
    }
}

private struct LinesSection: View {
    @Bindable var lab: TypeLab

    var body: some View {
        Section("Lines") {
            Picker("Case", selection: $lab.current.textCase) {
                Text("As Designed").tag(Text.Case?.none)
                Text("Uppercase").tag(Text.Case?.some(.uppercase))
                Text("Lowercase").tag(Text.Case?.some(.lowercase))
            }
            .accessibilityIdentifier("typelab.case")
            Picker("Alignment", selection: $lab.current.alignment) {
                Text("As Designed").tag(TextAlignment?.none)
                Label("Leading", systemImage: "text.alignleft").tag(TextAlignment?.some(.leading))
                Label("Center", systemImage: "text.aligncenter").tag(TextAlignment?.some(.center))
                Label("Trailing", systemImage: "text.alignright").tag(TextAlignment?.some(.trailing))
            }
            .accessibilityIdentifier("typelab.alignment")
            Toggle("Monospaced Digits", isOn: Binding(get: { lab.current.monospacedDigits == true },
                                                     set: { lab.current.monospacedDigits = $0 ? true : nil }))
                .accessibilityIdentifier("typelab.digits")
        }
    }
}

private struct BehaviorSection: View {
    @Bindable var lab: TypeLab

    var body: some View {
        Section {
            Picker("Wrap or Truncate", selection: $lab.current.lines) {
                Text("As Designed").tag(TextOverride.Lines?.none)
                Text("Wrap").tag(TextOverride.Lines?.some(.wrap))
                ForEach([1, 2, 3, 5], id: \.self) { lines in
                    Text("Truncate after ^[\(lines) line](inflect: true)").tag(TextOverride.Lines?.some(.limit(lines)))
                }
            }
            .accessibilityIdentifier("typelab.lines")
            Picker("Truncation", selection: $lab.current.truncation) {
                Text("As Designed").tag(Text.TruncationMode?.none)
                Text("Start").tag(Text.TruncationMode?.some(.head))
                Text("Middle").tag(Text.TruncationMode?.some(.middle))
                Text("End").tag(Text.TruncationMode?.some(.tail))
            }
            .accessibilityIdentifier("typelab.truncation")
            ValueSlider(title: "Minimum Scale", value: $lab.current.minimumScale, in: 0.3...1, step: 0.05, start: 1,
                        id: "scale") { $0.formatted(.percent.precision(.fractionLength(0))) }
            Picker("Smallest Text Size", selection: limit(\.lowerBound)) {
                Text("As Designed").tag(DynamicTypeSize?.none)
                ForEach(DynamicTypeSize.allCases, id: \.self) { Text($0.name).tag(Optional($0)) }
            }
            .accessibilityIdentifier("typelab.smallest")
            Picker("Largest Text Size", selection: limit(\.upperBound)) {
                Text("As Designed").tag(DynamicTypeSize?.none)
                ForEach(DynamicTypeSize.allCases, id: \.self) { Text($0.name).tag(Optional($0)) }
            }
            .accessibilityIdentifier("typelab.largest")
        } header: {
            Text("Behaviors")
        } footer: {
            Text("""
            Text that sets its own font keeps it under Everything; our kit's text names its role, so a role's \
            override reaches it anyway. Navigation and tab bar titles, alerts, menus and other chrome UIKit \
            draws take the system's type and can't be restyled from SwiftUI, by design (rule 1). \
            Saving these overrides into complexions comes in Phase 0b.
            """)
        }
    }

    /// One end of the text size limits. An end at the far end of Dynamic Type is no limit,
    /// so both ends there means As Designed.
    private func limit(_ end: KeyPath<ClosedRange<DynamicTypeSize>, DynamicTypeSize>) -> Binding<DynamicTypeSize?> {
        let first = DynamicTypeSize.allCases.first ?? .xSmall
        let last = DynamicTypeSize.allCases.last ?? .accessibility5
        let isLower = end == \.lowerBound
        return Binding {
            guard let range = lab.current.typeSizes else { return nil }
            let value = isLower ? range.lowerBound : range.upperBound
            return value == (isLower ? first : last) ? nil : value
        } set: { new in
            var low = lab.current.typeSizes?.lowerBound ?? first
            var high = lab.current.typeSizes?.upperBound ?? last
            if isLower { low = new ?? first } else { high = new ?? last }
            let range = min(low, high)...max(low, high)
            lab.current.typeSizes = range == first...last ? nil : range
        }
    }
}

// MARK: - Control pieces

/// A slider for an optional value: As Designed until it moves, with a button to go back.
private struct ValueSlider: View {
    let title: LocalizedStringResource
    @Binding var value: Double?
    let range: ClosedRange<Double>
    let step: Double
    let start: Double
    let id: String
    let format: (Double) -> String

    init(title: LocalizedStringResource, value: Binding<Double?>, in range: ClosedRange<Double>, step: Double, start: Double,
         id: String, format: @escaping (Double) -> String) {
        self.title = title
        _value = value
        self.range = range
        self.step = step
        self.start = start
        self.id = id
        self.format = format
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            ValueHeader(title: title, value: value.map { Text(verbatim: format($0)) }, id: id) { value = nil }
            Slider(value: Binding { value ?? start } set: { value = $0 }, in: range, step: step) {
                Text(title)
            }
            .accessibilityValue(value.map { Text(verbatim: format($0)) } ?? Text("As Designed"))
            .accessibilityIdentifier("typelab.\(id)")
        }
    }
}

/// A slider that steps through named options, such as the nine weights.
private struct StepSlider<Value: Hashable>: View {
    let title: LocalizedStringResource
    let options: [(Value, LocalizedStringResource)]
    @Binding var selection: Value?
    let start: Int
    let id: String

    private var index: Int? { options.firstIndex { $0.0 == selection } }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            ValueHeader(title: title, value: index.map { Text(options[$0].1) }, id: id) { selection = nil }
            Slider(value: Binding { Double(index ?? start) } set: { selection = options[Int($0.rounded())].0 },
                   in: 0...Double(options.count - 1), step: 1) {
                Text(title)
            }
            .accessibilityValue(index.map { Text(options[$0].1) } ?? Text("As Designed"))
            .accessibilityIdentifier("typelab.\(id)")
        }
    }
}

/// A control's name, its value or As Designed, and a button that puts it back.
private struct ValueHeader: View {
    let title: LocalizedStringResource
    let value: Text?
    let id: String
    let clear: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
            Text(title)
            Spacer(minLength: Tokens.Spacing.s)
            (value ?? Text("As Designed"))
                .monospacedDigit()
                .foregroundStyle(value == nil ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
                .contentTransition(.numericText())
            if value != nil {
                Button("Use As Designed", systemImage: "arrow.uturn.backward.circle.fill", action: clear)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                    .contentShape(.rect)
                    .padding(.vertical, -Tokens.Spacing.m)
                    .accessibilityIdentifier("typelab.\(id).clear")
            }
        }
    }
}

/// A row of font swatches that scrolls sideways.
private struct SwatchRow<Content: View>: View {
    let label: LocalizedStringResource
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(label)
            ScrollView(.horizontal) {
                HStack(spacing: Tokens.Spacing.s) { content }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }
}

/// "Aa" in a font, with its name, outlined in the tint when chosen.
private struct Swatch: View {
    let title: Text
    let font: Font
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: Tokens.Spacing.xxs) {
                Text(verbatim: "Aa").font(font)
                title.font(.caption).lineLimit(1)
            }
            .padding(.horizontal, Tokens.Spacing.m)
            .padding(.vertical, Tokens.Spacing.s)
            .frame(minWidth: Tokens.Size.hitTarget * 1.75, minHeight: Tokens.Size.hitTarget)
            .background(selected ? AnyShapeStyle(.tint.opacity(0.14)) : AnyShapeStyle(Backdrop.groupedBackground),
                        in: .rect(cornerRadius: Tokens.Radius.m))
            .overlay {
                RoundedRectangle(cornerRadius: Tokens.Radius.m)
                    .strokeBorder(.tint, lineWidth: selected ? 2 : 0)
            }
            .contentShape(.rect(cornerRadius: Tokens.Radius.m))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
