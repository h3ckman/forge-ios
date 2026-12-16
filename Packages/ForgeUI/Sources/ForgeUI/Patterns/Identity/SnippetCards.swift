// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// Thingforge's cards for Siri, Spotlight and Shortcuts: the views App Intents show as snippets
// (`ShowsSnippetView`, `requestConfirmation(…, snippetIntent:)`). They are content only: Siri
// draws the platter they sit on and its own Confirm and Cancel, so nothing here draws a
// background, a border or Siri's buttons. Each reads at a glance, as Apple's own snippets do:
// one big answer, a few supporting facts, and the printer named and colored so two printers are
// never confused (personal touches). They follow Light, Dark, Increased Contrast and every text
// size, stacking at the accessibility sizes (rule 44).

/// The common frame of a snippet: its padding and spacing, and a header naming what it's about.
public struct SnippetCard<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Tokens.Spacing.l)
    }
}

/// A snippet's lead: `Label`'s icon beside its title, top-aligned, with room for a title and
/// a line under it. A `LabelStyle`, so the icon and words stay one label to VoiceOver.
private struct SnippetLabelStyle: LabelStyle {
    var alignment: VerticalAlignment = .top
    var spacing: Double = Tokens.Spacing.m

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: alignment, spacing: spacing) {
            configuration.icon
            configuration.title
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The header of a snippet: the thing's badge in its own color, its name, a line under it, and
/// an accessory such as a state badge. The badge is decoration; the name says which printer.
public struct SnippetHeader<Accessory: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let color: IdentityColor?
    private let symbol: String
    private let accessory: Accessory
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(title: Text, subtitle: Text? = nil, color: IdentityColor? = nil, symbol: String = "printer.fill",
                @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.subtitle = subtitle
        self.color = color
        self.symbol = symbol
        self.accessory = accessory()
    }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Tokens.Spacing.s))
        layout {
            Label {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    title.textRole(.header).font(.headline)
                    if let subtitle {
                        subtitle.textRole(.caption).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            } icon: {
                if let color {
                    IdentityBadge(color: color, symbol: symbol, size: .small)
                } else {
                    Image(systemName: symbol).foregroundStyle(.secondary).imageScale(.large)
                }
            }
            .labelStyle(SnippetLabelStyle(alignment: .center, spacing: Tokens.Spacing.s))
            .fixedSize(horizontal: false, vertical: true)
            if !typeSize.isAccessibilitySize { Spacer(minLength: Tokens.Spacing.s) }
            accessory
        }
        .accessibilityElement(children: .combine)
    }
}

public extension SnippetHeader where Accessory == EmptyView {
    init(title: Text, subtitle: Text? = nil, color: IdentityColor? = nil, symbol: String = "printer.fill") {
        self.init(title: title, subtitle: subtitle, color: color, symbol: symbol) { EmptyView() }
    }
}

// MARK: - Print status

/// What the print status card says about one printer.
public struct PrintStatus: Sendable {
    public var printer: Text
    public var color: IdentityColor?
    public var symbol: String
    public var state: PrinterStateBadge.State
    /// The job's name, or nil when nothing is printing.
    public var job: Text?
    public var progress: Double?
    /// The big answer: "1 hr 12 min left", "Ready", "Done at 4:12 PM".
    public var headline: Text
    /// "Layer 84 of 200".
    public var detail: Text?
    public var nozzle: Text?
    public var bed: Text?
    /// The heaters' warmth from 0 to 1, for their heat-scale color.
    public var nozzleHeat: Double
    public var bedHeat: Double
    /// Why it stopped, for a failed print; what's wrong, offline.
    public var message: Text?

    public init(printer: Text, color: IdentityColor? = nil, symbol: String = "printer.fill",
                state: PrinterStateBadge.State, job: Text? = nil, progress: Double? = nil, headline: Text,
                detail: Text? = nil, nozzle: Text? = nil, bed: Text? = nil, nozzleHeat: Double = 0, bedHeat: Double = 0,
                message: Text? = nil) {
        self.printer = printer
        self.color = color
        self.symbol = symbol
        self.state = state
        self.job = job
        self.progress = progress
        self.headline = headline
        self.detail = detail
        self.nozzle = nozzle
        self.bed = bed
        self.nozzleHeat = nozzleHeat
        self.bedHeat = bedHeat
        self.message = message
    }
}

