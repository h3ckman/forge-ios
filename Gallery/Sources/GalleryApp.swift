// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

/// Thingforge's Gallery: iOS's own controls and our kit, live, with the switches to judge them
/// (forge D-63, `docs/ui/gallery.md`). It needs no printer, account, network or app data.
@main struct GalleryApp: App {
    @State private var settings = GallerySettings()
    @State private var library = GalleryLibrary()
    @State private var developer = DeveloperOptions()
    @State private var typeLab = TypeLab()
    @State private var tryIt = TryItPreference()

    /// Under the test runner the app shows nothing of its own, so snapshots draw only what
    /// their test asks for, with no sheets or tips from a first launch.
    private let testing = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    init() {
        guard !testing else { return }
        GalleryPerformance.appStarted()
        // Settings › Developer › Reset Tips asks for this: TipKit's store resets only before it starts.
        if UserDefaults.standard.bool(forKey: "resetTipsOnLaunch") {
            UserDefaults.standard.removeObject(forKey: "resetTipsOnLaunch")
            try? Tips.resetDatastore()
        }
        try? Tips.configure([.displayFrequency(.immediate)])
    }

    var body: some Scene {
        WindowGroup {
            if testing {
                Color.clear
            } else {
                GalleryRoot()
                    .environment(settings)
                    .environment(library)
                    .environment(developer)
                    .environment(typeLab)
                    .environment(tryIt)
                    .environment(\.screenRenderer, .shared)
                    .typeLab(typeLab)
                    .galleryEnvironment(settings)
            }
        }
    }
}
