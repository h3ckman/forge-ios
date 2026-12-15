// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

extension FlowPatternEntries {
    static let guides = GalleryEntry(
        id: "kit.guides", name: "Guides and Tutorials",
        summary: "Teaching at four levels: the app's onboarding, a page's intro card, coach marks over a screen, and tips in order.",
        group: .feedbackAndTeaching, layer: .pattern, status: .needsReview,
        variants: [
            Variant("app", "App: Onboarding", note: "Pick what you want to do: each choice adds its own step, and every step can wait."),
            Variant("page", "Page: Intro Card", note: "The Printer tab before there's a printer: one card, one action, and an X."),
            Variant("overlay", "Overlay: Coach Marks", note: "A spotlight walks through the plate editor, one stop at a time."),
            Variant("tip", "Tip: In Order", note: "The same editor, taught by TipKit: each tool's tip waits for the one before."),
        ],
        states: [.full],
        controls: [
            .textLength,
            .count("features", "Intro features", 0...3, initial: 2),
            .toggle("secondary", "Intro's second action", true),
        ],
        rules: [17, 18, 23, 24, 26, 27, 36, 39, 42, 46],
        builtFrom: ["WelcomePager", "ChoiceList", "IntroCard", ".spotlight(_:isPresented:nextTitle:doneTitle:)", ".spotlightTarget",
                    "TipGroup(.ordered)", ".popoverTip", ".interactiveDismissDisabled", "GlassEffectContainer",
                    ".buttonStyle(.glass)"],
        usedIn: ["First launch", "Each tab's first run", "New features", "The plate editor's first use"],
        whenToUse: """
            Pick the smallest level that does the job (forge D-49). The app level once, at the first launch, to ask \
            what someone wants to do and set up only that (forge D-36). The page level where a page is empty or new \
            and one action fills it. The overlay level for a screen that's new and dense, as a short tour. The tip \
            level for the controls themselves, one at a time, as they're needed.
            """,
        whenNotToUse: """
            Two levels at once on the same screen, a tour when one tip would do, onboarding that blocks the app \
            behind steps that could wait, or teaching what the screen should say plainly.
            """,
        motion: """
            Onboarding slides its pages and fills its progress row; a choice adds its step without a jump. The intro \
            card's parts rise in once and the card fades as it closes. Coach marks fade in and move their hole from \
            stop to stop at the kit's pace. Tips are TipKit's own. With Reduce Motion everything fades or appears.
            """,
        snippet: """
            WelcomePager(pages: pages(for: goals), position: $page, backTitle: Text("Back"), nextTitle: Text("Next"),
                         doneTitle: Text("Get Started"), skipTitle: Text("Set Up Later")) { finish() } extra: { id in
                if id == "goals" { ChoiceList(goalChoices, selection: $goals) }
            }
            IntroCard(title: Text("Add Your Printer"), systemImage: "printer.fill", color: .orange,
                      primary: FlowAction(Text("Set Up a Printer"), systemImage: "plus") { adds = true })
            editor.spotlight(stops, isPresented: $touring, nextTitle: Text("Next"), doneTitle: Text("Done"))
            """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        GuidesStage(context: context)
    }
}

private struct GuidesStage: View {
    let context: EntryContext

    var body: some View {
        switch context.variant {
        case "page": IntroCardGuide(context: context)
        case "overlay": PlateEditorGuide(context: context, level: .overlay)
        case "tip": PlateEditorGuide(context: context, level: .tips)
        default: OnboardingGuide(context: context)
        }
    }
}

// MARK: - App: onboarding with branches

private struct OnboardingGuide: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var presented = false
    @State private var finished: [String]?

    var body: some View {
        NavigationStack {
            List {
                if let finished {
                    Section {
                        if finished.isEmpty {
                            Text(context.text("Nothing set up yet: every tab still works, and asks when it needs something."))
                                .foregroundStyle(.secondary)
                        }
                        ForEach(Samples.Flows.goals.filter { finished.contains($0.id) }) { goal in
                            Label {
                                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                                    Text(context.text(goal.title))
                                    Text(context.text(Samples.Flows.goalSteps[goal.id]?.title ?? ""))
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            } icon: {
                                IconTile(systemImage: goal.systemImage, color: goal.color, size: .small)
                            }
                        }
                    } header: {
                        Text(context.text("Set up at the welcome"))
                    }
                } else {
                    ContentUnavailableView(context.text("A First Launch"), systemImage: "sparkles",
                                           description: Text(context.text("The welcome asks what you want to do, then sets up only that.")))
                }
            }
            .navigationTitle(context.text("Thingforge"))
            .stickyBar(.bottom) {
                PresentationsEntries.BottomButton(title: context.text(finished == nil ? "Show the Welcome" : "Show the Welcome Again"),
                                                  systemImage: "sparkles", id: context.id("present")) {
                    presented = true
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.s)
            }
        }
        .sheet(isPresented: $presented) {
            Onboarding(context: context) { goals in
                finished = goals
                presented = false
            }
            .interactiveDismissDisabled()
        }
        .onAppear { if presentsOnAppear { presented = true } }
    }
}

