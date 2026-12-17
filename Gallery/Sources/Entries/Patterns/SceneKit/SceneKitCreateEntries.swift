// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// Kit pieces the scenes needed that the kit didn't have yet, each with its entry (kit first).
enum SceneKitCreateEntries {
    static let all: [GalleryEntry] = [welcomeScreen]

    static let welcomeScreen = GalleryEntry(
        id: "kit.welcome-screen", name: "Welcome Screen",
        summary: "The first launch's welcome: the printed icon as its hero, what the app is for, the features, and what stays on the device.",
        group: .presentations, layer: .pattern, status: .needsReview,
        variants: [Variant("printed", "Printed Icon"), Variant("tile", "Icon Tile", note: "The mark settles onto the icon's background tile."),
                   Variant("not-now", "With Not Now")],
        controls: [.textLength, .count("features", "Features", 1...4, initial: 3), .toggle("note", "Privacy note", true)],
        rules: [26, 23, 24, 36, 38, 39, 44],
        builtFrom: ["PrintedMark", "PrintKnobs", "WhatsNewSheet.Feature", "WhatsNewSheet.Note", "FlowAction", "ScrollView",
                    ".safeAreaBar(edge: .bottom)", "@ScaledMetric"],
        usedIn: ["First launch"],
        whenToUse: "Once, at the very first launch, before anything else: the icon prints itself in as the hero, the title and a line say what Thingforge is for, a few features say what's where, and the note says what stays on the device (rule 26). One button carries on.",
        whenNotToUse: "After an update or for a new feature (What's New, whose hero is a symbol), or anywhere a person waits: the reveal plays once, here. Never with an X or a swipe to dismiss: it ends with its own button.",
        motion: "The icon prints itself in behind the hot end and the spark strikes; the features rise in one after another as it plays. With Reduce Motion the icon fades in finished and everything appears at once.",
        snippet: """
        WelcomeScreen(title: Text("Welcome to Thingforge"), subtitle: Text("Find things to make…"), features: features,
                      note: .init(Text("Your models … stay on this iPhone."), systemImage: "hand.raised.fill"),
                      continueTitle: Text("Continue")) { next() } hero: {
            PrintedMark().accessibilityHidden(true)
        }
        """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        WelcomeScreenStage(context: context)
    }
}

private struct WelcomeScreenStage: View {
    let context: EntryContext
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @State private var replays = 0

    private var allFeatures: [WhatsNewSheet.Feature] {
        [.init(id: "discover", title: Text(context.text("Discover")),
               detail: Text(context.text("Models from the sites you use, each with its license.",
                                         long: "Models from the sites you already use, each with its license and its maker.")),
               systemImage: "sparkles", color: .orange),
         .init(id: "create", title: Text(context.text("Create")),
               detail: Text(context.text("Arrange a plate and slice it right here.")),
               systemImage: "square.stack.3d.up.fill", color: .teal),
         .init(id: "printer", title: Text(context.text("Printer")),
               detail: Text(context.text("Watch and control your printer, at home or away.")),
               systemImage: "printer.fill", color: .blue),
         .init(id: "measure", title: Text(context.text("Measure")),
               detail: Text(context.text("Size a part with the camera.")),
               systemImage: "ruler.fill", color: .purple)]
    }

    private var knobs: PrintKnobs { PrintKnobs(finale: true, endsAs: context.variant == "tile" ? .tile : .mark) }

    /// The device it runs on, in the system's words: "iPhone", "iPad".
    private var device: String { UIDevice.current.localizedModel }

    /// Snapshots and cards show the icon once it has printed.
    private var progress: Double? { isSnapshot || isThumbnail ? 1 : nil }

    var body: some View {
        WelcomeScreen(
            title: Text(context.text("Welcome to Thingforge")),
            subtitle: Text(context.text("Find things to make, make them yours, and print them.")),
            features: Array(allFeatures.prefix(context.count("features"))),
            note: context.flag("note")
                ? .init(Text(context.text("Your models, prints and printers stay on this \(device). Nothing leaves it unless you share it.")),
                        systemImage: "hand.raised.fill")
                : nil,
            continueTitle: Text(context.text("Continue")),
            secondary: context.variant == "not-now" ? FlowAction(Text(context.text("Not Now"))) { replays += 1 } : nil,
            onContinue: { replays += 1 }
        ) {
            PrintedMark(knobs, progress: progress)
                .accessibilityHidden(true)
        }
        // Continue plays the welcome again, so the reveal can be watched more than once.
        .id(replays)
        .accessibilityIdentifier(context.id("welcome"))
    }
}
