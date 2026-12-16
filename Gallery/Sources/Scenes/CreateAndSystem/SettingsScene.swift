// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension CreateAndSystemScenes {
    static let settings = GalleryEntry(
        id: "scene.settings", name: "Settings",
        summary: "Thingforge's settings: icon tiles, explained toggles, every kind of picker, steppers, numbers with units, and About.",
        group: .formsAndInput, layer: .scene, status: .needsReview,
        rules: [8, 10, 20, 21, 25, 26, 30, 35, 36, 43, 44],
        builtFrom: ["Settings Form", "IconTileRow", "IconTile", "NumberEntry", "PrinterStateBadge", "LivePrint", "Form", "Toggle",
                    "Picker(.menu, .inline, .navigationLink, .segmented)", "Stepper", "NavigationLink", "Link",
                    ".confirmationDialog", "Button(role: .destructive)", ".sheet(isPresented:)", "Button(role: .close)"],
        usedIn: ["Settings"],
        whenToUse: "To see the settings form as Thingforge's own settings: one idea per section, every toggle explained, each picker the kind its options need, numbers in the units chosen a few rows up, the destructive actions alone near the end, and About last. The Settings button on each tab root opens it as a sheet, and its X, trailing beside the large title, closes it.",
        whenNotToUse: "Not for a printer's own settings or a slice's: those open from their own pages. Settings opens as a sheet from a toolbar button, never a tab (rule 4).",
        motion: "iOS's own: toggles slide, menus grow from their rows, pushed lists slide in, numbers roll. The printers row's progress rolls as the print runs; with Reduce Motion it holds still.",
        snippet: """
        .sheet(isPresented: $showsSettings) { SettingsScene() }   // from each tab root's Settings button
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { dismiss() } } }
        Form {
            NavigationLink(value: Page.printers) {
                IconTileRow(Text("Printers"), subtitle: Text("Ender 3 Pro · Printing · 47%"), value: Text("5"),
                            systemImage: "printer.fill", color: .blue)
            }
            Toggle(isOn: $finished) { Label { Text("Print finished"); Text("…") } icon: { IconTile(…, size: .small) } }
            NumberEntry(Text("Preheat nozzle"), value: $nozzle, in: 0...300, step: 5, unit: "°C")
        }
        """,
        stage: .screen, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SettingsScene(context: context)
    }
}

/// The values the scene's settings change, kept while pages push and pop.
private struct SceneSettings {
    enum Appearance: String, CaseIterable, Identifiable { case device = "Match Device", light = "Light", dark = "Dark"; var id: String { rawValue } }
    enum Slicer: String, CaseIterable, Identifiable { case orca = "OrcaSlicer", native = "Native (Beta)"; var id: String { rawValue } }
    enum Refresh: String, CaseIterable, Identifiable { case saver = "Saver", standard = "Standard", smooth = "Smooth"; var id: String { rawValue } }

    var finished = true
    var heated = false
    var liveActivity = true
    var diagnostics = false
    var celsius = true
    var millimeters = true
    var appearance = Appearance.device
    var slicer = Slicer.orca
    var material = "PLA"
    var nozzle = 215.0
    var bed = 60.0
    var historyDays = 90
    var refresh = Refresh.standard
    var cacheMegabytes = 214
}

private enum SettingsPage: Hashable {
    case printers, slicer, about
}

/// Thingforge's Settings, the sheet's own view: the shell presents it from a tab root's Settings
/// button (rule 8), and its X, trailing beside the large title, dismisses it (rule 16).
struct SettingsScene: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss
    @State private var settings = SceneSettings()
    @State private var path: [SettingsPage] = []

    var body: some View {
        NavigationStack(path: $path) {
            livePrint { print in
                SettingsForm(context: context, settings: $settings, print: print)
            }
            .navigationTitle(Text(context.text("Settings")))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier(context.id("close"))
                }
            }
            .navigationDestination(for: SettingsPage.self) { page in
                switch page {
                case .printers: livePrint { print in PrintersPage(context: context, print: print) }
                case .slicer: SlicerPage(context: context, slicer: $settings.slicer)
                case .about: AboutPage(context: context)
                }
            }
        }
        .onAppear {
            settings.celsius = context.conditions.temperature == .celsius
            settings.millimeters = context.conditions.length == .millimeters
        }
        .accessibilityIdentifier(context.id("form"))
    }
}

// MARK: - The form

private struct SettingsForm: View {
    let context: EntryContext
    @Binding var settings: SceneSettings
    let print: LivePrint

    var body: some View {
        Form {
            places
            notifications
            units
            appearance
            printing
            privacy
            destructive
            Section {
                NavigationLink(value: SettingsPage.about) {
                    IconTileRow(Text(context.text("About Thingforge")), value: Text(verbatim: "1.0 (42)"),
                                systemImage: "info.circle.fill", color: .gray)
                }
            }
        }
    }