/// The welcome's pages: hello, the question, one step per answer, then privacy. Choosing an
/// answer adds its step after the question; un-choosing drops it.
private struct Onboarding: View {
    let context: EntryContext
    let done: ([String]) -> Void
    @State private var page: String?
    @State private var goals: Set<String> = []
    @State private var found: [Samples.Printer] = []
    @State private var pickedPrinter: String?
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGallerySnapshot) private var isSnapshot

    private var chosen: [Samples.Flows.Feature] { Samples.Flows.goals.filter { goals.contains($0.id) } }

    private var pages: [WelcomePager<AnyView>.Page] {
        var pages: [WelcomePager<AnyView>.Page] = [
            .init(id: "welcome", hero: .init(systemImages: ["printer.fill", "cube.fill", "wand.and.stars"], color: .orange),
                  title: Text(context.text("Welcome to Thingforge")),
                  message: Text(context.text("Print, scan and make parts.")),
                  features: Samples.Flows.welcome.map { $0.feature(context) }),
            .init(id: "goals", title: Text(context.text("What Do You Want to Do First?")),
                  message: Text(context.text("Pick any. Each adds one short step, and you can skip it.")),
                  canContinue: !goals.isEmpty),
        ]
        for goal in chosen {
            guard let step = Samples.Flows.goalSteps[goal.id] else { continue }
            pages.append(.init(id: "step-\(goal.id)", hero: .init(systemImage: step.systemImage, color: step.color),
                               title: Text(context.text(step.title)), message: Text(context.text(step.detail)),
                               note: goal.id == "scan"
                                   ? WhatsNewSheet.Note(Text(context.text("Photos and scans stay on this iPhone.")), systemImage: "hand.raised.fill")
                                   : nil,
                               isSkippable: true))
        }
        pages.append(.init(id: "privacy", hero: .init(systemImage: "hand.raised.fill", color: .indigo),
                           title: Text(context.text("Yours, on This iPhone")),
                           message: Text(context.text("Models, scans and printers stay here. Nothing is sent anywhere unless you connect it.")),
                           note: WhatsNewSheet.Note(Text(context.text("You can change any of this later in Settings.")),
                                                    systemImage: "gearshape")))
        return pages
    }

    var body: some View {
        WelcomePager(pages: pages, position: $page, backTitle: Text(context.text("Back")), nextTitle: Text(context.text("Next")),
                     doneTitle: Text(context.text("Get Started")), skipTitle: Text(context.text("Set Up Later"))) {
            done(chosen.map(\.id))
        } extra: { id in
            AnyView(extra(id))
        }
    }

    @ViewBuilder private func extra(_ id: String) -> some View {
        switch id {
        case "goals":
            ChoiceList(Samples.Flows.goals.map { goal in
                ChoiceList<String>.Choice(goal.id, title: Text(context.text(goal.title)), detail: Text(context.text(goal.detail)),
                                          systemImage: goal.systemImage, color: goal.color)
            }, selection: $goals)
        case "step-print":
            printerSearch
        case "step-discover":
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                ForEach(["Printables", "Thingiverse", "MakerWorld"], id: \.self) { source in
                    Toggle(isOn: .constant(source != "MakerWorld")) { Text(verbatim: source) }
                }
            }
            .padding(Tokens.Spacing.l)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
        case "step-make":
            Picker(context.text("Units"), selection: .constant("mm")) {
                Text(context.text("Millimeters")).tag("mm")
                Text(context.text("Inches")).tag("in")
            }
            .pickerStyle(.segmented)
        default:
            EmptyView()
        }
    }

    /// The print step's own content: printers found on the network, as they turn up.
    private var printerSearch: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(found) { printer in
                Button { pickedPrinter = printer.id } label: {
                    HStack(spacing: Tokens.Spacing.m) {
                        IconTile(systemImage: printer.systemImage, color: printer.color, size: .small)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(printer.name))
                            Text(verbatim: printer.connector).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: pickedPrinter == printer.id ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(pickedPrinter == printer.id ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                            .contentTransition(.symbolEffect(.replace))
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, Tokens.Spacing.l)
                    .frame(minHeight: Tokens.Size.hitTarget + Tokens.Spacing.m)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(pickedPrinter == printer.id ? [.isButton, .isSelected] : .isButton)
                .transition(.opacity)
                Divider().padding(.leading, Tokens.Spacing.l)
            }
            HStack(spacing: Tokens.Spacing.s) {
                if found.count < 2 { ProgressView() }
                Text(context.text(found.count < 2 ? "Looking on this network…" : "Found \(found.count) printers"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(Tokens.Spacing.l)
        }
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
        .paced(.forge(), value: found.count)
        .task {
            let candidates = [Samples.printers[1], Samples.printers[2]]
            guard !isSnapshot else {
                found = candidates
                return
            }
            for printer in candidates where !found.contains(printer) {
                try? await Task.sleep(for: .seconds(max(motion.duration(Tokens.Motion.Duration.slow * 3), 0.3)))
                guard !Task.isCancelled else { return }
                found.append(printer)
            }
        }
    }
}

// MARK: - Page: the intro card

private struct IntroCardGuide: View {
    let context: EntryContext
    @State private var showsCard = true
    @State private var outcome: String?

    private static let features: [Samples.Flows.Feature] = [
        .init(id: "live", title: "Live status", detail: "Temperatures, progress and time left, at a glance.",
              systemImage: "gauge.with.dots.needle.67percent", color: .green),
        .init(id: "camera", title: "The camera", detail: "Watch the first layer from the couch.",
              systemImage: "video.fill", color: .blue),
        .init(id: "notify", title: "Done, on your wrist", detail: "A notification when it finishes or needs you.",
              systemImage: "bell.badge.fill", color: .red),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Tokens.Spacing.l) {
                    if showsCard {
                        IntroCard(title: Text(context.text("Add Your Printer", long: "Add the printer on your desk")),
                                  message: Text(context.text("See what it's doing and send it prints, from anywhere at home.")),
                                  systemImage: "printer.fill", color: .orange,
                                  features: Self.features.prefix(context.count("features")).map { $0.feature(context) },
                                  primary: FlowAction(Text(context.text("Set Up a Printer")), systemImage: "plus") {
                                      outcome = context.text("Add Printer would open here.")
                                  },
                                  secondary: context.flag("secondary")
                                      ? FlowAction(Text(context.text("Export G-code Instead"))) {
                                          outcome = context.text("Export works with no printer at all.")
                                      }
                                      : nil,
                                  closeTitle: Text(context.text("Close")),
                                  onClose: { showsCard = false })
                            .transition(.opacity)
                            .accessibilityIdentifier(context.id("intro"))
                    }
                    if let outcome {
                        Label(outcome, systemImage: "info.circle")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                        Text(context.text("Recent Prints"))
                            .textRole(.header)
                            .font(.title3.bold())
                            .accessibilityAddTraits(.isHeader)
                        ContentUnavailableView(context.text("No Prints Yet"), systemImage: "square.stack.3d.up",
                                               description: Text(context.text("Prints from any printer show here.")))
                            .frame(maxWidth: .infinity)
                            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
                    }
                    if !showsCard {
                        Button { showsCard = true } label: {
                            Label(context.text("Show the Intro Again"), systemImage: "arrow.counterclockwise")
                        }
                        .actionButton(.secondary)
                        .accessibilityIdentifier(context.id("again"))
                    }
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .paced(.forge(), value: showsCard)
            }
            .background(Backdrop.groupedBackground)
            .navigationTitle(context.text("Printer"))
        }
    }
}

