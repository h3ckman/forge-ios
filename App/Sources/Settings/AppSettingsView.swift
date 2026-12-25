// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Settings, the sheet every tab's Settings button opens (forge D-25), after the Gallery's
/// Settings scene: a large title with the X beside it (UI-16), one idea per section, each row
/// with its tile and each switch explained (UI-25), and About last. Its pages push by value.
struct AppSettingsView: View {
    let library: PrinterLibrary
    let sites: DiscoverSites
    /// Closes Settings and shows the welcome from the root, so it's never a sheet over this one (UI-15).
    let showWelcome: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(PrinterStore.self) private var store
    @Environment(\.aiServices) private var ai
    @Environment(DemoMode.self) private var demo
    @Environment(ProblemReports.self) private var problems
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(Preferences.temperatureKey) private var temperature = TemperatureChoice.automatic
    @AppStorage(Preferences.lengthKey) private var length = LengthChoice.automatic
    @AppStorage(Preferences.appearanceKey) private var appearance = AppearanceChoice.system
    @AppStorage(Preferences.defaultMaterialKey) private var material: String?
    @State private var path: [SettingsRoute]
    @State private var licenses = LicensesModel()

    /// - Parameter startingRoute: the page Settings opens at, as a `forge://settings/<page>` link
    ///   asks; its root when nil.
    init(library: PrinterLibrary, sites: DiscoverSites, startingRoute: SettingsRoute? = nil, showWelcome: @escaping () -> Void) {
        self.library = library
        self.sites = sites
        self.showWelcome = showWelcome
        _path = State(initialValue: startingRoute.map { [$0] } ?? [])
    }

