// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import ForgeUI
import PrinterKit
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// The rebuilt frame around the tabs, one picture per core view for the overhaul's Phase 1
/// review (`docs/ui/screens.md`; forge#212): Settings' root (and at accessibility text),
/// Notifications, the welcome, What's New, the notification primer, Help Pages and Problem
/// Reports. Demo mode, problem reports and their defaults are the test's own, so nothing on the
/// simulator shows through. References are `Snapshots/overhaul-frame-*.png`.
@Suite("Overhaul frame snapshots", .serialized) @MainActor
struct OverhaulFrameSnapshotTests {
    private let defaults = UserDefaults(suiteName: "overhaul-frame-\(UUID().uuidString)")!

    private func snapshot(_ view: some View, _ layout: Snapshot.Layout, _ name: String,
                          until ready: @MainActor () -> Bool = { true }) async throws {
        let view = view
            .environment(\.timeZone, TimeZone(identifier: "UTC")!)
            .environment(\.locale, Locale(identifier: "en_US"))
        let image = try await AppSnapshot.render(view, in: layout, until: ready)
        try AppSnapshot.assert(image, named: "overhaul-frame-\(name)-\(layout.name)")
    }

    private func problemReports(samples: Bool) async -> ProblemReports {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("overhaul-problems-\(UUID().uuidString)")
        let model = ProblemReports(store: ReportStore(directory: folder), defaults: defaults)
        if samples {
            await ProblemReportSamples.add(to: model, at: Date(timeIntervalSince1970: 1_796_982_067))
        } else {
            await model.reload()
        }
        return model
    }

    // MARK: Settings

    @Test("Settings' root", arguments: [Snapshot.Layout.compact, .compactAX])
    func settings(_ layout: Snapshot.Layout) async throws {
        let library = PrinterLibrary(
            records: [PrinterRecord(name: "Workshop", connection: .init(connector: .moonraker, address: "http://192.0.2.10:7125")),
                      PrinterRecord(name: "Studio MK4", connection: .init(connector: .octoPrint, address: "octopi.local"),
                                    look: PrinterRecord.Look(color: "teal", symbol: "cube.fill", hero: "color"))])
        let view = AppSettingsView(library: library, sites: DiscoverSites.shared) {}
            .environment(PrinterStore())
            .environment(\.aiServices, AIServices())
            .environment(DemoMode(defaults: defaults, arguments: []))
            .environment(await problemReports(samples: false))
        try await snapshot(view, layout, "settings")
    }

    @Test("Notifications")
    func notifications() async throws {
        // A fixed answer in place of iOS's: not asked yet, so Allow Notifications shows. The
        // picture waits until the view has read it, never on iOS's timing.
        var asked = false
        let permission = NotificationPermission {
            asked = true
            return .notDetermined
        } request: {}
        try await snapshot(NavigationStack { SettingsNotificationsView(permission: permission) }, .compact, "notifications") {
            asked
        }
    }

    // MARK: First launch

    @Test("The welcome, finished, with Reduce Motion")
    func welcomeReducedMotion() async throws {
        let view = WelcomeScreenView()
            .environment(DemoMode(defaults: defaults, arguments: []))
            .motionPolicy(reduced: true)
        try await snapshot(view, .compact, "welcome-reduce-motion")
    }

    @Test("The welcome at accessibility text")
    func welcomeAX() async throws {
        let view = WelcomeScreenView()
            .environment(DemoMode(defaults: defaults, arguments: []))
            .motionPolicy(reduced: true)
        try await snapshot(view, .compactAX, "welcome")
    }

    @Test("What's New")
    func whatsNew() async throws {
        try await snapshot(WhatsNewView(version: "1.2"), .compact, "whats-new")
    }

    @Test("The notification primer")
    func primer() async throws {
        try await snapshot(NotificationPrimerView { _ in }, .compact, "notification-primer")
    }

    // MARK: Help and reports

    @Test("Help Pages")
    func helpPages() async throws {
        #expect(!HelpPage.all.isEmpty)
        try await snapshot(NavigationStack { HelpPagesView() }, .compact, "help-pages")
    }

    @Test("Problem Reports with two reports")
    func problemReportList() async throws {
        let model = await problemReports(samples: true)
        #expect(model.reports.count == 2)
        try await snapshot(NavigationStack { ProblemReportListView(model: model) }, .compact, "problem-reports")
    }
}