// MARK: - Overlay and tip: the plate editor

private enum GuideLevel { case overlay, tips }

/// Teaches the move tool.
private struct MoveToolTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.kit.guides.move" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "arrow.up.and.down.and.arrow.left.and.right") }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// Teaches the printer picker.
private struct PlatePrinterTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.kit.guides.printer" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "printer") }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// Teaches Slice.
private struct PlateSliceTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.kit.guides.slice" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "square.stack.3d.up") }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

private struct PlateEditorGuide: View {
    let context: EntryContext
    let level: GuideLevel
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @State private var touring = true
    @State private var ending: SpotlightEnding?
    @State private var tool = "move"
    @State private var printer = Samples.printers[0].id
    @State private var group: TipGroup?

    private var move: MoveToolTip {
        MoveToolTip(titleText: context.text("Move a part"), messageText: context.text("Drag it on the plate, or nudge it with the arrows."))
    }

    private var printerTip: PlatePrinterTip {
        PlatePrinterTip(titleText: context.text("Pick the printer"), messageText: context.text("The plate and settings follow it."))
    }

    private var slice: PlateSliceTip {
        PlateSliceTip(titleText: context.text("Slice when it looks right"),
                      messageText: context.text("You'll see the time and filament before anything prints."))
    }

    private var stops: [SpotlightStep] {
        [SpotlightStep(target: "printer", title: Text(context.text("Your printer")),
                       message: Text(context.text("The plate is sized for it. Switch printers here.")), systemImage: "printer"),
         SpotlightStep(target: "plate", title: Text(context.text("The plate")),
                       message: Text(context.text("Drag parts to place them. Pinch to zoom, two fingers to orbit.")),
                       systemImage: "square.grid.3x3", targetCornerRadius: Tokens.Radius.l),
         SpotlightStep(target: "tools", title: Text(context.text("Tools")),
                       message: Text(context.text("Move, rotate and scale the part you've picked.")),
                       systemImage: "wrench.and.screwdriver"),
         SpotlightStep(target: "slice", title: Text(context.text("Slice")),
                       message: Text(context.text("When it looks right, slice it and see the time and filament.")),
                       systemImage: "square.stack.3d.up")]
    }

