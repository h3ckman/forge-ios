// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit
import UIKit

extension CreateAndSystemScenes {
    static let firstLaunch = GalleryEntry(
        id: "scene.first-launch", name: "First Launch and What's New",
        summary: "The welcome with the icon printing itself in, a permission primer, the What's New sheets, and tips one at a time.",
        group: .feedbackAndTeaching, layer: .scene, status: .needsReview,
        rules: [26, 23, 24, 27, 10, 17, 36, 38, 39],
        builtFrom: ["WelcomeScreen", "PrintedMark", "What's New and Welcome", "Tips", "WhatsNewSheet", "FlowAction",
                    "HorizontalMenu", "TipGroup(.ordered)", ".popoverTip(_:arrowEdge:)", "TipView", ".sheet", ".stickyBar"],
        usedIn: ["First launch", "After an update", "Each tab's first run"],
        whenToUse: "To go through Thingforge's first minutes in order: the welcome says what it's for and what stays on the device, a primer asks for notifications before iOS does, then the first page teaches its controls one tip at a time. What's New shows its forms from the page's toolbar.",
        whenNotToUse: "Not a tour to sit through: every step has one button, the primer has Not Now, and tips wait until the controls they teach are on screen.",
        motion: "The icon prints itself in, bead by bead behind the hot end, and the spark strikes; the features rise in one after another; each step cross-fades to the next. With Reduce Motion the icon fades in finished and everything appears at once.",
        snippet: """
        WelcomeScreen(title: Text("Welcome to Thingforge"), subtitle: Text("…"), features: features,
                      note: .init(Text("Your models … stay on this iPhone."), systemImage: "hand.raised.fill"),
                      continueTitle: Text("Continue")) { next() } hero: {
            PrintedMark().accessibilityHidden(true)
        }
        """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        FirstLaunchScene(context: context)
    }
}

/// Thingforge's first minutes: the welcome, the notification primer, then the first page.
private struct FirstLaunchScene: View {
    enum Step: String { case welcome, notifications, library }

    let context: EntryContext
    @Environment(\.forgeMotion) private var motion
    @Environment(\.sceneLaunchStep) private var launchStep
    @State private var step = Step.welcome
    @State private var outcome: String?
    @State private var startedAtLaunchStep = false

    var body: some View {
        ZStack {
            switch step {
            case .welcome:
                FirstLaunchWelcome(context: context) { go(to: .notifications) }
                    .transition(.opacity)
            case .notifications:
                NotificationPrimer(context: context) { turnedOn in
                    outcome = context.text(turnedOn ? "Notifications are on." : "No notifications for now. Turn them on in Settings at any time.")
                    go(to: .library)
                }
                .transition(.opacity)
            case .library:
                FirstLibraryPage(context: context, outcome: outcome) {
                    outcome = nil
                    go(to: .welcome)
                }
                .transition(.opacity)
            }
        }
        .accessibilityIdentifier(context.id("flow"))
        .onAppear {
            guard !startedAtLaunchStep else { return }
            startedAtLaunchStep = true
            if let start = launchStep.flatMap(Step.init(rawValue:)) { step = start }
        }
    }

    private func go(to next: Step) {
        withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.slow))) { step = next }
    }
}

// MARK: - The welcome and the primer

