// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension RowsAndStatusPatternEntries {
    static let settingsForm = GalleryEntry(
        id: "kit.settings-form", name: "Settings Form",
        summary: "A grouped form with icon tiles, explained toggles, pickers by kind, steppers, numbers with units, a destructive section and About.",
        group: .formsAndInput, layer: .pattern, status: .needsReview,
        variants: [Variant("app", "App Settings"), Variant("printer", "Printer Settings"),
                   Variant("pickers", "Pickers by Kind"), Variant("toggles", "Explained Toggles"),
                   Variant("numbers", "Numbers & Units")],
        states: [.full, .loading, .disabled],
        controls: [.textLength, .toggle("tiles", "Icon tiles", true), .toggle("destructive", "Destructive section", true)],
        rules: [8, 10, 20, 21, 22, 25, 35, 36, 43, 44],
        builtFrom: ["Form", "Section { } header: { } footer: { }", "Toggle", "Picker", ".pickerStyle(.menu)", ".pickerStyle(.inline)",
                    ".pickerStyle(.navigationLink)", ".pickerStyle(.segmented)", "Stepper", "Slider", "NumberEntry",
                    "TextField(value:format:)", "LabeledContent", "IconTile", "IconTileRow", "NavigationLink",
                    "Button(role: .destructive)", ".confirmationDialog", "ProgressView", "Measurement", ".rollingNumber(_:)",
                    "Link(destination:)"],
        usedIn: ["Settings", "Printer settings", "Slice settings"],
        whenToUse: "Settings people change now and then: a grouped Form, one idea per section, every toggle explained, each picker the kind its options need (rule 20), numbers in the units the person chose, destructive actions alone at the end, and About last.",
        whenNotToUse: "Settings that belong to a task in progress (slicing a plate): put them in the task's sheet or inspector. A form someone must complete to continue: use a task sheet with its check. Never a toggle for an action that runs once.",
        motion: "iOS's own: toggles slide, menu pickers grow from their row, navigation pickers push, steppers and number entry roll their digits, and options revealed by a toggle slide in with the list's animation. With Reduce Motion they fade or land at once.",
        snippet: """
        Form {
            Section {
                Toggle(isOn: $notifiesWhenDone) {
                    Label {
                        Text("Print finished")
                        Text("Even when the app is closed.")
                    } icon: { IconTile(systemImage: "bell.badge.fill", color: .red, size: .small) }
                }
                Picker("Temperature", selection: $unit) { … }.pickerStyle(.menu)
                NumberEntry(Text("Nozzle"), value: $nozzle, in: 0...300, step: 5, unit: "°C")
            }
            Section { Button("Forget This Printer", role: .destructive) { confirms = true } }
        }
        """,
        stage: .fill(minHeight: 560),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SettingsFormStage(context: context)
    }
}

// MARK: - Stage

private struct SettingsFormStage: View {
    let context: EntryContext
    @State private var model = SettingsSample()

    var body: some View {
        NavigationStack {
            Group {
                switch context.variant {
                case "printer": PrinterSettingsForm(context: context, model: $model)
                case "pickers": PickersForm(context: context, model: $model)
                case "toggles": TogglesForm(context: context, model: $model)
                case "numbers": NumbersForm(context: context, model: $model)
                default: AppSettingsForm(context: context, model: $model)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: SettingsPage.self) { page in
                SettingsPageView(page: page, context: context, model: $model)
            }
        }
        .disabled(context.state == .disabled)
        .onAppear {
            model.celsius = context.conditions.temperature == .celsius
            model.millimeters = context.conditions.length == .millimeters
        }
        .formsStageHeight(context.variant == "app" || context.variant == "printer" ? 1_100 : 760)
        .accessibilityIdentifier(context.id("form"))
    }
}

/// Everything the sample forms change, so moving between variants keeps the values.
private struct SettingsSample {
    enum Appearance: String, CaseIterable, Identifiable { case device = "Match Device", light = "Light", dark = "Dark"; var id: String { rawValue } }
    enum Slicer: String, CaseIterable, Identifiable { case orca = "OrcaSlicer", native = "Native (Beta)"; var id: String { rawValue } }
    enum Connector: String, CaseIterable, Identifiable { case moonraker = "Moonraker", octoPrint = "OctoPrint", export = "Export Only"; var id: String { rawValue } }
    enum Surface: String, CaseIterable, Identifiable { case smooth = "Smooth PEI", textured = "Textured PEI", glass = "Glass"; var id: String { rawValue } }
    enum Infill: String, CaseIterable, Identifiable { case grid = "Grid", gyroid = "Gyroid", lightning = "Lightning"; var id: String { rawValue } }
    enum Show: String, CaseIterable, Identifiable { case models = "Models", gcode = "G-code", all = "All"; var id: String { rawValue } }
    enum BrimType: String, CaseIterable, Identifiable { case outer = "Outer Only", inner = "Inner Only", both = "Both"; var id: String { rawValue } }