    /// Where things come from: the printers (with the one printing, live) and the spools.
    private var places: some View {
        Section {
            NavigationLink(value: SettingsPage.printers) {
                IconTileRow(Text(context.text("Printers")), subtitle: printingLine,
                            value: Text(context.number(Double(context.printers.count))),
                            systemImage: "printer.fill", color: .blue)
            }
            IconTileRow(Text(context.text("Filament")), value: Text(context.text("\(context.filaments.count) spools")),
                        systemImage: "circle.circle.fill", color: .orange)
            // A segmented picker in a form draws no label of its own, so the row names it above.
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                tileLabel("Camera refresh", systemImage: "web.camera.fill", color: .teal)
                Picker(selection: $settings.refresh) {
                    ForEach(SceneSettings.Refresh.allCases) { Text(context.text($0.rawValue)).tag($0) }
                } label: {
                    Text(context.text("Camera refresh"))
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        } footer: {
            Text(context.text("Saver refreshes a printer's camera every few seconds; Smooth streams it live and uses more battery."))
        }
    }

    private var printingLine: Text {
        let printer = Samples.printers[0]
        if context.isOffline { return Text(context.text("Not connected")) }
        let state = print.isDone ? context.text("Finished") : context.text("Printing")
        let percent = print.progress.formatted(.percent.precision(.fractionLength(0)))
        return Text(context.text("\(printer.name) · \(state) · \(percent)"))
    }

    private var notifications: some View {
        Section {
            Toggle(isOn: $settings.finished) {
                tileLabel("Print finished", line: "When a print finishes or fails, even with the app closed.",
                          systemImage: "bell.badge.fill", color: .red)
            }
            Toggle(isOn: $settings.heated) {
                tileLabel("Ready to print", line: "When the nozzle and bed reach their temperatures.",
                          systemImage: "flame.fill", color: Color(Tokens.Color.Printer.heating))
            }
            Toggle(isOn: $settings.liveActivity) {
                tileLabel("Live Activity", line: "A print's progress on the Lock Screen and in the Dynamic Island.",
                          systemImage: "platter.filled.bottom.iphone", color: .green)
            }
        } header: {
            Text(context.text("Notifications"))
        }
    }

    private var units: some View {
        Section {
            Picker(selection: $settings.celsius) {
                Text(verbatim: "°C").tag(true)
                Text(verbatim: "°F").tag(false)
            } label: {
                tileLabel("Temperature", systemImage: "thermometer.medium", color: .red)
            }
            .pickerStyle(.menu)
            Picker(selection: $settings.millimeters) {
                Text(context.text("Millimeters")).tag(true)
                Text(context.text("Inches")).tag(false)
            } label: {
                tileLabel("Length", systemImage: "ruler.fill", color: .indigo)
            }
            .pickerStyle(.menu)
        } header: {
            Text(context.text("Units"))
        }
    }

    private var appearance: some View {
        Section {
            Picker(selection: $settings.appearance) {
                ForEach(SceneSettings.Appearance.allCases) { Text(context.text($0.rawValue)).tag($0) }
            } label: {
                Text(context.text("Appearance"))
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } header: {
            Text(context.text("Appearance"))
        }
    }

    private var printing: some View {
        Section {
            NavigationLink(value: SettingsPage.slicer) {
                IconTileRow(Text(context.text("Default slicer")), value: Text(context.text(settings.slicer.rawValue)),
                            systemImage: "square.stack.3d.up.fill", color: .teal)
            }
            Picker(selection: $settings.material) {
                ForEach(["PLA", "PETG", "ASA", "TPU"], id: \.self) { Text(verbatim: $0).tag($0) }
            } label: {
                tileLabel("Default material", systemImage: "circle.hexagongrid.fill", color: .purple)
            }
            .pickerStyle(.navigationLink)
            NumberEntry(Text(context.text("Preheat nozzle")), value: temperature($settings.nozzle),
                        in: temperatureRange(0...300), step: 5, unit: temperatureUnit)
            NumberEntry(Text(context.text("Preheat bed")), value: temperature($settings.bed),
                        in: temperatureRange(0...120), step: 5, unit: temperatureUnit)
            Stepper(value: $settings.historyDays, in: 7...365, step: 7) {
                LabeledContent(context.text("Keep history"), value: context.text("\(settings.historyDays) days"))
                    .contentTransition(.numericText(value: Double(settings.historyDays)))
            }
        } header: {
            Text(context.text("Printing"))
        } footer: {
            Text(context.text("Preheat warms the printer before you choose a file, in the unit chosen above. A print's own G-code sets its temperatures."))
        }
    }

    private var privacy: some View {
        Section {
            Toggle(isOn: $settings.diagnostics) {
                tileLabel("Share diagnostics", systemImage: "hand.raised.fill", color: .blue)
            }
        } footer: {
            Text(context.text("Sends crash reports with nothing about your models, prints or printers. Everything else stays on this iPhone."))
        }
    }

    private var destructive: some View {
        Section {
            ConfirmedButton(context: context, title: "Clear Thumbnail Cache", question: "Clear the thumbnail cache?",
                            message: "Thumbnails are drawn again as you browse. Your models and prints stay.",
                            confirm: "Clear Cache", id: "clear-cache") {
                settings.cacheMegabytes = 0
            }
            ConfirmedButton(context: context, title: "Reset All Settings", question: "Reset all settings?",
                            message: "Your printers, projects and history stay. Only these settings go back to how they started.",
                            confirm: "Reset Settings", id: "reset") {
                let cache = settings.cacheMegabytes
                settings = SceneSettings()
                settings.cacheMegabytes = cache
            }
        } footer: {
            Text(context.text("The thumbnail cache uses \(context.number(Double(settings.cacheMegabytes))) MB."))
                .contentTransition(.numericText())
        }
    }

    // MARK: Pieces

    /// A row's label with its full-color tile (rule 36), and the line that explains it (rule 25).
    private func tileLabel(_ title: String, line: String? = nil, systemImage: String, color: Color) -> some View {
        Label {
            Text(context.text(title))
            if let line { Text(context.text(line)) }
        } icon: {
            IconTile(systemImage: systemImage, color: color, size: .small)
        }
    }

    private var temperatureUnit: String { settings.celsius ? "°C" : "°F" }

    /// A Celsius value in the unit chosen in Units.
    private func temperature(_ celsius: Binding<Double>) -> Binding<Double> {
        let fahrenheit = !settings.celsius
        return Binding(get: { fahrenheit ? (celsius.wrappedValue * 9 / 5 + 32).rounded() : celsius.wrappedValue },
                       set: { celsius.wrappedValue = fahrenheit ? ($0 - 32) * 5 / 9 : $0 })
    }

    private func temperatureRange(_ range: ClosedRange<Double>) -> ClosedRange<Double> {
        guard !settings.celsius else { return range }
        return (range.lowerBound * 9 / 5 + 32).rounded()...(range.upperBound * 9 / 5 + 32).rounded()
    }
}

/// A destructive button that asks first, in a dialog anchored to it (rule 21).
private struct ConfirmedButton: View {
    let context: EntryContext
    let title: String
    let question: String
    let message: String
    let confirm: String
    let id: String
    let action: () -> Void
    @State private var asks = false

    var body: some View {
        Button(role: .destructive) { asks = true } label: {
            Text(context.text(title)).frame(maxWidth: .infinity)
        }
        .confirmationDialog(Text(context.text(question)), isPresented: $asks, titleVisibility: .visible) {
            Button(context.text(confirm), role: .destructive, action: action)
        } message: {
            Text(context.text(message))
        }
        .accessibilityIdentifier(context.id(id))
    }
}

// MARK: - Pushed pages

/// The printers, each with its state; the one printing shows its progress live.
private struct PrintersPage: View {
    let context: EntryContext
    let print: LivePrint

    var body: some View {
        Form {
            Section {
                ForEach(context.printers) { printer in
                    HStack(spacing: Tokens.Spacing.m) {
                        IconTile(systemImage: printer.systemImage, color: Samples.touch(for: printer).color.color)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(printer.name)).textRole(.header).font(.headline)
                            badge(printer)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Section {
                Button(context.text("Add Printer"), systemImage: "plus") {}
            }
        }
        .navigationTitle(Text(context.text("Printers")))
    }

    private func badge(_ printer: Samples.Printer) -> some View {
        Group {
            if printer.id == Samples.printers[0].id, !context.isOffline {
                PrinterStateBadge(print.isDone ? .done : .printing,
                                  detail: Text(print.progress, format: .percent.precision(.fractionLength(0))))
            } else {
                PrinterStateBadge(printer.badgeState, detail: Text(verbatim: printer.connector))
            }
        }
    }
}

/// Options that need explaining: a pushed list with a footer (rule 20).
private struct SlicerPage: View {
    let context: EntryContext
    @Binding var slicer: SceneSettings.Slicer

    var body: some View {
        Form {
            Section {
                Picker(selection: $slicer) {
                    ForEach(SceneSettings.Slicer.allCases) { Text(context.text($0.rawValue)).tag($0) }
                } label: {
                    Text(context.text("Default slicer"))
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } footer: {
                Text(context.text("OrcaSlicer slices on this iPhone with its full settings. Native is faster and simpler, and still in Beta: some settings aren't there yet. Each plate can pick its own."))
            }
        }
        .navigationTitle(Text(context.text("Default Slicer")))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The version, what slices, and the source code, which leaves the app (↗, rule 10).
private struct AboutPage: View {
    let context: EntryContext

    var body: some View {
        Form {
            Section {
                LabeledContent(context.text("Version"), value: "1.0 (42)")
                LabeledContent(context.text("Slicing engine"), value: context.text("OrcaSlicer, through SlicerKit"))
            }
            Section {
                Link(destination: URL(string: "https://github.com/h3ckman/forge-ios")!) {
                    HStack {
                        Text(context.text("Source Code"))
                        Spacer(minLength: Tokens.Spacing.s)
                        Image(systemName: "arrow.up.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                }
            } footer: {
                Text(context.text("Thingforge is free software under the AGPL. Its code is public."))
            }
        }
        .navigationTitle(Text(context.text("About Thingforge")))
        .navigationBarTitleDisplayMode(.inline)
    }
}