private struct FirstLaunchWelcome: View {
    let context: EntryContext
    let onContinue: () -> Void
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.isGalleryThumbnail) private var isThumbnail

    /// The device it runs on, by its own name: iPhone, iPad.
    private var device: String { UIDevice.current.localizedModel }

    var body: some View {
        WelcomeScreen(
            title: Text(context.text("Welcome to Thingforge")),
            subtitle: Text(context.text("Find things to make, make them yours, and print them.",
                                        long: "Find things to make, change them to fit, slice them on this \(device) and print them.")),
            features: [
                .init(id: "discover", title: Text(context.text("Discover")),
                      detail: Text(context.text("Models from the sites you use, each with its license.")),
                      systemImage: "sparkles", color: .orange),
                .init(id: "create", title: Text(context.text("Create")),
                      detail: Text(context.text("Arrange a plate and slice it right here.")),
                      systemImage: "square.stack.3d.up.fill", color: .teal),
                .init(id: "printer", title: Text(context.text("Printer")),
                      detail: Text(context.text("Watch and control your printer, at home or away.")),
                      systemImage: "printer.fill", color: .blue),
            ],
            note: .init(Text(context.text("Your models, prints and printers stay on this \(device). Nothing leaves it unless you share it.")),
                        systemImage: "hand.raised.fill"),
            continueTitle: Text(context.text("Continue")),
            onContinue: onContinue
        ) {
            // Snapshots and cards show the icon once it has printed.
            PrintedMark(.mark, progress: isSnapshot || isThumbnail ? 1 : nil)
                .accessibilityHidden(true)
        }
        .accessibilityIdentifier(context.id("welcome"))
    }
}

/// Before iOS asks: what notifications are for, and that they come straight from the printer.
private struct NotificationPrimer: View {
    let context: EntryContext
    let onAnswer: (Bool) -> Void

    /// The device it runs on, by its own name: iPhone, iPad.
    private var device: String { UIDevice.current.localizedModel }

    var body: some View {
        WhatsNewSheet(
            title: Text(context.text("Know when a print is done")),
            hero: .init(systemImages: ["bell.badge.fill", "flame.fill", "checkmark.circle.fill"], color: .red),
            features: [
                .init(id: "finished", title: Text(context.text("Finished or failed")),
                      detail: Text(context.text("The moment a print ends, even with the app closed.")),
                      systemImage: "bell.badge.fill", color: .red),
                .init(id: "ready", title: Text(context.text("Ready to print")),
                      detail: Text(context.text("When the nozzle and bed are hot.")),
                      systemImage: "flame.fill", color: Color(Tokens.Color.Printer.heating)),
            ],
            note: .init(Text(context.text("Notifications come from your printer to this \(device). Nothing about your prints passes through anyone's servers.")),
                        systemImage: "hand.raised.fill"),
            openTitle: Text(context.text("Open")),
            continueTitle: Text(context.text("Turn On Notifications")),
            secondary: FlowAction(Text(context.text("Not Now"))) { onAnswer(false) }
        ) {
            // iOS's own alert asks next; it's never drawn here.
            onAnswer(true)
        }
        .accessibilityIdentifier(context.id("primer"))
    }
}

// MARK: - The first page, with its tips in order

private struct FirstFilterTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.scene.first-launch.filter" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "line.3.horizontal.decrease") }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

private struct FirstSortTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.scene.first-launch.sort" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "arrow.up.arrow.down") }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

private struct FirstSwipeTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.scene.first-launch.swipe" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "hand.draw") }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// The What's New sheets the page's toolbar shows, one for each form.
private enum WhatsNewForm: String, CaseIterable, Identifiable {
    case oneButton = "One Button", twoButtons = "Two Buttons", links = "Links", hero = "Hero"
    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .oneButton: "rectangle.portrait.bottomhalf.filled"
        case .twoButtons: "rectangle.split.1x2"
        case .links: "link"
        case .hero: "sparkles"
        }
    }
}

