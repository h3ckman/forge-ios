// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension PresentationsEntries {
    static let sheets = GalleryEntry(
        id: "native.sheets", name: "Sheets", summary: "A card over the page for a short task or a supporting view.",
        group: .presentations, layer: .native,
        variants: [Variant("task", "Task sheet"), Variant("detents", "Medium & large"),
                   Variant("canvas", "Over a canvas"), Variant("height", "Fitted height"),
                   Variant("keyboard", "Custom detent with a keyboard"), Variant("scrolls", "Scrolls first")],
        states: [.full],
        controls: [.textLength, .toggle("zoom", "Grow from the button", true), .toggle("indicator", "Drag indicator", true),
                   .toggle("behind", "Touch the page behind", true)],
        rules: [8, 15, 16, 17, 18, 21, 24, 38],
        builtFrom: [".sheet(isPresented:)", ".presentationDetents", "Picker", ".pickerStyle(.inline)", ".buttonStyle(.plain)", ".presentationDragIndicator", "CustomPresentationDetent",
                    ".presentationContentInteraction(.scrolls)", "@FocusState",
                    ".presentationBackgroundInteraction", "NavigationStack", "Button(role: .close)", "Button(role: .confirm)",
                    ".dismissalConfirmationDialog", ".interactiveDismissDisabled", "zoomSource / zoomTransition (ForgeUI)"],
        usedIn: ["Add Printer", "Rename model", "Filament picker", "Print settings on the plate"],
        whenToUse: "A short task with a clear end, such as adding a printer, or a view that supports the page behind it, such as picking a filament or tuning print settings over the plate. A custom detent just tall enough for one field and its keyboard. A long list that scrolls before the sheet resizes.",
        whenNotToUse: "A quick choice (a menu), a message (an alert), a second sheet over a sheet (push inside it instead, rule 15), or content that deserves its own page.",
        motion: "Grows out of the button that opened it and shrinks back into it; without a source it rises from the bottom. Detents follow the finger and snap. With Reduce Motion it fades.",
        snippet: """
        .sheet(isPresented: $addsPrinter) {
            AddPrinterSheet()
                .presentationDetents([.medium, .large])
                .navigationTransition(.zoom(sourceID: "add", in: namespace))
        }
        """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true
    ) { context in
        SheetsStage(context: context)
    }
}

private struct SheetsStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Namespace private var namespace
    @State private var presented = false
    @State private var detent: PresentationDetent = .medium
    @State private var angle = Angle.zero

    var body: some View {
        page
            .sheet(isPresented: $presented) {
                sheet
                    .presentationDragIndicator(indicator)
                    .presentationsZoom(from: "sheet", in: namespace, context.flag("zoom"))
            }
            .onAppear { if presentsOnAppear { presented = true } }
    }

    @ViewBuilder private var page: some View {
        switch context.variant {
        case "canvas":
            NavigationStack {
                Button {
                    angle += .degrees(45)
                } label: {
                    PresentationsEntries.PlateCanvas(model: Samples.models[0], angle: angle)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(context.id("canvas"))
                    .navigationTitle(context.text("Plate"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            Button {
                                presented = true
                            } label: {
                                Label(context.text("Print Settings"), systemImage: "slider.horizontal.3")
                            }
                            .zoomSource(id: "sheet", in: namespace)
                            .accessibilityIdentifier(context.id("open"))
                        }
                    }
            }
        default:
            NavigationStack {
                List {
                    Section(context.text("Recent")) {
                        PresentationsEntries.ModelRows(context: context)
                    }
                }
                .navigationTitle(context.text(context.variant == "task" ? "Printers" : "Library"))
                .stickyBar(.bottom) {
                    PresentationsEntries.BottomButton(title: triggerTitle, systemImage: triggerSymbol, id: context.id("open")) {
                        presented = true
                    }
                    .zoomSource(id: "sheet", in: namespace)
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.bottom, Tokens.Spacing.s)
                }
            }
        }
    }

    /// A resizable sheet keeps its grabber, also when its content scrolls first: VoiceOver
    /// resizes the sheet through it.
    private var indicator: Visibility {
        context.flag("indicator") ? .visible : .hidden
    }

    private var triggerTitle: String {
        switch context.variant {
        case "task": context.text("Add Printer")
        case "detents": context.text("Filament")
        case "keyboard": context.text("Rename")
        case "scrolls": context.text("Choose a Model")
        default: context.text("Printer Status")
        }
    }

    private var triggerSymbol: String {
        switch context.variant {
        case "task": "plus"
        case "detents": "circle.circle"
        case "keyboard": "pencil"
        case "scrolls": "cube"
        default: "printer"
        }
    }

    private var behind: PresentationBackgroundInteraction {
        context.flag("behind") ? .enabled(upThrough: .medium) : .automatic
    }

    @ViewBuilder private var sheet: some View {
        switch context.variant {
        case "detents":
            FilamentSheet(context: context)
                .presentationDetents([.medium, .large], selection: $detent)
                .presentationBackgroundInteraction(behind)
        case "canvas":
            PrintSettingsSheet(context: context)
                .presentationDetents([.fraction(0.3), .medium, .large], selection: $detent)
                .presentationBackgroundInteraction(behind)
                .interactiveDismissDisabled()
        case "height":
            FittedStatusSheet(context: context)
        case "keyboard":
            RenameSheet(context: context)
                .presentationDetents([.custom(OneFieldDetent.self), .large])
        case "scrolls":
            ModelPickerSheet(context: context)
                .presentationDetents([.medium, .large])
                .presentationContentInteraction(.scrolls)
        default:
            AddPrinterSheet(context: context)
        }
    }
}

