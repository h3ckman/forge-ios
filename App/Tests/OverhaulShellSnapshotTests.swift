// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// The rebuilt shell for the overhaul's P2.4 review (`docs/ui/screens.md`, "The shell" and
/// "Demo mode"; forge-ios#375): demo mode's Demo capsule and Exit in the tab bar's accessory,
/// beside the simulated printer's print, on Discover. Demo mode is the test's own, turned on
/// in its own defaults; the simulated printer starts its sample print as the picture is taken,
/// so the print reads the same every run; Discover shows Thingforge's bundled content without
/// pictures, so nothing loads over the network. References are
/// `Snapshots/overhaul-shell-*.png`.
@Suite("Overhaul shell snapshots", .serialized) @MainActor
struct OverhaulShellSnapshotTests {
    private let defaults = UserDefaults(suiteName: "overhaul-shell-\(UUID().uuidString)")!

    private func snapshot(_ view: some View, _ layout: Snapshot.Layout, _ name: String, frames: Int = 30) async throws {
        var drawn = 0
        let view = view
            .environment(\.locale, Locale(identifier: "en_US"))
            .environment(\.timeZone, TimeZone(identifier: "UTC")!)
        let image = try await AppSnapshot.render(view, in: layout) {
            drawn += 1
            return drawn > frames
        }
        try AppSnapshot.assert(image, named: "overhaul-shell-\(name)-\(layout.name)")
    }

    @Test("The Demo accessory beside the print", arguments: [Snapshot.Layout.compact, .compactAX, .compactDark])
    func demoAccessory(_ layout: Snapshot.Layout) async throws {
        defer { AppRouter.shared.tab = .discover }
        // On in its own defaults before it's made, so turning it on writes nothing to the app's
        // printers or folders.
        defaults.set(true, forKey: DemoMode.enabledKey)
        let demo = DemoMode(defaults: defaults, arguments: [])
        #expect(demo.isOn && !demo.fromLaunchArgument)

        // Attached as the demo's own printer, so `RootView`'s `connect(to:)` keeps this connection.
        let record = DemoMode.printerRecord
        let store = PrinterStore()
        // The demo printer on the fixed clock, so the print's progress doesn't move between runs.
        store.clock = { OverhaulPrinterSnapshotTests.now }
        store.attach(DemoPrinter(clock: { OverhaulPrinterSnapshotTests.now }), address: "", as: record)
        for _ in 0..<100 where !store.hasJob { try await Task.sleep(for: .milliseconds(20)) }
        try #require(store.hasJob)

        let discover = DiscoverModel(savedFile: nil, projects: { [] })
        discover.loadsImages = false
        let plates = FileManager.default.temporaryDirectory.appendingPathComponent("overhaul-shell-plates-\(UUID().uuidString)")
        let stores = AppStores(keptPlates: KeptPlates(folder: plates), discover: discover, sites: .shared, sourcesRequest: .shared,
                               projects: .shared, printers: PrinterLibrary(records: [record], selectedID: record.id),
                               demo: demo)
        AppRouter.shared.tab = .discover
        let view = RootView(stores: stores, folders: [SidebarFolder(id: SidebarFolder.appFolderID, name: "Thingforge", isSaveLocation: true)],
                            showsWelcome: false)
            .environment(store)
            .environment(demo)
            .appStores()
        try await snapshot(view, layout, "demo-accessory")
    }
}