/// "How's my print?": one printer's state, its progress in a capacity gauge, the time left as the
/// big answer, and the heaters; with a camera still when the printer has one.
public struct PrintStatusSnippet<Still: View>: View {
    private let status: PrintStatus
    private let still: Still
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ status: PrintStatus, @ViewBuilder still: () -> Still) {
        self.status = status
        self.still = still()
    }

    public var body: some View {
        SnippetCard {
            SnippetHeader(title: status.printer, subtitle: status.job, color: status.color, symbol: status.symbol) {
                PrinterStateBadge(status.state)
            }
            still
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.m))
                : AnyLayout(HStackLayout(alignment: .center, spacing: Tokens.Spacing.l))
            layout {
                if let progress = status.progress {
                    Gauge(value: progress) {
                        Text("Progress", bundle: .module)
                    } currentValueLabel: {
                        Text(progress, format: .percent.precision(.fractionLength(0)))
                            .contentTransition(.numericText(value: progress))
                    }
                    .gaugeStyle(.accessoryCircularCapacity)
                    .tint(Color(status.state.color))
                } else {
                    PrinterStateSymbol(status.state)
                        .font(.largeTitle)
                        .foregroundStyle(Color(status.state.color))
                }
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    status.headline
                        .textRole(.number)
                        .font(.title2.weight(.semibold))
                        .contentTransition(.numericText())
                    if let detail = status.detail {
                        detail.textRole(.caption).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            if let message = status.message {
                Label { message } icon: { Image(systemName: status.state.systemImage) }
                    .font(.subheadline)
                    .foregroundStyle(status.state == .error ? AnyShapeStyle(Color(status.state.color)) : AnyShapeStyle(.secondary))
            }
            if status.nozzle != nil || status.bed != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Tokens.Spacing.l) { heaters }
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xs) { heaters }
                }
                .font(.subheadline)
            }
        }
    }

    @ViewBuilder private var heaters: some View {
        if let nozzle = status.nozzle {
            Label { nozzle.monospacedDigit() } icon: {
                Image(systemName: "flame.fill").foregroundStyle(HeatScale.color(at: status.nozzleHeat))
            }
            .accessibilityLabel(Text("Nozzle \(nozzle)", bundle: .module))
        }
        if let bed = status.bed {
            Label { bed.monospacedDigit() } icon: {
                Image(systemName: "square.3.layers.3d.bottom.filled").foregroundStyle(HeatScale.color(at: status.bedHeat))
            }
            .accessibilityLabel(Text("Bed \(bed)", bundle: .module))
        }
    }
}

public extension PrintStatusSnippet where Still == EmptyView {
    init(_ status: PrintStatus) { self.init(status) { EmptyView() } }
}

/// "How are my printers?": every printer in a row of its own: its color, name, state and progress.
public struct PrintersSnippet: View {
    private let printers: [PrintStatus]

    public init(_ printers: [PrintStatus]) { self.printers = printers }

