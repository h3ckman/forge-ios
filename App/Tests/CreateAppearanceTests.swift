// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// Create's dark surfaces stay inside Create: after visiting it, the other tabs follow the
/// system's appearance again (forge-ios#103).
@Suite("Create keeps its dark appearance to itself", .serialized) @MainActor
struct CreateAppearanceTests {
    /// iPhone (compact, where the details are a sheet) and iPad (regular, an inspector column).
    @Test(arguments: [false, true])
    func otherTabsStayLightAfterCreate(regular: Bool) async throws {
        let probe = SchemeProbe()
        let tabs = TabsModel()
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: regular ? CGSize(width: 1032, height: 1376) : CGSize(width: 402, height: 874))
        window.overrideUserInterfaceStyle = .light
        let host = UIHostingController(rootView: AppearanceHost(tabs: tabs, probe: probe))
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }

        try await Snapshot.frames(3)
        #expect(probe.scheme == .light, "Discover isn't light before Create")

        tabs.selection = .create
        try await Snapshot.frames(3)
        tabs.selection = .discover
        try await Snapshot.frames(3)

        #expect(probe.scheme == .light, "Discover stayed dark after Create")
        #expect(window.traitCollection.userInterfaceStyle == .light)
        #expect(host.traitCollection.userInterfaceStyle == .light)
    }
}

@Observable @MainActor private final class TabsModel {
    var selection = RootView.Section.discover
}

@Observable @MainActor private final class SchemeProbe {
    var scheme: ColorScheme?
}

/// The app's tab arrangement with Create and a stand-in for Discover that reports the scheme
/// it's drawn in.
private struct AppearanceHost: View {
    @Bindable var tabs: TabsModel
    let probe: SchemeProbe

    var body: some View {
        TabView(selection: $tabs.selection) {
            Tab("Discover", systemImage: "sparkles", value: .discover) {
                NavigationStack { SchemeReader(probe: probe) }
            }
            Tab("Create", systemImage: "plus.square.on.square", value: .create) {
                CreateHomeView(keptPlates: .preview(), showingSettings: .constant(false))
                    .appStores()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
    }
}

private struct SchemeReader: View {
    let probe: SchemeProbe
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Color.clear
            .onChange(of: scheme, initial: true) { _, scheme in probe.scheme = scheme }
    }
}
