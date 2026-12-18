// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit
import TipKit

extension FlowPatternEntries {
    static let welcomeAndWhatsNew = GalleryEntry(
        id: "kit.welcome-and-whats-new", name: "What's New and Welcome",
        summary: "The sheet at a first launch or after an update: features, steps, links, a hero, and a hand-off to a tip.",
        group: .presentations, layer: .pattern, status: .needsReview,
        variants: [
            Variant("one-button", "One Button"),
            Variant("two-buttons", "Two Buttons"),
            Variant("steps", "Steps", note: "Swipe or use Back and Next; the last step says Get Started."),
            Variant("links", "Links"),
            Variant("features", "Features"),
            Variant("hero", "Hero"),
            Variant("hand-off", "Hand-Off", note: "Continue closes the sheet into a popover tip on the Filter button it introduced."),
        ],
        states: [.full],
        controls: [
            .choice("moment", "Moment", ["After an Update", "First Launch"]),
            .textLength,
            .count("features", "Features", 1...4, initial: 3),
        ],
        rules: [10, 15, 17, 18, 23, 24, 26, 27, 36, 39],
        builtFrom: ["WhatsNewSheet", "WhatsNewSheet.Hero", "WhatsNewSheet.LinkRow", "WhatsNewSheet.Note", "WelcomePager",
                    "FlowAction", ".sheet", ".interactiveDismissDisabled", ".scrollTargetBehavior(.paging)",
                    ".scrollPosition(id:)", ".symbolEffect(.bounce)", ".contentTransition(.symbolEffect(.replace))",
                    ".popoverTip", ".safeAreaBar(edge: .bottom)"],
        usedIn: ["First launch", "After an update", "A new feature's first use", "Gallery: What's New in the Gallery"],
        whenToUse: """
            Once, at a moment that earns it: the first launch says what the app is for and what stays on the device \
            (rule 26); an update shows the few features worth trying, each with Open. Two buttons when the sheet \
            asks for something (Turn On, Not Now); steps when the welcome needs a choice or a permission on its \
            own page; Learn More rows for what needs more than a line; a hero for one big feature; and a hand-off \
            when the feature is a control, so the sheet closes into a tip pointing at it.
            """,
        whenNotToUse: """
            Teaching one control (a popover tip), news that isn't about the app, or every small change: a release \
            with nothing to try shows nothing. Never stack it on another sheet, and never show it twice.
            """,
        motion: """
            The sheet rises; the hero's symbol bounces once (several take turns), and the rows rise in one after \
            another, once. Steps slide sideways at the kit's pace, and the progress row fills. With Reduce Motion \
            everything appears together and the hero stays still.
            """,
        snippet: """
            .sheet(isPresented: $showsWhatsNew) {
                WhatsNewSheet(title: Text("What's New"), subtitle: Text("Thingforge 1.2"),
                              hero: .init(systemImages: ["printer.fill", "cube.fill"], color: .orange),
                              features: features, links: [.init(id: "notes", title: Text("Release Notes"),
                                                                systemImage: "doc.text", destination: .page { showsNotes = true })],
                              openTitle: Text("Open"), continueTitle: Text("Continue"),
                              secondary: FlowAction(Text("Not Now")) { showsWhatsNew = false }) { showsWhatsNew = false }
            }
            """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        WelcomeStage(context: context)
    }
}

/// Library's tip for the filter button, shown when the What's New sheet that introduced the
/// filters closes (the hand-off).
private struct LibraryFiltersTip: Tip {
    let titleText: String
    let messageText: String

    var id: String { "gallery.kit.welcome-and-whats-new.filters" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "line.3.horizontal.decrease") }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