    var body: some View {
        @Bindable var demo = demo
        NavigationStack(path: $path) {
            Form {
                places
                units
                appearanceSection
                printingDefaults
                SettingsCreateSection()
                if let ai { aiSection(ai) }
                discover
                SettingsHelpSection(showWelcome: showWelcome)
                Section {
                    Toggle(isOn: $demo.isOn) {
                        SettingsTileLabel("Demo Mode", systemImage: "play.rectangle.fill", color: .green)
                    }
                    .accessibilityIdentifier("settings.demo")
                } footer: {
                    Text("Sample projects and a simulated printer, to try Thingforge without a printer. Your own printers and projects come back when you turn it off.")
                }
                SettingsDeveloperSection()
                about
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier("settings.close")
                }
            }
            .navigationDestination(for: SettingsRoute.self) { route in
                destination(route)
            }
        }
    }

    // MARK: Sections

    /// Where prints go and what they tell: the printers, with the selected one's live line, and notifications.
    private var places: some View {
        Section {
            NavigationLink(value: SettingsRoute.printers) {
                tileRow(Text("Printers"), subtitle: printersLine.map { Text($0) },
                        value: Text(library.records.count, format: .number), systemImage: "printer.fill", color: .blue)
            }
            .accessibilityIdentifier("settings.printers")
            NavigationLink(value: SettingsRoute.notifications) {
                tileRow(Text("Notifications"), systemImage: "bell.badge.fill", color: .red)
            }
            .accessibilityIdentifier("settings.notifications")
        }
    }

    /// A row that opens a page: the kit's `IconTileRow`, with its value at the trailing edge. At
    /// the accessibility sizes the value moves under the title, where Settings puts it, unless the
    /// row already has a line there; then the line stays and the value, a count, is left out.
    @ViewBuilder
    private func tileRow(_ title: Text, subtitle: Text? = nil, value: Text? = nil, systemImage: String,
                         color: Color) -> some View {
        if typeSize.isAccessibilitySize {
            SettingsTileLabel(title: title, line: subtitle ?? value, systemImage: systemImage, color: color)
        } else {
            IconTileRow(title, subtitle: subtitle, value: value, systemImage: systemImage, color: color)
        }
    }

    /// "Ender · Printing · 47%" for the printer the Printer tab is connected to; its name otherwise.
    private var printersLine: String? {
        guard let selected = library.selected else { return nil }
        guard store.currentTarget?.id == selected.id else { return selected.name }
        return "\(selected.name) · \(PrinterDashboardStatus(store: store, printerName: selected.name).statusLine)"
    }

    private var units: some View {
        Section {
            Picker(selection: $temperature) {
                Text("Automatic").tag(TemperatureChoice.automatic)
                Text(verbatim: "°C").tag(TemperatureChoice.celsius)
                Text(verbatim: "°F").tag(TemperatureChoice.fahrenheit)
            } label: {
                SettingsTileLabel("Temperature", systemImage: "thermometer.medium", color: .red)
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("settings.temperature")
            Picker(selection: $length) {
                ForEach(LengthChoice.allCases) { Text($0.title).tag($0) }
            } label: {
                SettingsTileLabel("Length", systemImage: "ruler.fill", color: .indigo)
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("settings.length")
        } header: {
            Text("Units")
        } footer: {
            Text("Printers always work in °C and models in millimeters; this changes only what you see.")
        }
    }

    private var appearanceSection: some View {
        Section {
            Picker(selection: $appearance.animation()) {
                ForEach(AppearanceChoice.allCases) { Text($0.title).tag($0) }
            } label: {
                Text("Appearance")
            }
            .pickerStyle(.inline)
            .labelsHidden()
            .accessibilityIdentifier("settings.appearance")
        } header: {
            Text("Appearance")
        } footer: {
            Text("The camera and the 3D views stay dark.")
        }
    }

    private var printingDefaults: some View {
        Section {
            Picker(selection: $material) {
                Text("Printer's Loaded Material").tag(String?.none)
                ForEach(DefaultMaterial.choices, id: \.self) { Text(verbatim: $0).tag(Optional($0)) }
            } label: {
                SettingsTileLabel("Default Material", systemImage: "circle.hexagongrid.fill", color: .purple)
            }
            .pickerStyle(.navigationLink)
            .accessibilityIdentifier("settings.default-material")
        } header: {
            Text("Printing Defaults")
        } footer: {
            Text("New plates start with this material. A plate can still pick its own, and Printer's Loaded Material follows what the printer's settings say is loaded.")
        }
    }

    private func aiSection(_ ai: AIServices) -> some View {
        Section {
            NavigationLink(value: SettingsRoute.ai) {
                tileRow(Text("AI"), value: Text(ai.choice.title), systemImage: "sparkles", color: .purple)
            }
            .accessibilityIdentifier("settings.ai")
        } footer: {
            Text("On device by default: Apple's model or Thingforge's own. Your own Claude account is opt-in.")
        }
    }

    private var discover: some View {
        Section {
            NavigationLink(value: SettingsRoute.discoverSources) {
                tileRow(Text("Sources"), value: Text(sources), systemImage: "globe", color: .teal)
            }
            .accessibilityIdentifier("settings.sources")
            NavigationLink(value: SettingsRoute.hidden) {
                tileRow(Text("Hidden"), value: Text(sites.hidden.items.count + sites.hidden.creators.count, format: .number),
                        systemImage: "eye.slash.fill", color: .gray)
            }
            .accessibilityIdentifier("settings.hidden")
        } header: {
            Text("Discover")
        } footer: {
            Text("Other sites join Discover and Search when you sign in to them. Thingforge talks to each site directly with your account.")
        }
    }

    private var sources: String {
        sites.on.isEmpty ? String(localized: "Thingforge") : String(localized: "\(sites.on.count + 1) on")
    }

    private var about: some View {
        Section {
            LabeledContent("Version", value: version)
            Link(destination: BuildSource.current.url) {
                LabeledContent {
                    Image(systemName: "arrow.up.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                } label: {
                    Text("Source Code")
                    Text(verbatim: "AGPL-3.0 · \(BuildSource.current.version)")
                }
            }
            .accessibilityIdentifier("settings.source-code")
            NavigationLink(value: SettingsRoute.licenses) {
                Text("Licenses")
            }
            .accessibilityIdentifier("settings.licenses")
        } header: {
            Text("About")
        }
    }

    /// "1.0 (42)": the version and the build, as About in Apple's apps shows them.
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "–"
        guard let build = info?["CFBundleVersion"] as? String else { return short }
        return "\(short) (\(build))"
    }

    // MARK: Pages

    @ViewBuilder private func destination(_ route: SettingsRoute) -> some View {
        switch route {
        case .printers: PrintersView(library: library)
        case .notifications: SettingsNotificationsView()
        case .ai:
            if let ai { SettingsAIView(ai: ai) }
        case .aiAdvanced:
            if let ai { SettingsAIAdvancedView(ai: ai) }
        case .discoverSources: SettingsDiscoverSourcesView(sites: sites)
        case .hidden: SettingsHiddenView(sites: sites)
        case .helpPages: HelpPagesView()
        case .helpPage(let page): HelpArticleView(page)
        case .problemReports: ProblemReportListView(model: problems)
        case .problemReport(let id): ProblemReportRouteView(model: problems, groupID: id)
        case .performance:
            if let metrics = problems.metrics.first { PerformanceSummaryView(metrics: metrics) }
        case .licenses: SettingsLicensesView(licenses: licenses)
        case .licenseGroup(let group): SettingsLicenseGroupView(group: group, licenses: licenses)
        case .license(let id):
            if let notice = licenses.catalog?.notice(id) { SettingsLicenseTextView(notice: notice) }
        #if DEBUG
        case .recordFrames: FrameRecorderView()
        case .animationSpeed: SettingsAnimationSpeedView()
        #endif
        }
    }
}
