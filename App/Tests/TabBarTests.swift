// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ForgeUI
import PrinterKit
@testable import Forge

/// The tab bar (mockups round 3, Flow 1): when the current-print bar shows, what it says, and
/// how screens hide it.
@MainActor @Suite struct PrintBarTests {
    @Test func showsOnlyWhilePrintingAndNotOnPrinter() {
        #expect(PrintBarVisibility.isShown(hasJob: true, tab: .discover, hiddenByScreen: false))
        #expect(PrintBarVisibility.isShown(hasJob: true, tab: .library(.prints), hiddenByScreen: false))
        #expect(!PrintBarVisibility.isShown(hasJob: false, tab: .discover, hiddenByScreen: false))
        #expect(!PrintBarVisibility.isShown(hasJob: true, tab: .printer, hiddenByScreen: false))
        #expect(!PrintBarVisibility.isShown(hasJob: true, tab: .savedPrinter(UUID()), hiddenByScreen: false))
        #expect(!PrintBarVisibility.isShown(hasJob: true, tab: .create, hiddenByScreen: true))
    }

    @Test func screensHideItUntilTheyGo() {
        let requests = PrintBarRequests()
        let camera = UUID(), other = UUID()
        requests.hide(camera)
        requests.hide(other)
        requests.release(camera)
        #expect(requests.isHidden)
        requests.release(other)
        #expect(!requests.isHidden)
    }

    @Test func theDemoPrinterPrintingShowsTheBarAndIdleHidesIt() async throws {
        let store = PrinterStore()
        let demo = DemoPrinter()
        store.attach(demo, address: "")
        for _ in 0..<100 where !store.hasJob { try await Task.sleep(for: .milliseconds(20)) }
        #expect(PrintBarVisibility.isShown(hasJob: store.hasJob, tab: .discover, hiddenByScreen: false))
        #expect(PrintAccessoryText.file(store.snapshot) == "Twisted Vase")

        try await demo.cancelPrint()
        for _ in 0..<100 where store.hasJob { try await Task.sleep(for: .milliseconds(20)) }
        #expect(!PrintBarVisibility.isShown(hasJob: store.hasJob, tab: .discover, hiddenByScreen: false))
        await store.disconnect()
    }

    @Test func detailSaysProgressAndTimeLeft() {
        let printing = PrintAccessoryText.detail(progress: 0.42, timeLeft: 3 * 3600 + 12 * 60, paused: false)
        #expect(printing.contains("42"))
        #expect(printing.contains("3"))
        let paused = PrintAccessoryText.detail(progress: 0.42, timeLeft: 600, paused: true)
        #expect(paused.hasPrefix("Paused"))
    }

    @Test func fileDropsFolderAndExtension() {
        var snapshot = PrinterSnapshot()
        snapshot.job = PrintJob(state: .printing, file: "parts/Desk Gear.gcode")
        #expect(PrintAccessoryText.file(snapshot) == "Desk Gear")
    }
}

/// The whole tab bar at every layout class (forge D-25): on Printer (no print bar), on Discover
/// with the demo printer printing, and Library on iPad with the sidebar. The demo printer only;
/// nothing leaves the device. References are `Snapshots/tab-bar-*.png`.
@Suite("Tab bar snapshots", .serialized) @MainActor
struct TabBarSnapshotTests {
    typealias Case = PrinterSetupSnapshotTests.Case

    private func root(on tab: RootView.Section, _ c: Case) async throws -> some View {
        let library = PrinterLibrary(records: [DemoMode.printerRecord], selectedID: DemoMode.printerID)
        let store = PrinterStore()
        store.attach(DemoPrinter(), address: "")
        for _ in 0..<100 where !store.hasJob { try await Task.sleep(for: .milliseconds(20)) }
        AppRouter.shared.tab = tab
        return RootView(library: library, folders: [SidebarFolder(id: SidebarFolder.appFolderID, name: "Thingforge", isSaveLocation: true)], showsWelcome: false)
            .environment(store)
            .environment(\.workspaceLayout, c.layout)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
    }

    private func snapshot(_ view: some View, _ c: Case, _ name: String) async throws {
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "tab-bar-\(name)-\(c.name)")
    }

    @Test("The tab bar on Printer", arguments: PrinterSetupSnapshotTests.cases)
    func onPrinter(_ c: Case) async throws {
        try await snapshot(root(on: .printer, c), c, "printer")
    }

    @Test("The print bar on Library while the demo printer prints", arguments: PrinterSetupSnapshotTests.cases)
    func printing(_ c: Case) async throws {
        try await snapshot(root(on: .projects, c), c, "printing")
    }

    @Test("Scrolled: the minimised tab bar beside the print bar", arguments: PrinterSetupSnapshotTests.cases.filter { !$0.regular })
    func minimised(_ c: Case) async throws {
        let view = try await root(on: .printer, c)
        let image = try await Self.render(view, size: c.size, regular: c.regular) { window in
            AppRouter.shared.tab = .discover
            try await Task.sleep(for: .seconds(1))
            Self.scrollDown(in: window)
        }
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "tab-bar-minimised-\(c.name)")
    }

    /// `WorkspaceSnapshotTests.render` with a step between settling and drawing.
    private static func render(_ view: some View, size: CGSize, regular: Bool, then step: (UIWindow) async throws -> Void) async throws -> UIImage {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.verticalSizeClass = .regular
        host.traitOverrides.userInterfaceStyle = .light
        window.rootViewController = host
        window.isHidden = false
        try await Task.sleep(for: .seconds(1.5))
        try await step(window)
        try await Task.sleep(for: .seconds(1.5))
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        let image = renderer.image { _ in _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
        window.isHidden = true
        return image
    }

    /// Scrolls the first tall scroll view the way a finger would, so the bar minimises.
    private static func scrollDown(in view: UIView) {
        var queue = [view]
        while !queue.isEmpty {
            let next = queue.removeFirst()
            if let scroll = next as? UIScrollView, !scroll.isHidden, scroll.contentSize.height > scroll.bounds.height * 1.2 {
                scroll.setContentOffset(CGPoint(x: 0, y: scroll.contentSize.height - scroll.bounds.height), animated: true)
                return
            }
            queue.append(contentsOf: next.subviews)
        }
    }
}