    var notifiesFinished = true
    var notifiesHeated = false
    var liveActivity = true
    var diagnostics = false
    var celsius = true
    var millimeters = true
    var appearance = Appearance.device
    var slicer = Slicer.orca
    var material = "PLA"
    var historyDays = 90
    var nozzle = 215.0
    var bed = 60.0
    var name = "Ender 3 Pro"
    var connector = Connector.moonraker
    var zOffset = -0.05
    var showsCamera = true
    var frameRate = 15
    var flipsCamera = false
    var notifiesThisPrinter = true
    var surface = Surface.textured
    var infill = Infill.gyroid
    var show = Show.all
    var autoLevel = true
    var supports = false
    var brim = true
    var brimWidth = 5.0
    var brimType = BrimType.outer
    var cloudPrompts = false
    var layerHeight = 0.2
    var firstLayer = 0.24
    var copies = 1
    var walls = 2
    var fan = 0.8
    var nozzleDiameter: Double? = 0.4
    var testing = TestState.idle

    enum TestState: Equatable {
        case idle, testing, passed(ms: Int)

        var isPassed: Bool {
            if case .passed = self { return true }
            return false
        }
    }
}

/// Pages the sample forms push to.
private enum SettingsPage: Hashable {
    case printers, filament, slicer, about, licenses, connector
}

// MARK: - Shared rows

/// A row label with its full-color tile (rule 36), or without one when the Icon tiles control is off.
private struct TileLabel: View {
    let context: EntryContext
    let title: String
    var line: String?
    let systemImage: String
    let color: Color

    var body: some View {
        if context.flag("tiles") {
            Label {
                Text(context.text(title))
                if let line { Text(context.text(line)) }
            } icon: {
                IconTile(systemImage: systemImage, color: color, size: .small)
            }
        } else {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(title))
                if let line { Text(context.text(line)).font(.footnote).foregroundStyle(.secondary) }
            }
        }
    }
}

/// A value that comes from somewhere else (a printer, a count): a spinner in its place while
/// the entry loads, so the row keeps its shape (rule 22, "loading in place").
private struct SourcedValue: View {
    let context: EntryContext
    let value: String
    /// The count `value` shows, so its digits roll when it changes; nil for words such as a version.
    var number: Double?

    var body: some View {
        if context.state == .loading {
            ProgressView().controlSize(.small)
        } else if let number {
            Text(value).rollingNumber(number)
        } else {
            Text(value)
        }
    }
}

private extension EntryContext {
    var unitTemperature: String { conditions.temperature == .celsius ? "°C" : "°F" }
    var unitLength: String { conditions.length == .millimeters ? "mm" : "in" }

    /// A Celsius value shown in Tune's temperature unit, for `NumberEntry`.
    func temperatureBinding(_ celsius: Binding<Double>) -> Binding<Double> {
        let fahrenheit = conditions.temperature == .fahrenheit
        return Binding(get: { fahrenheit ? (celsius.wrappedValue * 9 / 5 + 32).rounded() : celsius.wrappedValue },
                       set: { celsius.wrappedValue = fahrenheit ? ($0 - 32) * 5 / 9 : $0 })
    }

    func temperatureRange(_ range: ClosedRange<Double>) -> ClosedRange<Double> {
        guard conditions.temperature == .fahrenheit else { return range }
        return (range.lowerBound * 9 / 5 + 32).rounded()...(range.upperBound * 9 / 5 + 32).rounded()
    }

    /// A millimeter value shown in Tune's length unit, for `NumberEntry`.
    func lengthBinding(_ millimeters: Binding<Double>) -> Binding<Double> {
        let inches = conditions.length == .inches
        return Binding(get: { inches ? millimeters.wrappedValue / 25.4 : millimeters.wrappedValue },
                       set: { millimeters.wrappedValue = inches ? $0 * 25.4 : $0 })
    }