/// A task sheet: X leading, centered title, a check that stays gray until the form is valid and
/// changed (rules 16, 17), a pushed step with the back circle (rule 18), and a question before
/// changes are thrown away (rule 21).
private struct AddPrinterSheet: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var connector = "Moonraker"
    @State private var address = ""
    @State private var confirmsDiscard = false

    private enum Step: Hashable { case address }

    private var changed: Bool { !name.isEmpty || !address.isEmpty || connector != "Moonraker" }
    private var valid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(context.text("Name"), text: $name, prompt: Text(context.text("Ender 3 Pro")))
                        .accessibilityIdentifier(context.id("name"))
                    Picker(context.text("Connection"), selection: $connector) {
                        ForEach(["Moonraker", "OctoPrint", "Export"], id: \.self) { Text(context.text($0)).tag($0) }
                    }
                    .accessibilityIdentifier(context.id("connector"))
                } footer: {
                    Text(context.text("The check fills once the printer has a name."))
                }
                Section {
                    NavigationLink(value: Step.address) {
                        LabeledContent(context.text("Address"), value: address.isEmpty ? context.text("Not set") : address)
                    }
                    .accessibilityIdentifier(context.id("address"))
                }
            }
            .navigationDestination(for: Step.self) { _ in AddressStep(context: context, address: $address) }
            .navigationTitle(context.text("Add Printer"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) {
                        if changed { confirmsDiscard = true } else { dismiss() }
                    }
                    .accessibilityIdentifier(context.id("close"))
                    .confirmationDialog(Text(context.text("Discard this printer?")), isPresented: $confirmsDiscard,
                                        titleVisibility: .visible) {
                        Button(context.text("Discard Changes"), role: .destructive) { dismiss() }
                        Button(context.text("Keep Editing"), role: .cancel) {}
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { dismiss() }
                        .disabled(!(valid && changed))
                        .accessibilityIdentifier(context.id("save"))
                }
            }
        }
        .dismissalConfirmationDialog(Text(context.text("Discard this printer?")), shouldPresent: changed) {
            Button(context.text("Discard Changes"), role: .destructive) {}
        }
    }
}

private struct AddressStep: View {
    let context: EntryContext
    @Binding var address: String

