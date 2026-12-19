// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// The camera cover is dark whatever the system appearance, and that stays on the cover: after
/// it has been up, with its panel, the other tabs follow the system again (forge-ios#103), as
/// `CreateAppearanceTests` checks for today's camera page.
@Suite("The camera cover keeps its dark appearance to itself", .serialized) @MainActor
struct CameraCoverAppearanceTests {
    /// iPhone (compact, where the panel is a sheet) and iPad (regular, an inspector column).
    @Test(arguments: [false, true])
    func otherTabsStayLightAfterTheCamera(regular: Bool) async throws {
        let model = CoverModel()
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: regular ? CGSize(width: 1032, height: 1376) : CGSize(width: 402, height: 874))
        window.overrideUserInterfaceStyle = .light
        let host = UIHostingController(rootView: CoverHost(model: model))
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }

        try await Snapshot.frames(3)
        #expect(model.scheme == .light, "Discover isn't light before the camera")

        model.selection = .create
        try await Snapshot.frames(3)
        model.showsCamera = true
        try await Snapshot.frames(10)
        model.showsCamera = false
        try await Snapshot.frames(10)
        model.selection = .discover
        try await Snapshot.frames(3)

        #expect(model.scheme == .light, "Discover stayed dark after the camera")
        #expect(window.traitCollection.userInterfaceStyle == .light)
        #expect(host.traitCollection.userInterfaceStyle == .light)
    }
}

@Observable @MainActor private final class CoverModel {
    var selection = RootView.Section.discover
    var showsCamera = false
    var scheme: ColorScheme?
    let flow = CreateFlow(session: .sample())
}

/// Two tabs: a stand-in for Discover that reports its scheme, and Create presenting the camera
/// cover with its panel open.
private struct CoverHost: View {
    @Bindable var model: CoverModel

    var body: some View {
        TabView(selection: $model.selection) {
            Tab("Discover", systemImage: "sparkles", value: .discover) {
                NavigationStack { SchemeReader(model: model) }
            }
            Tab("Create", systemImage: "plus.square.on.square", value: .create) {
                NavigationStack { Color.clear }
                    .fullScreenCover(isPresented: $model.showsCamera) {
                        CameraScreenView(session: model.flow.session, drawsCamera: false, showsPanel: true)
                            .environment(model.flow)
                            .environment(ProjectsStore.shared)
                    }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
    }
}

private struct SchemeReader: View {
    let model: CoverModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Color.clear
            .onChange(of: scheme, initial: true) { _, scheme in model.scheme = scheme }
    }
}