    func lengthRange(_ range: ClosedRange<Double>) -> ClosedRange<Double> {
        conditions.length == .inches ? (range.lowerBound / 25.4)...(range.upperBound / 25.4) : range
    }

    func lengthStep(_ millimeters: Double) -> Double { conditions.length == .inches ? millimeters / 25.4 : millimeters }
    func lengthDigits(_ digits: Int) -> Int { conditions.length == .inches ? digits + 2 : digits }
}

/// The destructive section: alone at the end, red and centered (rule 21 asks first).
private struct DestructiveSection: View {
    let context: EntryContext
    let title: String
    let question: String
    let message: String
    let confirm: String
    @State private var asks = false

    var body: some View {
        if context.flag("destructive") {
            Section {
                Button(role: .destructive) { asks = true } label: {
                    Text(context.text(title)).frame(maxWidth: .infinity)
                }
                .confirmationDialog(Text(context.text(question)), isPresented: $asks, titleVisibility: .visible) {
                    Button(context.text(confirm), role: .destructive) {}
                } message: {
                    Text(context.text(message))
                }
                .accessibilityIdentifier(context.id("destructive"))
            }
        }
    }
}

// MARK: - App settings

private struct AppSettingsForm: View {
    let context: EntryContext
    @Binding var model: SettingsSample

    var body: some View {
        Form {
            Section {
                NavigationLink(value: SettingsPage.printers) {
                    LabeledContent {
                        SourcedValue(context: context, value: context.number(Double(context.printers.count)),
                                     number: Double(context.printers.count))
                    } label: {
                        TileLabel(context: context, title: "Printers", systemImage: "printer.fill", color: .blue)
                    }
                }
                NavigationLink(value: SettingsPage.filament) {
                    LabeledContent {
                        SourcedValue(context: context, value: context.text("\(context.filaments.count) spools"),
                                     number: Double(context.filaments.count))
                    } label: {
                        TileLabel(context: context, title: "Filament", systemImage: "circle.circle.fill", color: .orange)
                    }
                }
            }

            Section {
                Toggle(isOn: $model.notifiesFinished) {
                    TileLabel(context: context, title: "Print finished", line: "When a print finishes or fails, even with the app closed.",
                              systemImage: "bell.badge.fill", color: .red)
                }
                Toggle(isOn: $model.notifiesHeated) {
                    TileLabel(context: context, title: "Ready to print", line: "When the nozzle and bed reach their temperatures.",
                              systemImage: "flame.fill", color: Color(Tokens.Color.Printer.heating))
                }
                Toggle(isOn: $model.liveActivity) {
                    TileLabel(context: context, title: "Live Activity", line: "A print's progress on the Lock Screen and in the Dynamic Island.",
                              systemImage: "platter.filled.bottom.iphone", color: .green)
                }
            } header: {
                Text(context.text("Notifications"))
            }

            Section {
                Picker(selection: $model.celsius) {
                    Text(verbatim: "°C").tag(true)
                    Text(verbatim: "°F").tag(false)
                } label: {
                    TileLabel(context: context, title: "Temperature", systemImage: "thermometer.medium", color: .red)
                }
                .pickerStyle(.menu)
                Picker(selection: $model.millimeters) {
                    Text(context.text("Millimeters")).tag(true)
                    Text(context.text("Inches")).tag(false)
                } label: {
                    TileLabel(context: context, title: "Length", systemImage: "ruler.fill", color: .indigo)
                }
                .pickerStyle(.menu)
            } header: {
                Text(context.text("Units"))
            }

            Section {
                Picker(selection: $model.appearance) {
                    ForEach(SettingsSample.Appearance.allCases) { Text(context.text($0.rawValue)).tag($0) }
                } label: {
                    Text(context.text("Appearance"))
                }
                .pickerStyle(.inline)
            } header: {
                Text(context.text("Appearance"))
            }

            Section {
                NavigationLink(value: SettingsPage.slicer) {
                    LabeledContent {
                        Text(context.text(model.slicer.rawValue))
                    } label: {
                        TileLabel(context: context, title: "Default slicer", systemImage: "square.stack.3d.up.fill", color: .teal)
                    }
                }
                Picker(selection: $model.material) {
                    ForEach(["PLA", "PETG", "ASA", "TPU"], id: \.self) { Text(verbatim: $0).tag($0) }
                } label: {
                    TileLabel(context: context, title: "Default material", systemImage: "circle.hexagongrid.fill", color: .purple)
                }
                .pickerStyle(.navigationLink)
                NumberEntry(Text(context.text("Preheat nozzle")), value: context.temperatureBinding($model.nozzle),
                            in: context.temperatureRange(0...300), step: 5, unit: context.unitTemperature)
                NumberEntry(Text(context.text("Preheat bed")), value: context.temperatureBinding($model.bed),
                            in: context.temperatureRange(0...120), step: 5, unit: context.unitTemperature)
                Stepper(value: $model.historyDays, in: 7...365, step: 7) {
                    LabeledContent(context.text("Keep history"), value: context.text("\(model.historyDays) days"))
                        .rollingNumber(Double(model.historyDays))
                }
            } header: {
                Text(context.text("Printing"))
            } footer: {
                Text(context.text("Preheat warms the printer before you choose a file. A print's own G-code sets its temperatures."))
            }

            Section {
                Toggle(isOn: $model.diagnostics) {
                    TileLabel(context: context, title: "Share diagnostics", systemImage: "hand.raised.fill", color: .blue)
                }
            } footer: {
                Text(context.text("Sends crash reports with nothing about your models, prints or printers. Everything else stays on this iPhone."))
            }

            DestructiveSection(context: context, title: "Reset All Settings", question: "Reset all settings?",
                               message: "Your printers, projects and history stay. Only these settings go back to how they started.",
                               confirm: "Reset Settings")

            Section {
                NavigationLink(value: SettingsPage.about) {
                    LabeledContent {
                        Text(verbatim: "1.0 (42)").monospacedDigit()
                    } label: {
                        TileLabel(context: context, title: "About Thingforge", systemImage: "info.circle.fill", color: .gray)
                    }
                }
            }
        }
        .navigationTitle(context.text("Settings"))
    }
}