    var body: some View {
        Form {
            Section {
                TextField(context.text("Address"), text: $address, prompt: Text(verbatim: "ender.local"))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .accessibilityIdentifier(context.id("address-field"))
            } footer: {
                Text(context.text("The printer's name or address on your network."))
            }
        }
        .navigationTitle(context.text("Address"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A browse sheet: large title, the close button where iOS puts it (rule 16), at a medium detent that pulls to large.
private struct FilamentSheet: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss
    @State private var picked = Samples.filaments[0].id

    var body: some View {
        NavigationStack {
            List {
                Picker(selection: $picked) {
                    ForEach(Samples.filaments) { filament in
                        HStack(spacing: Tokens.Spacing.m) {
                            Circle().fill(filament.color)
                                .overlay(Circle().strokeBorder(.secondary.opacity(0.4), lineWidth: 1))
                                .frame(width: Tokens.Size.statusDot * 2.4, height: Tokens.Size.statusDot * 2.4)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                                Text(context.text(filament.name)).foregroundStyle(.primary)
                                Text("\(context.text(filament.material)) · \(Int(filament.remaining * 100)) %")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tag(filament.id)
                        .accessibilityIdentifier(context.id("filament-\(filament.id)"))
                    }
                } label: {
                    Text(context.text("Filament"))
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            .navigationTitle(context.text("Filament"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier(context.id("close"))
                }
            }
        }
    }
}

/// A sheet that stays over the plate: it can't be swiped away, and the plate behind stays
/// touchable up to the medium detent. Settings push inside it (rule 15).
private struct PrintSettingsSheet: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss
    @State private var layer = 0.2
    @State private var infill = 15.0
    @State private var supports = false

    private enum Step: Hashable { case layerHeight }

    var body: some View {
        NavigationStack {
            List {
                NavigationLink(value: Step.layerHeight) {
                    LabeledContent(context.text("Layer height"), value: "\(layer.formatted()) mm")
                }
                .accessibilityIdentifier(context.id("layer"))
                LabeledContent(context.text("Infill")) {
                    Slider(value: $infill, in: 0...100, step: 5) { Text(context.text("Infill")) }
                        .frame(maxWidth: Tokens.Size.inspectorWidth / 2)
                        .accessibilityIdentifier(context.id("infill"))
                }
                Toggle(isOn: $supports) {
                    Text(context.text("Supports"))
                    Text(context.text("For parts that hang over nothing."))
                }
                .accessibilityIdentifier(context.id("supports"))
            }
            .navigationDestination(for: Step.self) { _ in layerHeightPage }
            .navigationTitle(context.text("Print Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier(context.id("close"))
                }
            }
        }
    }

    private var layerHeightPage: some View {
        Form {
            Picker(context.text("Layer height"), selection: $layer) {
                ForEach([0.12, 0.16, 0.2, 0.28], id: \.self) { Text("\($0, specifier: "%.2f") mm").tag($0) }
            }
            .pickerStyle(.inline)
        }
        .navigationTitle(context.text("Layer height"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A sheet exactly as tall as its content: a `.height` detent measured from the content, so it
/// still fits at the largest text sizes.
private struct FittedStatusSheet: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 320

    private var printer: Samples.Printer { Samples.printers[0] }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            HStack(spacing: Tokens.Spacing.m) {
                IconTile(systemImage: printer.systemImage, color: printer.color)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(printer.name)).font(.headline)
                    Text("\(context.text("Printing")) · \(Int(printer.progress * 100)) %")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            ProgressView(value: printer.progress) {
                Text(context.text(printer.job ?? ""))
            } currentValueLabel: {
                Text("\(context.text("Time left")): \(printer.minutesLeft ?? 0) min")
            }
            VStack(spacing: Tokens.Spacing.s) {
                PresentationsEntries.BottomButton(title: context.text("Pause"), systemImage: "pause.fill", id: context.id("pause")) {
                    dismiss()
                }
                PresentationsEntries.BottomButton(title: context.text("Not Now"), systemImage: "xmark", prominent: false,
                                                  id: context.id("not-now")) {
                    dismiss()
                }
            }
        }
        .padding(Tokens.Spacing.l)
        .padding(.top, Tokens.Spacing.s)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents([.height(height)])
    }
}

/// Tall enough for one field and its footer above the keyboard: a share of the screen, never
/// less than the field needs at large text sizes.
private struct OneFieldDetent: CustomPresentationDetent {
    static func height(in context: Context) -> CGFloat? {
        max(context.maxDetentValue * 0.3, Tokens.Size.hitTarget * 5)
    }
}

/// One field at a custom detent; the field takes focus as the sheet appears, so the keyboard
/// rises with it (not under snapshots, which can't draw a keyboard).
private struct RenameSheet: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @FocusState private var focused: Bool
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(context.text("Name"), text: $name)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit { dismiss() }
                        .accessibilityIdentifier(context.id("rename-field"))
                } footer: {
                    Text(context.text("The file keeps its name; Thingforge shows this one."))
                }
            }
            .navigationTitle(context.text("Rename Model"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier(context.id("close"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { dismiss() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || name == context.text(Samples.models[0].name))
                        .accessibilityIdentifier(context.id("save"))
                }
            }
        }
        .onAppear {
            name = context.text(Samples.models[0].name)
            if !isSnapshot { focused = true }
        }
    }
}

/// A long list in a sheet: a drag scrolls the list before it resizes the sheet; the grabber
/// still resizes it.
private struct ModelPickerSheet: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(ListSamples.items(24)) { item in
                Button {
                    dismiss()
                } label: {
                    ListsModelRow(item: item, context: context)
                }
                .foregroundStyle(.primary)
            }
            .navigationTitle(context.text("Choose a Model"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier(context.id("close"))
                }
            }
        }
    }
}