    public var body: some View {
        SnippetCard {
            CardRows(spacing: Tokens.Spacing.m) {
                ForEach(Array(printers.enumerated()), id: \.offset) { _, printer in
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                        SnippetHeader(title: printer.printer, subtitle: printer.headline, color: printer.color,
                                      symbol: printer.symbol) {
                            PrinterStateBadge(printer.state)
                        }
                        if let progress = printer.progress, printer.state == .printing || printer.state == .paused {
                            ProgressView(value: progress)
                                .tint(Color(printer.state.color))
                                .accessibilityLabel(Text("Progress", bundle: .module))
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Confirmation

/// "Pause it": what's about to happen, before Siri asks to confirm. Siri adds Confirm and Cancel;
/// the card names the printer and the consequence, marks a destructive action in red with its
/// symbol, and says when Face ID is needed because the phone is away from home.
public struct ConfirmationSnippet: View {
    private let title: Text
    private let message: Text
    private let systemImage: String
    private let isDestructive: Bool
    private let printer: Text
    private let color: IdentityColor?
    private let consequences: [Text]
    private let needsAuthentication: Bool

    /// - Parameters:
    ///   - consequences: what follows, one line each: "The nozzle stays at 215 °C".
    ///   - needsAuthentication: away from home, an action that moves or heats the printer asks
    ///     for Face ID first.
    public init(title: Text, message: Text, systemImage: String, isDestructive: Bool = false, printer: Text,
                color: IdentityColor? = nil, consequences: [Text] = [], needsAuthentication: Bool = false) {
        self.title = title
        self.message = message
        self.systemImage = systemImage
        self.isDestructive = isDestructive
        self.printer = printer
        self.color = color
        self.consequences = consequences
        self.needsAuthentication = needsAuthentication
    }

    public var body: some View {
        SnippetCard {
            Label {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    title.textRole(.title).font(.title3.weight(.semibold))
                    message.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: systemImage)
                    .font(.title)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(isDestructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(.tint))
            }
            .labelStyle(SnippetLabelStyle())
            HStack(spacing: Tokens.Spacing.xs) {
                if let color { IdentityDot(color) }
                printer.font(.subheadline.weight(.medium))
            }
            if !consequences.isEmpty {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    ForEach(Array(consequences.enumerated()), id: \.offset) { _, line in
                        Label { line } icon: { Image(systemName: "arrow.turn.down.right") }
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if needsAuthentication {
                GroupBox {
                    Label {
                        Text("You're away from home, so this asks for Face ID.", bundle: .module)
                    } icon: {
                        Image(systemName: "faceid")
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Search results

/// One model in search results.
public struct SnippetResult: Identifiable, Sendable {
    public let id: String
    public var name: Text
    public var source: Text
    public var license: Text
    /// The printer it fits, or nil when it's too big for any.
    public var fits: Text?
    public var color: Color
    public var systemImage: String

    public init(id: String, name: Text, source: Text, license: Text, fits: Text?, color: Color, systemImage: String) {
        self.id = id
        self.name = name
        self.source = source
        self.license = license
        self.fits = fits
        self.color = color
        self.systemImage = systemImage
    }
}

/// "Find a spool holder": results, each with its source, its license (forge D-33) and whether it
/// fits your printer; none shows the system's search empty state.
public struct SearchResultsSnippet: View {
    private let query: String
    private let results: [SnippetResult]

    public init(query: String, results: [SnippetResult]) {
        self.query = query
        self.results = results
    }

    public var body: some View {
        if results.isEmpty {
            ContentUnavailableView.search(text: query)
                .padding(.vertical, Tokens.Spacing.l)
        } else {
            SnippetCard {
                CardRows(spacing: Tokens.Spacing.m) {
                    ForEach(results) { result in
                        Label {
                            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                                result.name.textRole(.header).font(.headline)
                                result.source.font(.subheadline).foregroundStyle(.secondary)
                                FlowLayout(spacing: Tokens.Spacing.xs) {
                                    if let fits = result.fits {
                                        Label { fits } icon: { Image(systemName: "checkmark.seal.fill").foregroundStyle(.green) }
                                    } else {
                                        Label { Text("Too big for your printers", bundle: .module) } icon: {
                                            Image(systemName: "arrow.up.left.and.arrow.down.right").foregroundStyle(.orange)
                                        }
                                    }
                                    Label { result.license } icon: { Image(systemName: "c.circle") }
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.top, Tokens.Spacing.xxs)
                            }
                        } icon: {
                            IconTile(systemImage: result.systemImage, color: result.color, size: results.count == 1 ? .large : .regular)
                        }
                        .labelStyle(SnippetLabelStyle())
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

// MARK: - Make a part, slice

/// "Make a 40 mm hook": the generator's result: a preview, its size, the settings it used, and
/// Open on the Plate. The preview is the app's own render. In a snippet the button is a
/// `Button(intent:)`: a snippet's buttons run App Intents, as a widget's do.
public struct MakePartSnippet<Preview: View, Action: View>: View {
    private let name: Text
    private let size: Text
    private let settings: [(label: Text, value: Text)]
    private let action: Action
    private let preview: Preview

    /// - Parameter action: Open on the Plate, a `Button(intent:)` with a `Label`; the snippet
    ///   gives it the primary action style.
    public init(name: Text, size: Text, settings: [(label: Text, value: Text)], @ViewBuilder action: () -> Action,
                @ViewBuilder preview: () -> Preview) {
        self.name = name
        self.size = size
        self.settings = settings
        self.action = action()
        self.preview = preview()
    }

    public var body: some View {
        SnippetCard {
            GroupBox {
                preview
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: Tokens.Size.thumbnail * 3)
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                name.textRole(.title).font(.title3.weight(.semibold))
                Label { size.monospacedDigit() } icon: { Image(systemName: "ruler") }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Grid(alignment: .leading, horizontalSpacing: Tokens.Spacing.l, verticalSpacing: Tokens.Spacing.xs) {
                ForEach(Array(settings.enumerated()), id: \.offset) { _, setting in
                    GridRow {
                        setting.label.foregroundStyle(.secondary)
                        setting.value.monospacedDigit()
                    }
                }
            }
            .font(.subheadline)
            action
                .actionButton(.primary, fillsWidth: true)
        }
    }
}

public extension MakePartSnippet where Action == Button<Label<Text, Image>> {
    /// Open on the Plate as a closure, for the app and previews. Siri and Shortcuts need the
    /// button to run an App Intent: use `init(name:size:settings:action:preview:)` there.
    init(name: Text, size: Text, settings: [(label: Text, value: Text)], open: Text, action: @escaping () -> Void,
         @ViewBuilder preview: () -> Preview) {
        self.init(name: name, size: size, settings: settings, action: {
            Button(action: action) {
                Label { open } icon: { Image(systemName: "square.on.square.dashed") }
            }
        }, preview: preview)
    }
}

/// One plate in a slice result.
public struct SlicedPlate: Identifiable, Sendable {
    public let id: Int
    public var name: Text
    public var time: Text
    public var grams: Text

    public init(id: Int, name: Text, time: Text, grams: Text) {
        self.id = id
        self.name = name
        self.time = time
        self.grams = grams
    }
}

/// "Slice it": time, filament and layers as three big numbers, any warnings, and each plate
/// when there are several.
public struct SliceResultSnippet: View {
    private let title: Text
    private let time: Text
    private let grams: Text
    private let layers: Text
    private let warnings: [Text]
    private let plates: [SlicedPlate]

    public init(title: Text, time: Text, grams: Text, layers: Text, warnings: [Text] = [], plates: [SlicedPlate] = []) {
        self.title = title
        self.time = time
        self.grams = grams
        self.layers = layers
        self.warnings = warnings
        self.plates = plates
    }

    public var body: some View {
        SnippetCard {
            SnippetHeader(title: title, symbol: "square.stack.3d.up.fill")
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Tokens.Spacing.xl) { metrics }
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) { metrics }
            }
            if !warnings.isEmpty {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    ForEach(Array(warnings.enumerated()), id: \.offset) { _, warning in
                        Label { warning } icon: { Image(systemName: "exclamationmark.triangle.fill") }
                            .symbolRenderingMode(.multicolor)
                            .font(.subheadline)
                    }
                }
            }
            if plates.count > 1 {
                VStack(spacing: Tokens.Spacing.xs) {
                    ForEach(plates) { plate in
                        LabeledContent {
                            Text("\(plate.time) · \(plate.grams)", bundle: .module).monospacedDigit()
                        } label: {
                            Label { plate.name } icon: { Image(systemName: "\(min(plate.id, 50)).square") }
                        }
                        .font(.subheadline)
                    }
                }
            }
        }
    }

    @ViewBuilder private var metrics: some View {
        metric(time, label: Text("Print time", bundle: .module), systemImage: "clock")
        metric(grams, label: Text("Filament", bundle: .module), systemImage: "scalemass")
        metric(layers, label: Text("Layers", bundle: .module), systemImage: "square.3.layers.3d")
    }

    private func metric(_ value: Text, label: Text, systemImage: String) -> some View {
        LabeledContent {
            value
        } label: {
            Label { label } icon: { Image(systemName: systemImage) }
        }
        .labeledContentStyle(.metric)
    }
}

// MARK: - Spools, camera, failure

/// One spool in the spools card.
public struct SnippetSpool: Identifiable, Sendable {
    public let id: String
    public var name: Text
    public var material: Text
    public var color: Color
    public var remaining: Double
    public var grams: Text

    public init(id: String, name: Text, material: Text, color: Color, remaining: Double, grams: Text) {
        self.id = id
        self.name = name
        self.material = material
        self.color = color
        self.remaining = remaining
        self.grams = grams
    }
}

/// "How much PLA have I got?": each spool's color, material and grams left in a gauge, and a
/// warning for any running low (below `lowStock`).
public struct SpoolsSnippet: View {
    private let spools: [SnippetSpool]
    private let lowStock: Double

    public init(_ spools: [SnippetSpool], lowStock: Double = 0.15) {
        self.spools = spools
        self.lowStock = lowStock
    }

    public var body: some View {
        SnippetCard {
            ForEach(spools) { spool in
                let low = spool.remaining < lowStock
                HStack(spacing: Tokens.Spacing.m) {
                    Image(systemName: "circle.circle.fill")
                        .font(.title)
                        .foregroundStyle(spool.color)
                        .overlay { Image(systemName: "circle.circle").font(.title).foregroundStyle(.separator) }
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        HStack {
                            spool.name.font(.headline)
                            Spacer()
                            spool.grams.font(.subheadline.weight(.medium)).monospacedDigit()
                        }
                        Gauge(value: spool.remaining) {
                            spool.material
                        }
                        .gaugeStyle(.linearCapacity)
                        .tint(low ? Color.orange : Color.secondary)
                        HStack(spacing: Tokens.Spacing.xs) {
                            spool.material
                            if low {
                                Label { Text("Running low", bundle: .module) } icon: {
                                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                                }
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// "Show me the camera": the latest still and how old it is, or, for a camera that can't give
/// stills (HomeKit), where to see it live.
public struct CameraSnippet<Still: View>: View {
    private let printer: Text
    private let color: IdentityColor?
    private let age: Text?
    private let still: Still

    /// - Parameter age: "Taken 3 s ago"; nil for a camera with no stills, which then says to
    ///   open the app.
    public init(printer: Text, color: IdentityColor? = nil, age: Text?, @ViewBuilder still: () -> Still) {
        self.printer = printer
        self.color = color
        self.age = age
        self.still = still()
    }

    public var body: some View {
        SnippetCard {
            SnippetHeader(title: printer, color: color, symbol: "web.camera.fill")
            if let age {
                still
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                Label { age } icon: { Image(systemName: "clock") }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                GroupBox {
                    ContentUnavailableView {
                        Label { Text("No Still from This Camera", bundle: .module) } icon: { Image(systemName: "video.slash") }
                    } description: {
                        Text("Home cameras only stream live. Open Thingforge for the live view.", bundle: .module)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

/// "Why did it fail?": the likely cause, the evidence (a log line, a still), and what to try
/// next, in order. The explanation is the app's own diagnosis; when a model wrote it, it carries
/// the AI mark (rule 28) in `cause`'s caption.
public struct FailureSnippet<Evidence: View>: View {
    private let printer: Text
    private let color: IdentityColor?
    private let cause: Text
    private let caption: Text?
    private let logLine: String?
    private let steps: [Text]
    private let evidence: Evidence

    public init(printer: Text, color: IdentityColor? = nil, cause: Text, caption: Text? = nil, logLine: String? = nil,
                steps: [Text], @ViewBuilder evidence: () -> Evidence) {
        self.printer = printer
        self.color = color
        self.cause = cause
        self.caption = caption
        self.logLine = logLine
        self.steps = steps
        self.evidence = evidence()
    }

    public var body: some View {
        SnippetCard {
            SnippetHeader(title: printer, color: color) { PrinterStateBadge(.error) }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text("Likely cause", bundle: .module).font(.caption).foregroundStyle(.secondary).textCase(.uppercase)
                cause.textRole(.title).font(.title3.weight(.semibold))
                if let caption { caption.font(.caption).foregroundStyle(.secondary) }
            }
            HStack(alignment: .top, spacing: Tokens.Spacing.s) {
                evidence
                if let logLine {
                    GroupBox {
                        Text(verbatim: logLine)
                            .font(.caption.monospaced())
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    } label: {
                        Label { Text("Log", bundle: .module) } icon: { Image(systemName: "text.alignleft") }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text("Try next", bundle: .module).font(.caption).foregroundStyle(.secondary).textCase(.uppercase)
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    Label { step } icon: { Image(systemName: "\(index + 1).circle.fill").foregroundStyle(.tint) }
                        .font(.subheadline)
                }
            }
        }
    }
}

// MARK: - Errors

/// When Siri can't do it: what's wrong in a sentence and the one thing that helps. Worded for
/// being read aloud, too. In a snippet the button is a `Button(intent:)`: a snippet's buttons
/// run App Intents, as a widget's do.
public struct SnippetMessage<Action: View>: View {
    private let title: Text
    private let message: Text
    private let systemImage: String
    private let action: Action

    /// - Parameter action: the one thing that helps, a `Button(intent:)`; the snippet gives it
    ///   the secondary action style.
    public init(title: Text, message: Text, systemImage: String, @ViewBuilder action: () -> Action) {
        self.title = title
        self.message = message
        self.systemImage = systemImage
        self.action = action()
    }

    public var body: some View {
        SnippetCard {
            Label {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    title.textRole(.title).font(.headline)
                    message.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: systemImage)
                    .font(.title)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
            }
            .labelStyle(SnippetLabelStyle())
            action
                .actionButton(.secondary, fillsWidth: true)
        }
    }
}

public extension SnippetMessage where Action == EmptyView {
    /// A message with nothing to do about it.
    init(title: Text, message: Text, systemImage: String) {
        self.init(title: title, message: message, systemImage: systemImage) { EmptyView() }
    }
}

public extension SnippetMessage where Action == Button<Text> {
    /// The action as a closure, for the app and previews. Siri and Shortcuts need the button to
    /// run an App Intent: use `init(title:message:systemImage:action:)` with `Button(intent:)` there.
    init(title: Text, message: Text, systemImage: String, action: Text, perform: @escaping () -> Void) {
        self.init(title: title, message: message, systemImage: systemImage) {
            Button(action: perform) { action }
        }
    }
}