// MARK: - Printer settings

private struct PrinterSettingsForm: View {
    let context: EntryContext
    @Binding var model: SettingsSample
    @Environment(\.forgeMotion) private var motion
    private var printer: Samples.Printer { Samples.printers[0] }
    /// A stand-in for the printer's own Fluidd address.
    private static let fluiddURL = URL(string: "https://example.com/fluidd")!

    var body: some View {
        Form {
            Section {
                HStack(spacing: Tokens.Spacing.m) {
                    IconTile(systemImage: printer.systemImage, color: printer.color, size: .large)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(context.text(model.name)).textRole(.header).font(.title3.weight(.semibold))
                        PrinterStateBadge(context.isOffline ? .offline : .idle)
                    }
                }
                .padding(.vertical, Tokens.Spacing.xs)
                TextField(context.text("Name"), text: $model.name)
                    .accessibilityIdentifier(context.id("name"))
            }

            Section {
                NavigationLink(value: SettingsPage.connector) {
                    LabeledContent(context.text("Connector"), value: context.text(model.connector.rawValue))
                }
                LabeledContent(context.text("Address"), value: "ender.local")
                Button(action: test) {
                    LabeledContent {
                        switch model.testing {
                        case .idle: EmptyView()
                        case .testing: ProgressView().controlSize(.small)
                        case .passed(let ms):
                            Label(context.text("\(ms) ms"), systemImage: "checkmark.circle.fill")
                                .foregroundStyle(Color(Tokens.Color.Status.success))
                                .labelStyle(.titleAndIcon)
                        }
                    } label: {
                        Text(context.text("Test Connection")).foregroundStyle(.tint)
                    }
                }
                .sensoryFeedback(.success, trigger: model.testing) { _, new in new.isPassed }
            } header: {
                Text(context.text("Connection"))
            } footer: {
                Text(context.text(testFooter))
            }

            Section {
                NumberEntry(Text(context.text("Nozzle")), value: context.temperatureBinding($model.nozzle),
                            in: context.temperatureRange(0...300), step: 5, unit: context.unitTemperature)
                NumberEntry(Text(context.text("Bed")), value: context.temperatureBinding($model.bed),
                            in: context.temperatureRange(0...120), step: 5, unit: context.unitTemperature)
                Picker(context.text("Bed surface"), selection: $model.surface) {
                    ForEach(SettingsSample.Surface.allCases) { Text(context.text($0.rawValue)).tag($0) }
                }
                .pickerStyle(.menu)
                Stepper(value: $model.zOffset, in: -0.5...0.5, step: 0.01) {
                    LabeledContent(context.text("Z offset"), value: context.length(model.zOffset, fractionDigits: 2))
                        .rollingNumber(model.zOffset)
                }
            } header: {
                Text(context.text("Preheat and First Layer"))
            } footer: {
                Text(context.text("A smaller Z offset presses the first layer harder into the bed."))
            }

            Section {
                Toggle(isOn: $model.showsCamera.animation(motion.resolve(.forge()))) {
                    Text(context.text("Show camera"))
                    Text(context.text("The printer's webcam on its page and in the Live Activity."))
                }
                if model.showsCamera {
                    Picker(context.text("Frame rate"), selection: $model.frameRate) {
                        ForEach([5, 15, 30], id: \.self) { Text(context.text("\($0) fps")).tag($0) }
                    }
                    .pickerStyle(.menu)
                    Toggle(isOn: $model.flipsCamera) {
                        Text(context.text("Flip vertically"))
                        Text(context.text("For a camera mounted upside down."))
                    }
                }
                Toggle(isOn: $model.notifiesThisPrinter) {
                    Text(context.text("Notify when finished"))
                    Text(context.text("Follows Settings › Notifications for every printer."))
                }
            } header: {
                Text(context.text("Camera and Notifications"))
            }

            Section {
                LabeledContent(context.text("Model"), value: context.text(printer.model))
                LabeledContent(context.text("Firmware")) { SourcedValue(context: context, value: "Klipper v0.12.0") }
                LabeledContent(context.text("Moonraker")) { SourcedValue(context: context, value: "v0.9.3") }
                LabeledContent(context.text("Build volume"),
                               value: "\(context.length(220, fractionDigits: 0)) × \(context.length(220, fractionDigits: 0)) × \(context.length(250, fractionDigits: 0))")
                Link(destination: Self.fluiddURL) {
                    LabeledContent {
                        Image(systemName: "arrow.up.right").foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    } label: {
                        Text(context.text("Open Fluidd")).foregroundStyle(.tint)
                    }
                }
                .accessibilityHint(Text(context.text("Opens in Safari")))
            } header: {
                Text(context.text("About This Printer"))
            }

            DestructiveSection(context: context, title: "Forget This Printer", question: "Forget \(model.name)?",
                               message: "Thingforge forgets its address and key. Nothing on the printer changes.",
                               confirm: "Forget Printer")
        }
        .navigationTitle(context.text(model.name))
    }

    private var testFooter: String {
        switch model.testing {
        case .idle: "Checks that Thingforge can reach the printer and read its state."
        case .testing: "Reaching ender.local…"
        case .passed: "Connected. Klipper is ready."
        }
    }

    private func test() {
        model.testing = .testing
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            model.testing = .passed(ms: 38)
        }
    }
}