private struct FirstLibraryPage: View {
    let context: EntryContext
    let outcome: String?
    let startOver: () -> Void
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.tintColor) private var tintColor
    @State private var tips: TipGroup?
    @State private var shelf = "all"
    @State private var sort = "added"
    @State private var whatsNew: WhatsNewForm?
    @State private var printed: String?

    private var filter: FirstFilterTip {
        FirstFilterTip(titleText: context.text("Filter your library"),
                       messageText: context.text("Show only PETG, or prints under an hour."))
    }

    private var sorter: FirstSortTip {
        FirstSortTip(titleText: context.text("Sort by print time"), messageText: context.text("Put the quick prints first."))
    }

    private var swipe: FirstSwipeTip {
        FirstSwipeTip(titleText: context.text("Swipe to print"),
                      messageText: context.text("Swipe a model to the left to send it to your printer."))
    }

    /// Which tip is showing, for the line under the page: "Tip 2 of 3".
    private var tipNumber: Int? {
        guard let id = tips?.currentTip?.id else { return nil }
        return [filter.id, sorter.id, swipe.id].firstIndex(of: id).map { $0 + 1 }
    }

    var body: some View {
        NavigationStack {
            List {
                if let swipeTip = tips?.currentTip as? FirstSwipeTip {
                    TipView(swipeTip)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier(context.id("swipe-tip"))
                }
                if let note = printed ?? outcome {
                    Section {
                        Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(.secondary)
                    }
                }
                Section {
                    ForEach(models) { model in
                        KitEntries.ModelRow(model: model, context: context)
                            .swipeActions(edge: .trailing) {
                                Button { send(model) } label: { Label(context.text("Print"), systemImage: "printer") }
                                    .tint(tintColor)
                            }
                            .accessibilityAction(named: Text(context.text("Print"))) { send(model) }
                    }
                } header: {
                    HStack {
                        Text(context.text("Recent"))
                        Spacer(minLength: 0)
                        barTipAnchors
                    }
                }
            }
            .navigationTitle(Text(context.text("Library")))
            .navigationSubtitle(Text(tipNumber.map { context.text("Tip \($0) of 3") } ?? context.text("\(models.count) models")))
            .stickyBar { menuBar }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(WhatsNewForm.allCases) { form in
                            Button(context.text(form.rawValue), systemImage: form.systemImage) { whatsNew = form }
                        }
                    } label: {
                        Label(context.text("What's New"), systemImage: "sparkles")
                    }
                    .accessibilityIdentifier(context.id("whats-new"))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(context.text("Start Over"), systemImage: "arrow.counterclockwise", action: startOver)
                        .accessibilityIdentifier(context.id("start-over"))
                }
            }
        }
        .sheet(item: $whatsNew) { form in
            WhatsNewForms(context: context, form: form) { whatsNew = nil }
        }
        .task { await showTips() }
    }

    private var models: [Samples.Model] {
        let models = Array(context.models.prefix(8))
        switch sort {
        case "time": return models.sorted { $0.minutes < $1.minutes }
        case "name": return models.sorted { $0.name < $1.name }
        default: return models
        }
    }

    private var menuBar: some View {
        HStack(spacing: Tokens.Spacing.s) {
            HorizontalMenu(selection: $shelf) {
                Text(context.text("All")).tag("all")
                Label { Text(context.text("Models")) } icon: { Image(systemName: "cube") }.tag("models")
                Label { Text(context.text("Prints")) } icon: { Image(systemName: "printer") }.tag("prints")
            }
            Menu {
                Picker(context.text("Sort By"), selection: $sort) {
                    Label(context.text("Date Added"), systemImage: "calendar").tag("added")
                    Label(context.text("Print Time"), systemImage: "clock").tag("time")
                    Label(context.text("Name"), systemImage: "textformat").tag("name")
                }
            } label: {
                Label(context.text("Sort"), systemImage: "arrow.up.arrow.down")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityIdentifier(context.id("sort"))
            Button { filter.invalidate(reason: .actionPerformed) } label: {
                Label(context.text("Filter"), systemImage: "line.3.horizontal.decrease")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .padding(.trailing, Tokens.Spacing.l)
            .accessibilityIdentifier(context.id("filter"))
        }
        .onChange(of: sort) { sorter.invalidate(reason: .actionPerformed) }
    }

    /// Where the sort and filter tips point from: the trailing end of the first section's
    /// header, just under the sticky bar and lined up with its two buttons. A popover tip on a
    /// view in the bar itself doesn't show in a regular-width window (h3ckman/forge-ios#326), as
    /// one on a toolbar item doesn't (ForgeUI's `toolbarTip(_:)`), and nor does one on an
    /// overlay of the list, which reaches up under the bars; so the tips anchor to a row of the
    /// list that's laid out on screen in every layout, and point up at the buttons (UI-27).
    private var barTipAnchors: some View {
        HStack(spacing: Tokens.Spacing.s) {
            tipAnchor.popoverTip(tips?.currentTip as? FirstSortTip, arrowEdge: .top)
            tipAnchor.popoverTip(tips?.currentTip as? FirstFilterTip, arrowEdge: .top)
        }
        .accessibilityHidden(true)
    }

    private var tipAnchor: some View {
        Color.clear.frame(width: Tokens.Size.hitTarget, height: 1)
    }

    private func send(_ model: Samples.Model) {
        printed = context.text("Sent \(model.name) to Ender 3 Pro")
        swipe.invalidate(reason: .actionPerformed)
    }

    /// The page's tips start over each time it first shows, one at a time and in order.
    private func showTips() async {
        guard !isThumbnail else { return }
        for tip in [filter, sorter, swipe] as [any Tip] { await tip.resetEligibility() }
        tips = TipGroup(.ordered) { filter; sorter; swipe }
    }
}

/// What's New in each of its forms: one button; a choice with Not Now; Learn More rows; a hero
/// for one big feature.
private struct WhatsNewForms: View {
    let context: EntryContext
    let form: WhatsNewForm
    let close: () -> Void

    var body: some View {
        switch form {
        case .oneButton:
            WhatsNewSheet(title: Text(context.text("What's New")), subtitle: Text(verbatim: "Thingforge 1.2"),
                          features: features, openTitle: Text(context.text("Open")),
                          continueTitle: Text(context.text("Continue")), onContinue: close)
        case .twoButtons:
            WhatsNewSheet(title: Text(context.text("Your print on the Lock Screen")),
                          hero: .init(systemImage: "platter.filled.bottom.iphone", color: .green),
                          features: [features[2]],
                          note: .init(Text(context.text("The Live Activity updates from your printer, on this iPhone only.")),
                                      systemImage: "hand.raised.fill"),
                          openTitle: Text(context.text("Open")), continueTitle: Text(context.text("Turn On")),
                          secondary: FlowAction(Text(context.text("Not Now")), action: close), onContinue: close)
        case .links:
            WhatsNewSheet(title: Text(context.text("What's New")), subtitle: Text(verbatim: "Thingforge 1.2"),
                          features: Array(features.prefix(2)),
                          links: [.init(id: "notes", title: Text(context.text("Release Notes")), systemImage: "doc.text",
                                        destination: .page {}),
                                  .init(id: "source", title: Text(context.text("Source Code")), systemImage: "chevron.left.forwardslash.chevron.right",
                                        destination: .web(URL(string: "https://github.com/h3ckman/forge-ios")!))],
                          openTitle: Text(context.text("Open")), continueTitle: Text(context.text("Continue")), onContinue: close)
        case .hero:
            WhatsNewSheet(title: Text(context.text("Measure with the camera")),
                          subtitle: Text(context.text("Point at a part and get its size, to the millimeter.")),
                          hero: .init(systemImages: ["ruler.fill", "camera.viewfinder", "checkmark.seal.fill"], color: .orange),
                          features: [features[0]],
                          openTitle: Text(context.text("Open")), continueTitle: Text(context.text("Continue")), onContinue: close)
        }
    }

    private var features: [WhatsNewSheet.Feature] {
        [.init(id: "measure", title: Text(context.text("Measure")),
               detail: Text(context.text("Size a part with the camera before you print a fit for it.")),
               systemImage: "ruler.fill", color: .orange, open: close),
         .init(id: "scan", title: Text(context.text("Scan")),
               detail: Text(context.text("Walk around a part and turn the photos into a model.")),
               systemImage: "camera.viewfinder", color: .blue, open: close),
         .init(id: "live", title: Text(context.text("Live Activity")),
               detail: Text(context.text("A print's progress on the Lock Screen and in the Dynamic Island.")),
               systemImage: "platter.filled.bottom.iphone", color: .green)]
    }
}
