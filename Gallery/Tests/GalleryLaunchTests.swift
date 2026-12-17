// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ForgeUI
import Testing
@testable import Gallery

/// The launch flags `tools/gallery-looks` opens the Gallery with: each is read, an unknown or
/// missing value is ignored, and the registry listing names every entry.
@Suite("Launch flags") @MainActor struct GalleryLaunchTests {
    @Test func noFlagsOpenNothing() {
        let launch = GalleryLaunch(arguments: ["Gallery"])
        #expect(launch == GalleryLaunch(arguments: []))
        #expect(launch.entryOpening == EntryOpening())
    }

    @Test func readsAnEntryItsVariantStateAndBackdrop() {
        let launch = GalleryLaunch(arguments: ["Gallery", "-GalleryOpenEntry", "native.glass", "-GalleryVariant", "clear",
                                               "-GalleryState", "disabled", "-GalleryBackdrop", "darkPhoto",
                                               "-GalleryTryIt", "-GalleryHideTips"])
        #expect(launch.entry == "native.glass")
        #expect(launch.entryOpening == EntryOpening(variant: "clear", state: .disabled, backdrop: .darkPhoto, tryIt: true))
        #expect(launch.hidesGalleryTips)
    }

    @Test func readsASceneAtAStep() {
        let launch = GalleryLaunch(arguments: ["-GalleryOpenScene", "scene.first-launch", "-GallerySceneStep", "notifications"])
        #expect(launch.scene == "scene.first-launch")
        #expect(launch.sceneStep == "notifications")
        #expect(launch.entry == nil)
    }

    @Test func ignoresUnknownAndMissingValues() {
        let launch = GalleryLaunch(arguments: ["-GalleryState", "sideways", "-GalleryBackdrop", "moon", "-GalleryVariant",
                                               "-GalleryTryIt", "-GalleryOpenEntry"])
        #expect(launch.state == nil)
        #expect(launch.backdrop == nil)
        #expect(launch.variant == nil)
        #expect(launch.entry == nil)
        #expect(launch.tryIt)
    }

    @Test func setsAnEntrysControlsByKind() {
        let launch = GalleryLaunch(arguments: ["-GalleryControl", "feed=Dim Room", "-GalleryControl", "distance=false",
                                               "-GalleryControl", "items=50", "-GalleryControl", "feed2", "-GalleryControl", "=x"])
        #expect(launch.controls == ["feed": "Dim Room", "distance": "false", "items": "50"])
        let controls: [EntryControl] = [.choice("feed", "Feed", ["Desk", "Dim Room"]), .toggle("distance", "Distance", true),
                                        .count("items", "Items", 0...10, initial: 3), .choice("text", "Text", ["Short"])]
        let values = launch.entryOpening.values(for: controls)
        #expect(values["feed"] == .choice("Dim Room"))
        #expect(values["distance"] == .flag(false))
        #expect(values["items"] == nil)  // 50 is out of range
        #expect(values["text"] == nil)
        let unknown = GalleryLaunch(arguments: ["-GalleryControl", "feed=Moon"]).entryOpening.values(for: controls)
        #expect(unknown.isEmpty)
    }

    @Test func tuneSwitchesNeedNoFlagOfOurs() {
        // `-environment.<key> <value>` lands in UserDefaults' argument domain, which
        // `GallerySettings` reads like any stored value; a suite stands in for it here.
        let defaults = UserDefaults(suiteName: "GalleryLaunchTests")!
        defaults.removePersistentDomain(forName: "GalleryLaunchTests")
        for (key, value) in ["appearance": "dark", "theme": "system", "textSize": "accessibility5", "contrast": "increased",
                             "direction": "rightToLeft", "stageWidth": "compact"] {
            defaults.set(value, forKey: "environment.\(key)")
        }
        let settings = GallerySettings(defaults: defaults)
        #expect(settings.appearance == .dark)
        #expect(settings.theme == .system)
        #expect(settings.textSize == .accessibility5)
        #expect(settings.contrast == .increased)
        #expect(settings.direction == .rightToLeft)
        #expect(settings.stageWidth == .compact)
        defaults.removePersistentDomain(forName: "GalleryLaunchTests")
    }

    @Test func listingNamesEveryEntryWithItsVariantsAndStates() throws {
        let listing = RegistryListing()
        #expect(listing.entries.map(\.id) == Registry.all.map(\.id))
        #expect(listing.backdrops == BackdropKind.allCases.map(\.rawValue))
        let data = try JSONEncoder().encode(listing)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let entries = try #require(json["entries"] as? [[String: Any]])
        for (entry, source) in zip(entries, Registry.all) {
            #expect((entry["variants"] as? [[String: Any]])?.count == source.variants.count)
            #expect(entry["states"] as? [String] == source.states.map(\.rawValue))
            #expect(["inline", "fill", "screen"].contains(entry["stage"] as? String ?? ""))
        }
    }
}