// MARK: - Pickers by kind

private struct PickersForm: View {
    let context: EntryContext
    @Binding var model: SettingsSample

    var body: some View {
        Form {
            Section {
                Picker(selection: $model.material) {
                    ForEach(["PLA", "PETG", "ASA", "TPU"], id: \.self) { Text(verbatim: $0).tag($0) }
                } label: {
                    TileLabel(context: context, title: "Material", systemImage: "circle.hexagongrid.fill", color: .purple)
                }
                .pickerStyle(.menu)
                Picker(context.text("Temperature"), selection: $model.celsius) {
                    Text(verbatim: "°C").tag(true)
                    Text(verbatim: "°F").tag(false)
                }
                .pickerStyle(.menu)
            } header: {
                Text(context.text("A Few Options: a Menu"))
            } footer: {
                Text(context.text("The menu grows from its row, and the row shows the choice."))
            }

            Section {
                Picker(selection: $model.surface) {
                    ForEach(SettingsSample.Surface.allCases) { Text(context.text($0.rawValue)).tag($0) }
                } label: {
                    Text(context.text("Bed surface"))
                }
                .pickerStyle(.inline)
            } header: {
                Text(context.text("Every Option in View: Inline"))
            }

            Section {
                NavigationLink(value: SettingsPage.slicer) {
                    LabeledContent(context.text("Slicer"), value: context.text(model.slicer.rawValue))
                }
                Picker(context.text("Infill pattern"), selection: $model.infill) {
                    ForEach(SettingsSample.Infill.allCases) { Text(context.text($0.rawValue)).tag($0) }
                }
                .pickerStyle(.navigationLink)
            } header: {
                Text(context.text("Options That Need Explaining: Pushed"))
            } footer: {
                Text(context.text("The pushed list explains each option in its footer."))
            }

            Section {
                Picker(context.text("Show"), selection: $model.show) {
                    ForEach(SettingsSample.Show.allCases) { Text(context.text($0.rawValue)).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            } header: {
                Text(context.text("Instant Switches: Segmented"))
            }
        }
        .navigationTitle(context.text("Pickers"))
    }
}

// MARK: - Explained toggles

private struct TogglesForm: View {
    let context: EntryContext
    @Binding var model: SettingsSample
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        Form {
            Section {
                Toggle(context.text("Level before each print"), isOn: $model.autoLevel)
            } footer: {
                Text(context.text("Probes the bed before the first layer. Adds about two minutes."))
            }

            Section {
                Toggle(isOn: $model.supports) {
                    Text(context.text("Supports"))
                    Text(context.text("Only where overhangs are steeper than 50°."))
                }
                Toggle(isOn: $model.brim.animation(motion.resolve(.forge()))) {
                    Text(context.text("Brim"))
                    Text(context.text("A flat skirt that holds tall, thin parts to the bed."))
                }
                if model.brim {
                    NumberEntry(Text(context.text("Width")), value: context.lengthBinding($model.brimWidth),
                                in: context.lengthRange(1...20), step: context.lengthStep(1), unit: context.unitLength,
                                fractionDigits: context.lengthDigits(0))
                    Picker(context.text("Where"), selection: $model.brimType) {
                        ForEach(SettingsSample.BrimType.allCases) { Text(context.text($0.rawValue)).tag($0) }
                    }
                    .pickerStyle(.menu)
                }
            } header: {
                Text(context.text("A Line Under the Label"))
            }

            Section {
                Toggle(isOn: $model.notifiesFinished) {
                    TileLabel(context: context, title: "Print finished", line: "Even with the app closed.",
                              systemImage: "bell.badge.fill", color: .red)
                }
                Toggle(isOn: $model.liveActivity) {
                    TileLabel(context: context, title: "Live Activity", line: "Progress on the Lock Screen.",
                              systemImage: "platter.filled.bottom.iphone", color: .green)
                }
            } header: {
                Text(context.text("With Icon Tiles"))
            }

            Section {
                Toggle(isOn: $model.cloudPrompts) {
                    Text(context.text("Send prompts to your AI provider"))
                    Text(context.text("With your own key, straight to the provider. Models and files never leave this iPhone."))
                }
            } header: {
                Text(context.text("Leaving the Device"))
            } footer: {
                Label(context.text(model.cloudPrompts ? "Describe uses your provider." : "Describe runs on this iPhone."),
                      systemImage: model.cloudPrompts ? "arrow.up.forward.circle" : "iphone")
                    .contentTransition(.symbolEffect(.replace))
            }
        }
        .navigationTitle(context.text("Toggles"))
    }
}

// MARK: - Numbers and units

private struct NumbersForm: View {
    let context: EntryContext
    @Binding var model: SettingsSample
    private var filament: Samples.Filament { Samples.filaments[0] }