private struct WelcomeStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @State private var presented = false
    @State private var handedOff = false
    @State private var outcome: String?
    @State private var shelf = "all"

    private var firstLaunch: Bool { context.variant == "steps" || context.choice("moment") == "First Launch" }

    private var tip: LibraryFiltersTip {
        LibraryFiltersTip(titleText: context.text("Filter your library"),
                          messageText: context.text("Show only PETG, or prints under an hour."))
    }

    var body: some View {
        NavigationStack {
            List {
                if let outcome {
                    Section {
                        Label(outcome, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                Section(context.text("Recent")) {
                    PresentationsEntries.ModelRows(context: context, count: 6)
                }
            }
            .navigationTitle(context.text("Library"))
            .stickyBar {
                HStack(spacing: 0) {
                    HorizontalMenu(selection: $shelf) {
                        Text(context.text("All")).tag("all")
                        Label { Text(context.text("Models")) } icon: { Image(systemName: "cube") }.tag("models")
                        Label { Text(context.text("Prints")) } icon: { Image(systemName: "printer") }.tag("prints")
                    }
                    Button { } label: {
                        Label(context.text("Filter"), systemImage: "line.3.horizontal.decrease")
                            .labelStyle(.iconOnly)
                            .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .popoverTip(handedOff ? tip : nil, arrowEdge: .top)
                    .padding(.trailing, Tokens.Spacing.l)
                    .accessibilityIdentifier(context.id("filter"))
                }
            }
            .stickyBar(.bottom) {
                PresentationsEntries.BottomButton(title: context.text(firstLaunch ? "Show the Welcome" : "Show What's New"),
                                                  systemImage: "sparkles", id: context.id("present")) {
                    handedOff = false
                    presented = true
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.s)
            }
        }
        .sheet(isPresented: $presented, onDismiss: dismissed) {
            WelcomeSheetContent(context: context, firstLaunch: firstLaunch) { result in
                outcome = result
                presented = false
            }
            // A first launch has no X and can't be swiped away: it ends with its own button.
            .interactiveDismissDisabled(firstLaunch)
        }
        .task(id: context.variant) {
            guard !isThumbnail else { return }
            await tip.resetEligibility()
        }
        .onAppear { if presentsOnAppear { presented = true } }
    }

    private func dismissed() {
        guard context.variant == "hand-off" else { return }
        Task {
            await tip.resetEligibility()
            handedOff = true
        }
    }
}

/// The sheet itself, one layout per variant.
private struct WelcomeSheetContent: View {
    let context: EntryContext
    let firstLaunch: Bool
    let close: (String?) -> Void
    @State private var showsNotes = false
    @State private var page: String?

    private var count: Int { context.count("features") }

    var body: some View {
        switch context.variant {
        case "steps": steps
        case "links": NavigationStack { links.navigationDestination(isPresented: $showsNotes) { ReleaseNotes(context: context) } }
        default: sheet
        }
    }

    private var title: Text {
        Text(context.text(firstLaunch ? "Welcome to Thingforge" : "What's New in Thingforge",
                          long: firstLaunch ? "Welcome to Thingforge, your printing workshop" : "What's New in Thingforge This Release"))
    }

    private var subtitle: Text {
        Text(context.text(firstLaunch ? "Print, scan and make parts." : "Version 1.2"))
    }

    private var features: [WhatsNewSheet.Feature] {
        let list = firstLaunch ? Samples.Flows.welcome : Samples.Flows.release
        return list.prefix(count).map { $0.feature(context) }
    }

    /// What stays on the device, at every first launch (rule 26).
    private var privacy: WhatsNewSheet.Note? {
        firstLaunch ? WhatsNewSheet.Note(Text(context.text("Your models, scans and printers stay on this \(UIDevice.current.localizedModel). Nothing is sent anywhere unless you connect it.")),
                                         systemImage: "hand.raised.fill") : nil
    }

    @ViewBuilder private var sheet: some View {
        switch context.variant {
        case "two-buttons":
            WhatsNewSheet(title: Text(context.text("Follow Prints from the Lock Screen")),
                          subtitle: Text(context.text("A Live Activity shows progress, time left and temperatures while you do other things.")),
                          hero: .init(systemImage: "lock.iphone", color: .green),
                          features: [], note: WhatsNewSheet.Note(Text(context.text("You can turn it off for each printer in Settings.")),
                                                                 systemImage: "gearshape"),
                          openTitle: Text(context.text("Open")), continueTitle: Text(context.text("Turn On Live Activities")),
                          secondary: FlowAction(Text(context.text("Not Now"))) { close(context.text("Not now: Live Activities stay off")) }) {
                close(context.text("Live Activities turned on"))
            }
        case "hero":
            WhatsNewSheet(title: Text(context.text("Measure Anything", long: "Measure anything on your desk")),
                          subtitle: Text(context.text("Point the camera at a part, mark two edges, and model a fit around it.")),
                          hero: .init(systemImages: ["camera.viewfinder", "ruler.fill", "cube.fill", "printer.fill"], color: .orange),
                          features: [], note: privacy ?? WhatsNewSheet.Note(Text(context.text("Measurements stay on this \(UIDevice.current.localizedModel).")),
                                                                            systemImage: "lock.fill"),
                          openTitle: Text(context.text("Open")), continueTitle: Text(context.text("Try Measure")),
                          secondary: FlowAction(Text(context.text("Not Now"))) { close(nil) }) {
                close(context.text("Opened Measure"))
            }
        case "hand-off":
            WhatsNewSheet(title: Text(context.text("Library Filters")),
                          subtitle: Text(context.text("Show only what you want to print next.")),
                          hero: .init(systemImage: "line.3.horizontal.decrease", color: .teal),
                          features: [Samples.Flows.release[1].feature(context)],
                          openTitle: Text(context.text("Open")), continueTitle: Text(context.text("Show Me"))) {
                close(nil)
            }
        default:
            WhatsNewSheet(title: title, subtitle: subtitle,
                          hero: context.variant == "features" ? nil : .init(systemImage: firstLaunch ? "printer.fill" : "sparkles",
                                                                            color: firstLaunch ? .orange : .indigo),
                          features: context.variant == "features"
                              ? (firstLaunch ? Samples.Flows.welcome : Samples.Flows.release).prefix(count).map { feature in
                                  feature.feature(context) { close(context.text("Opened \(feature.title)")) }
                              }
                              : features,
                          note: privacy,
                          openTitle: Text(context.text("Open")),
                          continueTitle: Text(context.text(firstLaunch ? "Get Started" : "Continue"))) {
                close(nil)
            }
        }
    }

    private var links: some View {
        WhatsNewSheet(title: title, subtitle: subtitle, features: features,
                      links: [
                          .init(id: "notes", title: Text(context.text("Release Notes")), systemImage: "doc.text",
                                destination: .page { showsNotes = true }),
                          .init(id: "guide", title: Text(context.text("Printing Guide")), systemImage: "book",
                                destination: .web(URL(string: "https://example.com/thingforge/guide")!)),
                      ],
                      note: privacy, openTitle: Text(context.text("Open")),
                      continueTitle: Text(context.text(firstLaunch ? "Get Started" : "Continue"))) {
            close(nil)
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
    }

    private var steps: some View {
        WelcomePager(pages: [
            .init(id: "welcome", hero: .init(systemImage: "printer.fill", color: .orange), title: title, message: subtitle,
                  features: Samples.Flows.welcome.prefix(count).map { $0.feature(context) }),
            .init(id: "printer", hero: .init(systemImage: "wifi", color: .blue),
                  title: Text(context.text("Find Your Printer")),
                  message: Text(context.text("Thingforge looks for Moonraker and OctoPrint on this network.")),
                  note: WhatsNewSheet.Note(Text(context.text("No printer? Slice and export G-code to print from a card.")),
                                           systemImage: "sdcard"),
                  isSkippable: true),
            .init(id: "notifications", hero: .init(systemImage: "bell.badge.fill", color: .red),
                  title: Text(context.text("Know When It's Done")),
                  message: Text(context.text("A notification when a print finishes or needs you.")),
                  isSkippable: true),
            .init(id: "privacy", hero: .init(systemImage: "hand.raised.fill", color: .indigo),
                  title: Text(context.text("Yours, on This iPhone")),
                  message: Text(context.text("Models, scans and printers stay here. Discover asks the catalogs you pick, and nothing else.")),
                  note: privacy),
        ], position: $page, backTitle: Text(context.text("Back")), nextTitle: Text(context.text("Next")),
           doneTitle: Text(context.text("Get Started")), skipTitle: Text(context.text("Set Up Later"))) {
            close(context.text("Welcome finished"))
        }
    }
}

/// The page a Learn More row pushes, inside the sheet's own navigation (rule 15).
private struct ReleaseNotes: View {
    let context: EntryContext

    var body: some View {
        List {
            Section(context.text("Version 1.2")) {
                ForEach(Samples.Flows.release) { feature in
                    Label {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(feature.title))
                            Text(context.text(feature.detail)).font(.subheadline).foregroundStyle(.secondary)
                        }
                    } icon: {
                        IconTile(systemImage: feature.systemImage, color: feature.color, size: .small)
                    }
                }
            }
            Section(context.text("Fixed")) {
                Text(context.text("Uploads to OctoPrint resume after the network drops."))
                Text(context.text("Long printer names no longer clip in the accessory."))
            }
        }
        .navigationTitle(context.text("Release Notes"))
    }
}