    var body: some View {
        NavigationStack {
            editor
                .navigationTitle(context.text(Samples.models[3].name))
                .navigationBarTitleDisplayMode(.inline)
        }
        .task(id: context.variant) { await resetTips() }
    }

    private var editor: some View {
        PresentationsEntries.PlateCanvas(model: Samples.models[3])
            .overlay {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .padding(Tokens.Spacing.xxl)
                    .spotlightTarget("plate")
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .top) { printerPicker.padding(.top, Tokens.Spacing.s) }
            .overlay(alignment: .leading) { tools.padding(.leading, Tokens.Spacing.l) }
            .overlay(alignment: .bottom) { bottomBar }
            .spotlight(level == .overlay ? stops : [], isPresented: $touring, nextTitle: Text(context.text("Next")),
                       doneTitle: Text(context.text("Done"))) { ending = $0 }
    }

    private var printerPicker: some View {
        Menu {
            Picker(context.text("Printer"), selection: $printer) {
                ForEach(Samples.printers.prefix(4)) { Text(context.text($0.name)).tag($0.id) }
            }
        } label: {
            Label(context.text(Samples.printers.first { $0.id == printer }?.name ?? ""), systemImage: "printer")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, Tokens.Spacing.s)
                .frame(minHeight: Tokens.Size.hitTarget)
        }
        .buttonStyle(.glass)
        .spotlightTarget("printer")
        .popoverTip(level == .tips ? group?.currentTip as? PlatePrinterTip : nil, arrowEdge: .top)
        .onChange(of: printer) { printerTip.invalidate(reason: .actionPerformed) }
        .accessibilityIdentifier(context.id("printer"))
    }

    private var tools: some View {
        GlassEffectContainer {
            VStack(spacing: Tokens.Spacing.s) {
                toolButton("move", title: "Move", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                    .popoverTip(level == .tips ? group?.currentTip as? MoveToolTip : nil, arrowEdge: .leading)
                toolButton("rotate", title: "Rotate", systemImage: "rotate.3d")
                toolButton("scale", title: "Scale", systemImage: "arrow.up.left.and.arrow.down.right")
            }
        }
        .spotlightTarget("tools")
    }

    private func toolButton(_ id: String, title: String, systemImage: String) -> some View {
        Button {
            tool = id
            if id == "move" { move.invalidate(reason: .actionPerformed) }
        } label: {
            Label(context.text(title), systemImage: systemImage)
                .labelStyle(.iconOnly)
                .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .foregroundStyle(tool == id ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
        .accessibilityAddTraits(tool == id ? .isSelected : [])
        .accessibilityIdentifier(context.id(id))
    }

    private var bottomBar: some View {
        HStack(spacing: Tokens.Spacing.m) {
            Button {
                if level == .overlay {
                    ending = nil
                    touring = true
                } else {
                    Task { await resetTips() }
                }
            } label: {
                Label(context.text(level == .overlay ? "Start the Tour Again" : "Show the Tips Again"),
                      systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(.glass)
            .disabled(level == .overlay && touring)
            .accessibilityIdentifier(context.id("again"))
            Spacer(minLength: 0)
            Button { slice.invalidate(reason: .actionPerformed) } label: {
                Label(context.text("Slice"), systemImage: "square.stack.3d.up.fill")
                    .font(.headline)
                    .padding(.horizontal, Tokens.Spacing.s)
                    .frame(minHeight: Tokens.Size.hitTarget)
            }
            .buttonStyle(.glassProminent)
            .spotlightTarget("slice")
            .popoverTip(level == .tips ? group?.currentTip as? PlateSliceTip : nil, arrowEdge: .bottom)
            .accessibilityIdentifier(context.id("slice"))
        }
        .padding(Tokens.Spacing.l)
    }

    private func resetTips() async {
        guard level == .tips, !isThumbnail else { return }
        for tip in [move, printerTip, slice] as [any Tip] { await tip.resetEligibility() }
        group = TipGroup(.ordered) { move; printerTip; slice }
    }
}