    var body: some View {
        Form {
            Section {
                NumberEntry(Text(context.text("Nozzle")), value: context.temperatureBinding($model.nozzle),
                            in: context.temperatureRange(0...300), step: 5, unit: context.unitTemperature)
                NumberEntry(Text(context.text("Bed")), value: context.temperatureBinding($model.bed),
                            in: context.temperatureRange(0...120), step: 5, unit: context.unitTemperature)
            } header: {
                Text(context.text("Temperatures"))
            } footer: {
                Text(context.text("\(filament.name) \(filament.material) prints at \(context.temperature(200))–\(context.temperature(220))."))
            }

            Section {
                NumberEntry(Text(context.text("Layer height")), value: context.lengthBinding($model.layerHeight),
                            in: context.lengthRange(0.04...0.32), step: context.lengthStep(0.04), unit: context.unitLength,
                            fractionDigits: context.lengthDigits(2))
                NumberEntry(Text(context.text("First layer")), value: context.lengthBinding($model.firstLayer),
                            in: context.lengthRange(0.08...0.4), step: context.lengthStep(0.04), unit: context.unitLength,
                            fractionDigits: context.lengthDigits(2))
                LabeledContent(context.text("Nozzle diameter")) {
                    HStack(spacing: Tokens.Spacing.xxs) {
                        TextField(value: $model.nozzleDiameter, format: .number.precision(.fractionLength(1...2)),
                                  prompt: Text(verbatim: "0.4")) {
                            Text(context.text("Nozzle diameter"))
                        }
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .fixedSize()
                        Text(verbatim: "mm").foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text(context.text("Layers"))
            } footer: {
                Text(context.text("Lengths follow Settings › Units; the nozzle's size is always in millimeters, as printed on it."))
            }

            Section {
                Stepper(value: $model.copies, in: 1...16) {
                    LabeledContent(context.text("Copies"), value: context.number(Double(model.copies)))
                        .rollingNumber(Double(model.copies))
                }
                Stepper(value: $model.walls, in: 1...8) {
                    LabeledContent(context.text("Walls"), value: context.text(model.walls == 1 ? "1 wall" : "\(model.walls) walls"))
                        .rollingNumber(Double(model.walls))
                }
            } header: {
                Text(context.text("Steppers"))
            }

            Section {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    LabeledContent(context.text("Part fan"), value: model.fan.formatted(.percent.precision(.fractionLength(0))))
                        .monospacedDigit()
                    Slider(value: $model.fan, in: 0...1, step: 0.05) {
                        Text(context.text("Part fan"))
                    } minimumValueLabel: {
                        Image(systemName: "fan").accessibilityHidden(true)
                    } maximumValueLabel: {
                        Image(systemName: "fan.fill").accessibilityHidden(true)
                    }
                }
            } header: {
                Text(context.text("A Rough Amount: a Slider"))
            }
        }
        .navigationTitle(context.text("Numbers"))
    }
}

// MARK: - Pushed pages

private struct SettingsPageView: View {
    let page: SettingsPage
    let context: EntryContext
    @Binding var model: SettingsSample

