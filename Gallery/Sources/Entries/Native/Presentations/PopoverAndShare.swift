// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension PresentationsEntries {
    static let popover = GalleryEntry(
        id: "native.popover", name: "Popover",
        summary: "Quick settings that grow from their button; on iPhone it adapts.",
        group: .presentations, layer: .native,
        variants: [Variant("adaptive", "Adapts on iPhone"), Variant("popover", "Popover everywhere"), Variant("form", "With a form")],
        states: [.full],
        controls: [.textLength],
        rules: [3, 21, 25, 38],
        builtFrom: [".popover(isPresented:arrowEdge:)", ".presentationDetents([.height(_:)])", ".presentationDragIndicator",
                    ".onGeometryChange(for:of:action:)", ".presentationCompactAdaptation(.popover)",
                    "Toggle", "Form", "Stepper", "Picker"],
        usedIn: ["Printer quick settings", "Rule chips in the Gallery"],
        whenToUse: "A few quick controls or a short explanation tied to one button, where the page should stay in view.",
        whenNotToUse: "A task with several steps or a long list (a sheet), or a single choice from a list (a menu). Keeping it a popover on iPhone (the Popover everywhere and form variants) departs from the HIG, which uses a sheet in compact windows.",
        motion: "Grows out of its button without dimming the page, and shrinks back into it. Adapted to a sheet on iPhone, it rises. With Reduce Motion it fades.",
        snippet: """
        Button("Quick Settings", systemImage: "slider.horizontal.3") { showsSettings = true }
            .popover(isPresented: $showsSettings) {
                QuickSettings()
                    .presentationDetents([.height(contentHeight)])
                    .presentationDragIndicator(.visible)
            }
        """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true
    ) { context in
        PopoverStage(context: context)
    }

    static let shareSheet = GalleryEntry(
        id: "native.share-sheet", name: "Share sheet",
        summary: "Sends a model file or a link anywhere, with a preview of what's going.",
        group: .presentations, layer: .native,
        variants: [Variant("toolbar", "In a toolbar"), Variant("button", "As a button"), Variant("link", "A link with a message")],
        states: [.full, .loading, .disabled],
        controls: [.textLength],
        rules: [22, 23, 24, 36],
        builtFrom: ["ShareLink(item:subject:message:preview:)", "SharePreview", "ToolbarItem"],
        usedIn: ["Model detail", "Print history", "The Gallery's stage"],
        whenToUse: "Sending a model, G-code or a link out of Thingforge: to Files, AirDrop, Messages or another slicer.",
        whenNotToUse: "Moving things inside Thingforge (Open on the Plate, Send to Printer are actions of their own).",
        motion: "On iPhone it rises as a sheet at a medium detent; on iPad it grows out of the Share button as a popover. With Reduce Motion it fades.",
        snippet: """
        ShareLink(item: modelFile,
                  preview: SharePreview("Calibration cube", image: Image(systemName: "cube.fill")))
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        ShareStage(context: context)
    }
}

private struct PopoverStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var presented = false
    @State private var presentedOnAppear = false
    @State private var settingsHeight: CGFloat = 200
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var light = true
    @State private var fan = false
    @State private var speed = 100
    @State private var flow = 100
    @State private var fanMode = "Auto"

    private var printer: Samples.Printer { Samples.printers[0] }

    private var headerLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.xs))
                                     : AnyLayout(HStackLayout())
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent(context.text("Nozzle"), value: "\(printer.nozzle) °C")
                    LabeledContent(context.text("Bed"), value: "\(printer.bed) °C")
                    LabeledContent(context.text("Time left"), value: "\(printer.minutesLeft ?? 0) min")
                } header: {
                    // The button goes under the words at the accessibility sizes; `AnyLayout`
                    // keeps it, the popover's anchor, the same view as the layout changes.
                    headerLayout {
                        Text(context.text("Printing"))
                        if !typeSize.isAccessibilitySize { Spacer() }
                        Button {
                            presented = true
                        } label: {
                            Label(context.text("Quick Settings"), systemImage: "slider.horizontal.3")
                        }
                        .buttonStyle(.borderless)
                        .textCase(nil)
                        .accessibilityIdentifier(context.id("open"))
                        .popover(isPresented: $presented, arrowEdge: .top) {
                            // The popover takes its environment from the section header it hangs
                            // from, whose words are secondary; its rows start again from the label
                            // color, so they read as live controls.
                            quickSettings.foregroundStyle(Color.primary)
                        }
                        .task { await presentOnceAnchored() }
                    }
                }
            }
            .navigationTitle(context.text(printer.name))
            .navigationSubtitle("\(context.text("Printing")) · \(Int(printer.progress * 100)) %")
        }
    }

    /// Presents from the button's own task, which runs once the button is in the window: on
    /// iPad a popover asked for before its anchor is in a window has nothing to grow from. Once
    /// only, so scrolling the header back doesn't reopen it.
    private func presentOnceAnchored() async {
        guard presentsOnAppear, !presentedOnAppear else { return }
        await Task.yield()
        guard !Task.isCancelled else { return }
        presentedOnAppear = true
        presented = true
    }

    @ViewBuilder private var quickSettings: some View {
        let content = VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            Toggle(isOn: $light) {
                Label(context.text("Light"), systemImage: "lightbulb")
                Text(context.text("The light in the enclosure."))
            }
            .accessibilityIdentifier(context.id("light"))
            Toggle(isOn: $fan) {
                Label(context.text("Fan"), systemImage: "fan")
                Text(context.text("Cools each layer as it prints."))
            }
            .accessibilityIdentifier(context.id("fan"))
        }
        .padding(Tokens.Spacing.l)
        .frame(idealWidth: Tokens.Size.inspectorWidth)

        if context.variant == "form" {
            tuneForm.presentationCompactAdaptation(.popover)
        } else if context.variant == "popover" {
            content.presentationCompactAdaptation(.popover)
        } else {
            // Adapted to a sheet on iPhone: as tall as the controls, with its grabber, and able to
            // grow to full height where the largest text sizes need more room.
            content
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { settingsHeight = $0 }
                .presentationDetents([.height(settingsHeight), .large])
                .presentationDragIndicator(.visible)
        }
    }
}

extension PopoverStage {
    /// A small form in a popover: it needs a size of its own, since a form fills what it's given.
    var tuneForm: some View {
        Form {
            Section {
                Stepper(value: $speed, in: 50...200, step: 5) {
                    LabeledContent(context.text("Speed"), value: "\(speed) %")
                }
                .accessibilityIdentifier(context.id("speed"))
                Stepper(value: $flow, in: 80...120) {
                    LabeledContent(context.text("Flow"), value: "\(flow) %")
                }
                .accessibilityIdentifier(context.id("flow"))
            } footer: {
                Text(context.text("Changes apply from the next layer."))
            }
            Section {
                Picker(context.text("Part fan"), selection: $fanMode) {
                    ForEach(["Auto", "Off", "Full"], id: \.self) { Text(context.text($0)).tag($0) }
                }
                .accessibilityIdentifier(context.id("fan-mode"))
            }
        }
        .frame(minWidth: Tokens.Size.inspectorWidth, minHeight: Tokens.Size.inspectorWidth)
    }
}

private struct ShareStage: View {
    let context: EntryContext

    private var model: Samples.Model { Samples.models[2] }
    private var disabled: Bool { context.state == .disabled }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Tokens.Spacing.l) {
                    IconTile(systemImage: model.systemImage, color: model.color, size: .large)
                    Text(context.text(model.name)).font(.title2.bold())
                    Text("\(context.text(model.author)) · \(model.license)").foregroundStyle(.secondary)
                    Text("\(context.text(model.material)) · \(model.grams) g · \(model.minutes) min")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Tokens.Spacing.xxl)
            }
            .navigationTitle(context.text(model.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if context.variant != "button" {
                    ToolbarItem(placement: .primaryAction) {
                        shareLink { Label(context.text("Share"), systemImage: "square.and.arrow.up") }
                            .disabled(disabled)
                            .accessibilityIdentifier(context.id("share"))
                    }
                }
            }
            .stickyBar(.bottom) {
                if context.variant == "button" {
                    VStack(spacing: Tokens.Spacing.s) {
                        PresentationsEntries.BottomButton(title: context.text("Open on the Plate"),
                                                          systemImage: "square.grid.3x3.middle.filled", id: context.id("open")) {}
                        shareLink {
                            Label(context.text("Share Model"), systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                        }
                        .controlSize(.large)
                        .buttonStyle(.glass)
                        .disabled(disabled)
                        .accessibilityIdentifier(context.id("share"))
                    }
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.bottom, Tokens.Spacing.s)
                }
            }
        }
    }

    /// While the file is being prepared, a spinner stands where the Share button will be (rule 22).
    @ViewBuilder private func shareLink(@ViewBuilder label: () -> some View) -> some View {
        if context.state == .loading {
            ProgressView()
                .accessibilityLabel(Text(context.text("Preparing the file")))
                .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
        } else {
            readyLink(label: label)
        }
    }

    @ViewBuilder private func readyLink(@ViewBuilder label: () -> some View) -> some View {
        let preview = SharePreview(context.text(model.name), image: Image(systemName: model.systemImage))
        if context.variant == "link" {
            ShareLink(item: Self.link, subject: Text(context.text(model.name)),
                      message: Text(context.text("Printed in PLA at 0.2 mm.")), preview: preview, label: label)
        } else {
            ShareLink(item: Self.file, preview: preview, label: label)
        }
    }

    /// A made-up page for the link variant, on the domain reserved for examples.
    private static let link = URL(string: "https://example.com/models/calibration-cube")!

    /// A real file to share: a 20 mm cube as ASCII STL, written once to the temporary folder.
    private static let file: URL = {
        let url = URL.temporaryDirectory.appending(path: "Calibration cube.stl")
        let s = 20.0
        let corners: [(Double, Double, Double)] = [(0, 0, 0), (s, 0, 0), (s, s, 0), (0, s, 0), (0, 0, s), (s, 0, s), (s, s, s), (0, s, s)]
        let faces: [((Double, Double, Double), [Int])] = [
            ((0, 0, -1), [0, 2, 1, 0, 3, 2]), ((0, 0, 1), [4, 5, 6, 4, 6, 7]),
            ((0, -1, 0), [0, 1, 5, 0, 5, 4]), ((0, 1, 0), [3, 7, 6, 3, 6, 2]),
            ((-1, 0, 0), [0, 4, 7, 0, 7, 3]), ((1, 0, 0), [1, 2, 6, 1, 6, 5]),
        ]
        var stl = "solid calibration_cube\n"
        for (normal, indices) in faces {
            for triangle in stride(from: 0, to: indices.count, by: 3) {
                stl += "  facet normal \(normal.0) \(normal.1) \(normal.2)\n    outer loop\n"
                for index in indices[triangle..<triangle + 3] {
                    let c = corners[index]
                    stl += "      vertex \(c.0) \(c.1) \(c.2)\n"
                }
                stl += "    endloop\n  endfacet\n"
            }
        }
        stl += "endsolid calibration_cube\n"
        try? stl.write(to: url, atomically: true, encoding: .utf8)
        return url
    }()
}
