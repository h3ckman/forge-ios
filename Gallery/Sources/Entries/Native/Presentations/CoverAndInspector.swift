// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension PresentationsEntries {
    static let fullScreenCover = GalleryEntry(
        id: "native.full-screen-cover", name: "Full-screen cover",
        summary: "Takes over the whole screen for an editor or a capture, with its own way out.",
        group: .presentations, layer: .native,
        variants: [Variant("editor", "Editor"), Variant("capture", "Capture")],
        states: [.full],
        controls: [.textLength, .toggle("zoom", "Grow from the button", true)],
        rules: [7, 15, 16, 24, 38],
        builtFrom: [".fullScreenCover(isPresented:)", "NavigationStack", "Button(role: .close)", ".toolbar",
                    "zoomSource / zoomTransition (ForgeUI)"],
        usedIn: ["The plate", "Object Capture", "Measure"],
        whenToUse: "An editor or a capture flow that needs every point of the screen and has its own Close: the plate, scanning an object.",
        whenNotToUse: "Forms and settings (a sheet keeps the page behind in view), or anything someone should be able to swipe away.",
        motion: "Grows out of the button that opened it, or slides up over everything, tab bar included; Close reverses it. With Reduce Motion it fades.",
        snippet: """
        .fullScreenCover(isPresented: $editsPlate) {
            PlateEditor()
        }
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        CoverStage(context: context)
    }

    static let inspector = GalleryEntry(
        id: "native.inspector", name: "Inspector",
        summary: "Settings for the selected thing: a trailing column on iPad, a sheet on iPhone.",
        group: .presentations, layer: .native,
        variants: [Variant("column", "Column width"), Variant("detents", "Sheet detents on iPhone"), Variant("default", "System width"),
                   Variant("sections", "Many sections")],
        states: [.full, .empty, .disabled],
        controls: [.textLength],
        rules: [3, 15, 22, 25, 33],
        builtFrom: [".inspector(isPresented:)", ".inspectorColumnWidth(min:ideal:max:)", ".presentationDetents",
                    ".presentationBackgroundInteraction", "Form", "DisclosureGroup(_:isExpanded:content:)", "ContentUnavailableView", "adaptivePanel (ForgeUI)"],
        usedIn: ["The plate", "The Gallery's Controls"],
        whenToUse: "Editing the selected model, print or printer beside the content in wide windows, while the content stays in view.",
        whenNotToUse: "A task with an end (a sheet), or navigation (a split view's columns).",
        motion: "Slides in from the trailing edge and the content narrows to make room; on iPhone it rises as a sheet. With Reduce Motion it fades.",
        snippet: """
        .inspector(isPresented: $showsInspector) {
            ModelSettings()
                .inspectorColumnWidth(ideal: Tokens.Size.inspectorWidth)
        }
        """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true
    ) { context in
        InspectorStage(context: context)
    }
}

private struct CoverStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Namespace private var namespace
    @State private var presented = false

    private var model: Samples.Model { Samples.models[2] }
    private var capture: Bool { context.variant == "capture" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Tokens.Spacing.l) {
                    IconTile(systemImage: model.systemImage, color: model.color, size: .large)
                    Text(context.text(model.name)).font(.title2.bold())
                    Text("\(context.text(model.material)) · \(model.grams) g · \(model.minutes) min")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Tokens.Spacing.xxl)
            }
            .navigationTitle(context.text(capture ? "Create" : "Library"))
            .navigationBarTitleDisplayMode(.inline)
            .stickyBar(.bottom) {
                PresentationsEntries.BottomButton(title: context.text(capture ? "Scan an Object" : "Open on the Plate"),
                                                  systemImage: capture ? "camera.viewfinder" : "square.grid.3x3.middle.filled",
                                                  id: context.id("open")) {
                    presented = true
                }
                .zoomSource(id: "cover", in: namespace)
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.s)
            }
        }
        .fullScreenCover(isPresented: $presented) {
            Group {
                if capture { CaptureCover(context: context) } else { EditorCover(context: context, model: model) }
            }
            .presentationsZoom(from: "cover", in: namespace, context.flag("zoom"))
        }
        .onAppear { if presentsOnAppear { presented = true } }
    }
}

/// The plate as a takeover: X leading, its title, and its tools in the bottom toolbar.
private struct EditorCover: View {
    let context: EntryContext
    let model: Samples.Model
    @Environment(\.dismiss) private var dismiss
    @State private var angle = Angle.zero

    var body: some View {
        NavigationStack {
            PresentationsEntries.PlateCanvas(model: model, angle: angle)
                .navigationTitle(context.text("Plate"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                            .accessibilityIdentifier(context.id("close"))
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            dismiss()
                        } label: {
                            Label(context.text("Slice"), systemImage: "square.stack.3d.up")
                        }
                        .buttonStyle(.glassProminent).tint(.accentFill)
                        .accessibilityIdentifier(context.id("slice"))
                    }
                    ToolbarItemGroup(placement: .bottomBar) {
                        Button {
                            angle += .degrees(45)
                        } label: {
                            Label(context.text("Rotate"), systemImage: "rotate.right")
                        }
                        .accessibilityIdentifier(context.id("rotate"))
                        Button {} label: { Label(context.text("Scale"), systemImage: "arrow.up.left.and.arrow.down.right") }
                        Button {} label: { Label(context.text("Measure"), systemImage: "ruler") }
                    }
                }
        }
    }
}

/// A capture flow as a takeover: dark, with Close and the shutter as its only controls.
private struct CaptureCover: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss
    @State private var shots = 0

    var body: some View {
        NavigationStack {
            ZStack {
                Rectangle().fill(.black).ignoresSafeArea()
                Image(systemName: "viewfinder")
                    .font(.system(.largeTitle))
                    .imageScale(.large)
                    .foregroundStyle(.white.opacity(0.6))
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: Tokens.Spacing.m) {
                    Text(context.text("Walk slowly around the object.")).foregroundStyle(.white)
                    Button {
                        shots += 1
                    } label: {
                        Label(context.text("Capture"), systemImage: "circle.inset.filled")
                            .labelStyle(.iconOnly)
                            .font(.largeTitle)
                            .frame(width: Tokens.Size.hitTarget * 1.6, height: Tokens.Size.hitTarget * 1.6)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .sensoryFeedback(.impact(weight: .light), trigger: shots)
                    .accessibilityIdentifier(context.id("shutter"))
                    Text("\(shots) / 40").font(.footnote.monospacedDigit()).foregroundStyle(.white.opacity(0.8))
                }
                .padding(.bottom, Tokens.Spacing.xl)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier(context.id("close"))
                }
            }
            .navigationTitle(context.text("Scan"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .environment(\.colorScheme, .dark)
    }
}

private struct InspectorStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var presented = false
    @State private var scale = 100.0
    @State private var material = "PLA"
    @State private var supports = true
    @State private var copies = 1
    @State private var x = 110.0
    @State private var y = 110.0
    @State private var rotation = 0
    @State private var brim = false
    @State private var notes = ""
    @State private var placementOpen = true
    @State private var notesOpen = false

    private var model: Samples.Model { Samples.models[0] }

    var body: some View {
        NavigationStack {
            PresentationsEntries.PlateCanvas(model: model)
                .scaleEffect(scale / 100)
                .navigationTitle(context.text("Plate"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            presented.toggle()
                        } label: {
                            Label(context.text("Inspector"), systemImage: "sidebar.trailing")
                        }
                        .accessibilityIdentifier(context.id("toggle"))
                    }
                }
                .inspector(isPresented: $presented) {
                    sized(inspectorContent)
                }
        }
        .onAppear { if presentsOnAppear { presented = true } }
    }

    /// On iPhone the inspector is a sheet that rests at medium, keeps the plate in view and
    /// shows its grabber (SWIFTUI-55); on iPad the presentation modifiers have no effect.
    @ViewBuilder private func sized(_ content: some View) -> some View {
        let sheet = content
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        switch context.variant {
        case "column":
            sheet.inspectorColumnWidth(min: Tokens.Size.inspectorWidth * 0.85, ideal: Tokens.Size.inspectorWidth,
                                       max: Tokens.Size.inspectorWidth * 1.4)
        case "detents":
            sheet.presentationBackgroundInteraction(.enabled(upThrough: .medium))
        default:
            sheet
        }
    }

    /// Nothing selected: the inspector says so instead of showing empty fields (rule 22).
    @ViewBuilder private var inspectorContent: some View {
        if context.state == .empty {
            ContentUnavailableView {
                Label(context.text("No Selection"), systemImage: "cursorarrow.rays")
            } description: {
                Text(context.text("Select a model on the plate to change it."))
            }
        } else if context.variant == "sections" {
            sections.disabled(context.state == .disabled)
        } else {
            settings.disabled(context.state == .disabled)
        }
    }

    private var lockedFooter: String? {
        context.state == .disabled ? context.text("The plate is printing, so its settings are locked until it's done.") : nil
    }

    /// A longer inspector: sections that fold, so the ones in use stay near the top.
    private var sections: some View {
        Form {
            if let lockedFooter {
                Section { Label(lockedFooter, systemImage: "lock.fill").foregroundStyle(.secondary) }
            }
            Section {
                LabeledContent(context.text("Model"), value: context.text(model.name))
                Picker(context.text("Material"), selection: $material) {
                    ForEach(["PLA", "PETG", "TPU", "ASA"], id: \.self) { Text(context.text($0)).tag($0) }
                }
            }
            Section {
                DisclosureGroup(context.text("Placement"), isExpanded: $placementOpen) {
                    LabeledContent(context.text("X")) { Text("\(Int(x)) mm").monospacedDigit() }
                        .accessibilityHidden(true)
                    Slider(value: $x, in: 0...220) { Text(context.text("X")) }
                        .accessibilityValue(Text("\(Int(x)) millimeters"))
                    LabeledContent(context.text("Y")) { Text("\(Int(y)) mm").monospacedDigit() }
                        .accessibilityHidden(true)
                    Slider(value: $y, in: 0...220) { Text(context.text("Y")) }
                        .accessibilityValue(Text("\(Int(y)) millimeters"))
                    Picker(context.text("Rotation"), selection: $rotation) {
                        ForEach([0, 90, 180, 270], id: \.self) { Text("\($0)°").tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            Section(context.text("Size")) {
                LabeledContent(context.text("Scale")) { Text("\(Int(scale)) %").monospacedDigit() }
                    .accessibilityHidden(true)
                Slider(value: $scale, in: 50...150, step: 5) { Text(context.text("Scale")) }
                    .accessibilityValue(Text(scale / 100, format: .percent))
                    .accessibilityIdentifier(context.id("scale"))
                Stepper(value: $copies, in: 1...12) {
                    LabeledContent(context.text("Copies"), value: "\(copies)")
                }
            }
            Section {
                Toggle(context.text("Supports"), isOn: $supports)
                    .accessibilityIdentifier(context.id("supports"))
                Toggle(context.text("Brim"), isOn: $brim)
            } header: {
                Text(context.text("Adhesion"))
            } footer: {
                Text(context.text("Supports hold up overhangs. A brim helps the first layer stick."))
            }
            Section {
                DisclosureGroup(context.text("Notes"), isExpanded: $notesOpen) {
                    TextField(context.text("Notes"), text: $notes, prompt: Text(context.text("For this plate only")), axis: .vertical)
                }
            }
        }
        .navigationTitle(context.text("Inspector"))
    }

    private var settings: some View {
        Form {
            if let lockedFooter {
                Section { Label(lockedFooter, systemImage: "lock.fill").foregroundStyle(.secondary) }
            }
            Section {
                LabeledContent(context.text("Model"), value: context.text(model.name))
                Picker(context.text("Material"), selection: $material) {
                    ForEach(["PLA", "PETG", "TPU", "ASA"], id: \.self) { Text(context.text($0)).tag($0) }
                }
                .accessibilityIdentifier(context.id("material"))
            }
            Section(context.text("Size")) {
                LabeledContent(context.text("Scale")) {
                    Text("\(Int(scale)) %").monospacedDigit()
                }
                .accessibilityHidden(true)
                Slider(value: $scale, in: 50...150, step: 5) { Text(context.text("Scale")) }
                    .accessibilityValue(Text(scale / 100, format: .percent))
                    .accessibilityIdentifier(context.id("scale"))
                Stepper(value: $copies, in: 1...12) {
                    LabeledContent(context.text("Copies"), value: "\(copies)")
                }
                .accessibilityIdentifier(context.id("copies"))
            }
            Section {
                Toggle(context.text("Supports"), isOn: $supports)
                    .accessibilityIdentifier(context.id("supports"))
            } footer: {
                Text(context.text("Adds supports under parts that hang over nothing."))
            }
        }
        .navigationTitle(context.text("Inspector"))
    }
}