    var body: some View {
        switch page {
        case .slicer:
            Form {
                Picker(selection: $model.slicer) {
                    ForEach(SettingsSample.Slicer.allCases) { slicer in
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(slicer.rawValue))
                            Text(context.text(slicer == .orca ? "Every setting, tested profiles for most printers."
                                                              : "Fast and simple, for single-material PLA prints."))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        .tag(slicer)
                    }
                } label: {
                    Text(context.text("Default slicer"))
                }
                .pickerStyle(.inline)
                Section {} footer: {
                    Text(context.text("Each plate can still choose its own slicer. Switching carries the common settings over."))
                }
            }
            .navigationTitle(context.text("Default Slicer"))
        case .connector:
            Form {
                Picker(selection: $model.connector) {
                    ForEach(SettingsSample.Connector.allCases) { Text(context.text($0.rawValue)).tag($0) }
                } label: {
                    Text(context.text("Connector"))
                }
                .pickerStyle(.inline)
                Section {} footer: {
                    Text(context.text("Moonraker for Klipper printers, OctoPrint for its own server, Export Only to save G-code and print it yourself."))
                }
            }
            .navigationTitle(context.text("Connector"))
        case .about:
            Form {
                Section {
                    LabeledContent(context.text("Version"), value: "1.0 (42)")
                    LabeledContent(context.text("Slicer"), value: "OrcaSlicer 2.5.3")
                    NavigationLink(context.text("Licenses"), value: SettingsPage.licenses)
                }
            }
            .navigationTitle(context.text("About"))
        case .licenses:
            List {
                LabeledContent("OrcaSlicer", value: "AGPL-3.0")
                LabeledContent("ForgeUI", value: "AGPL-3.0")
            }
            .navigationTitle(context.text("Licenses"))
        case .printers:
            List(context.printers) { printer in
                Label { Text(context.text(printer.name)) } icon: { IconTile(systemImage: printer.systemImage, color: printer.color, size: .small) }
            }
            .navigationTitle(context.text("Printers"))
        case .filament:
            List(context.filaments) { filament in
                LabeledContent {
                    Text(filament.remaining.formatted(.percent.precision(.fractionLength(0))))
                } label: {
                    Label { Text(context.text(filament.name)) } icon: { Image(systemName: "circle.fill").foregroundStyle(filament.color) }
                }
            }
            .navigationTitle(context.text("Filament"))
        }
    }
}
