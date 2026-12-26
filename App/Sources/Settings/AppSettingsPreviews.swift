// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import PrinterKit
import SwiftUI

// Settings and its pages at every layout class (D-25) and at an accessibility size, with
// made-up printers. Nothing leaves the preview; switches write the preview's own defaults.

private enum SettingsPreviewData {
    static let workshop = PrinterRecord(name: "Workshop", connection: .init(connector: .moonraker, address: "http://192.0.2.10:7125"))
    static let studio = PrinterRecord(name: "Studio MK4", connection: .init(connector: .octoPrint, address: "octopi.local"),
                                      look: PrinterRecord.Look(color: "teal", symbol: "cube.fill", hero: "color"))
}

private struct SettingsPreview<Content: View>: View {
    let layout: WorkspaceLayout
    @ViewBuilder var content: Content
    @State private var store = PrinterStore()
    @State private var ai = AIServices()

    var body: some View {
        content
            .environment(store)
            .environment(\.aiServices, ai)
            .environment(ProblemReports.shared)
            .environment(DemoMode.shared)
            .environment(\.workspaceLayout, layout)
            .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
    }
}

private struct AppSettingsPreview: View {
    let layout: WorkspaceLayout
    @State private var library = PrinterLibrary(records: [SettingsPreviewData.workshop, SettingsPreviewData.studio],
                                                selectedID: SettingsPreviewData.workshop.id)

    init(_ layout: WorkspaceLayout) { self.layout = layout }

    var body: some View {
        SettingsPreview(layout: layout) {
            AppSettingsView(library: library, sites: DiscoverSites.shared) {}
        }
    }
}

private struct PagePreview<Page: View>: View {
    let layout: WorkspaceLayout
    @ViewBuilder var page: Page

    init(_ layout: WorkspaceLayout, @ViewBuilder page: () -> Page) {
        self.layout = layout
        self.page = page()
    }

    var body: some View {
        SettingsPreview(layout: layout) { NavigationStack { page } }
    }
}

private struct LicensePreview: View {
    let layout: WorkspaceLayout

    init(_ layout: WorkspaceLayout) { self.layout = layout }

    var body: some View {
        PagePreview(layout) { ForEach(LicenseCatalog.sampleData.notices(in: .fonts).prefix(1)) { SettingsLicenseTextView(notice: $0) } }
    }
}

#Preview("Settings · compact") { AppSettingsPreview(.compact) }
#Preview("Settings · expanded") { AppSettingsPreview(.expanded) }
#Preview("Settings · compact · AX5") { AppSettingsPreview(.compact).dynamicTypeSize(.accessibility5) }
#Preview("Notifications · compact") { PagePreview(.compact) { SettingsNotificationsView() } }
#Preview("Notifications · expanded") { PagePreview(.expanded) { SettingsNotificationsView() } }
#Preview("Notifications · AX5") { PagePreview(.compact) { SettingsNotificationsView() }.dynamicTypeSize(.accessibility5) }
#Preview("AI · compact") { PagePreview(.compact) { SettingsAIView(ai: AIServices()) } }
#Preview("AI · AX5") { PagePreview(.compact) { SettingsAIView(ai: AIServices()) }.dynamicTypeSize(.accessibility5) }
#Preview("AI Advanced · compact") { PagePreview(.compact) { SettingsAIAdvancedView(ai: AIServices()) } }
#Preview("Sources · compact") { PagePreview(.compact) { SettingsDiscoverSourcesView(sites: DiscoverSites.shared) } }
#Preview("Sources · AX5") {
    PagePreview(.compact) { SettingsDiscoverSourcesView(sites: DiscoverSites.shared) }.dynamicTypeSize(.accessibility5)
}
#Preview("Hidden · compact") { PagePreview(.compact) { SettingsHiddenView(sites: DiscoverSites.shared) } }
#Preview("Licenses · compact") { PagePreview(.compact) { SettingsLicensesView(licenses: LicensesModel(catalog: .sampleData)) } }
#Preview("Licenses · expanded") { PagePreview(.expanded) { SettingsLicensesView(licenses: LicensesModel(catalog: .sampleData)) } }
#Preview("Licenses · AX5") {
    PagePreview(.compact) { SettingsLicensesView(licenses: LicensesModel(catalog: .sampleData)) }.dynamicTypeSize(.accessibility5)
}
#Preview("Licenses, a package missing · compact") {
    PagePreview(.compact) { SettingsLicensesView(licenses: LicensesModel(catalog: .sampleDataWithAFailure)) }
}
#Preview("Rust Libraries · compact") {
    PagePreview(.compact) { SettingsLicenseGroupView(group: .rustLibraries, licenses: LicensesModel(catalog: .sampleData)) }
}
#Preview("Rust Libraries · AX5") {
    PagePreview(.compact) { SettingsLicenseGroupView(group: .rustLibraries, licenses: LicensesModel(catalog: .sampleData)) }
        .dynamicTypeSize(.accessibility5)
}
#Preview("Licenses, a package missing, search · compact") {
    PagePreview(.compact) { SettingsLicensesView(licenses: LicensesModel(catalog: .sampleDataWithAFailure), query: "sample") }
}
#Preview("License · compact") { LicensePreview(.compact) }
#Preview("License · compact height", traits: .landscapeLeft) { LicensePreview(.compact) }
#Preview("License · medium") { LicensePreview(.medium) }
#Preview("License · expanded") { LicensePreview(.expanded) }
#Preview("License · large") { LicensePreview(.large) }
#Preview("License · AX5") { LicensePreview(.compact).dynamicTypeSize(.accessibility5) }
#Preview("Animation Speed · compact") { PagePreview(.compact) { SettingsAnimationSpeedView() } }
#endif
