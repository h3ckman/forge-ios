// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// Settings changes the app's look from inside a sheet, so the sheet itself has to follow
/// (h3ckman/forge-ios#412).
@Suite("Switching the theme reaches an open sheet", .serialized) @MainActor
struct AppearanceSwitchTests {
    @Test(arguments: [[AppearanceChoice.dark, .light], [.light, .dark], [.dark, .system], [.light, .system, .dark, .system]])
    func openSheetFollows(choices: [AppearanceChoice]) async throws {
        let look = Look()
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let before = scene.traitCollection.userInterfaceStyle
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: SheetHost(look: look))
        window.makeKeyAndVisible()
        defer {
            window.rootViewController?.dismiss(animated: false)
            window.isHidden = true
            scene.traitOverrides.remove(UITraitUserInterfaceStyle.self)
        }
        try await Snapshot.frames(3)
        look.showsSheet = true
        for _ in 0..<60 where look.sheetScheme == nil { try await Snapshot.frames(1) }
        try #require(look.sheetScheme != nil, "The sheet didn't open")

        for choice in choices {
            withAnimation { look.choice = choice }
            try await Task.sleep(for: .milliseconds(700))
            let expected = choice.colorScheme ?? (before == .dark ? .dark : .light)
            let sheet = try #require(window.rootViewController?.presentedViewController)
            #expect(look.sheetScheme == expected, "SwiftUI in the sheet after \(choice)")
            #expect(look.pageScheme == expected, "SwiftUI behind the sheet after \(choice)")
            #expect(sheet.traitCollection.userInterfaceStyle == (expected == .dark ? .dark : .light), "UIKit in the sheet after \(choice)")
        }
    }

    /// The 3D viewer is always dark; the page it opens over keeps the person's look.
    @Test func aDarkCoverLeavesThePageLight() async throws {
        let look = Look()
        look.choice = .light
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: SheetHost(look: look))
        window.makeKeyAndVisible()
        defer {
            window.rootViewController?.dismiss(animated: false)
            window.isHidden = true
            scene.traitOverrides.remove(UITraitUserInterfaceStyle.self)
        }
        try await Snapshot.frames(3)
        look.showsCover = true
        for _ in 0..<60 where look.coverScheme == nil { try await Snapshot.frames(1) }
        try await Task.sleep(for: .milliseconds(700))
        #expect(look.coverScheme == .dark)
        #expect(look.pageScheme == .light, "the page behind the cover")
        look.showsCover = false
        try await Task.sleep(for: .milliseconds(700))
        #expect(look.pageScheme == .light, "the page once the cover has gone")
    }
}

@Observable @MainActor private final class Look {
    var choice = AppearanceChoice.system
    var showsCover = false
    var coverScheme: ColorScheme?
    var showsSheet = false
    var sheetScheme: ColorScheme?
    var pageScheme: ColorScheme?
}

private struct SheetHost: View {
    @Bindable var look: Look

    var body: some View {
        NavigationStack { SchemeReader { look.pageScheme = $0 } }
            .sheet(isPresented: $look.showsSheet) {
                NavigationStack {
                    Form { SchemeReader { look.sheetScheme = $0 } }
                        .navigationTitle(Text(verbatim: "Settings"))
                }
            }
            .fullScreenCover(isPresented: $look.showsCover) {
                NavigationStack { SchemeReader { look.coverScheme = $0 } }.preferredColorScheme(.dark)
            }
            .appAppearance(AppAppearance(colorScheme: look.choice.colorScheme))
    }
}

private struct SchemeReader: View {
    let report: (ColorScheme) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text(verbatim: "Row").onChange(of: scheme, initial: true) { _, scheme in report(scheme) }
    }
}
