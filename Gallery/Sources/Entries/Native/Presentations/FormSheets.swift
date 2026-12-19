// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension PresentationsEntries {
    static let formSheets = GalleryEntry(
        id: "native.form-sheets", name: "Sheets with forms",
        summary: "A form in a sheet: create or edit one thing, then check or close.",
        group: .presentations, layer: .native,
        variants: [Variant("create", "Create"), Variant("edit", "Edit with changes"), Variant("steps", "Several steps")],
        states: [.full, .loading, .error],
        controls: [.textLength],
        rules: [8, 15, 16, 17, 18, 21, 22, 25],
        builtFrom: [".sheet(isPresented:)", "NavigationStack(path:)", "Form", "TextField", "Picker", "Stepper", "ColorPicker",
                    "Button(role: .close)", "Button(role: .confirm)", ".buttonStyle(.glassProminent)", ".tint(.accentFill)", ".dismissalConfirmationDialog",
                    ".interactiveDismissDisabled", "ViewThatFits"],
        usedIn: ["Add Filament", "Edit Printer", "Add Printer", "New Project"],
        whenToUse: "Creating or editing one thing: a filament, a printer, a project. X closes, the check saves and stays gray until the form is valid and changed (rule 17). A setup of a few steps pushes inside the sheet, with Back as a circle and Done on the last step (rule 18).",
        whenNotToUse: "Not a single field (a custom detent or an alert with a field), not settings that apply at once (a page), and never a second sheet over this one (rule 15).",
        motion: "Rises from the bottom, or grows from its button; steps push in from the trailing edge. Saving shows a spinner in the check's place. With Reduce Motion it fades.",
        snippet: """
        .sheet(isPresented: $addsFilament) {
            NavigationStack {
                Form { … }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button(role: .confirm) { save() }.disabled(!isValid || !hasChanges)
                        }
                    }
            }
        }
        """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true
    ) { context in
        FormSheetsStage(context: context)
    }
}

private struct FormSheetsStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var presented = false

    var body: some View {
        NavigationStack {
            List {
                Section(context.text(context.variant == "edit" ? "Printers" : "Filament")) {
                    if context.variant == "edit" {
                        ForEach(Samples.printers.prefix(3)) { printer in
                            Label {
                                Text(context.text(printer.name))
                            } icon: {
                                IconTile(systemImage: printer.systemImage, color: printer.color, size: .small)
                            }
                        }
                    } else {
                        ForEach(Samples.filaments.prefix(3)) { filament in
                            Label(context.text(filament.name), systemImage: "circle.circle.fill")
                        }
                    }
                }
            }
            .navigationTitle(context.text(context.variant == "edit" ? "Printer" : "Filament"))
            .stickyBar(.bottom) {
                PresentationsEntries.BottomButton(title: triggerTitle, systemImage: triggerSymbol, id: context.id("open")) {
                    presented = true
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.s)
            }
        }
        .sheet(isPresented: $presented) {
            switch context.variant {
            case "steps": SetupSheet(context: context)
            default: FilamentFormSheet(context: context, editing: context.variant == "edit")
            }
        }
        .onAppear { if presentsOnAppear { presented = true } }
    }

    private var triggerTitle: String {
        switch context.variant {
        case "edit": context.text("Edit Filament")
        case "steps": context.text("Set Up a Printer")
        default: context.text("Add Filament")
        }
    }

    private var triggerSymbol: String {
        switch context.variant {
        case "edit": "pencil"
        case "steps": "printer"
        default: "plus"
        }
    }
}

/// Create or edit a filament. While saving, a spinner stands in the check's place and the form
/// is locked (rule 22); a failed save says what happened and offers Retry, and keeps the form.
private struct FilamentFormSheet: View {
    let context: EntryContext
    let editing: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var material: String
    @State private var color: Color
    @State private var nozzle: Int
    @State private var dries = false
    @State private var retrying = false
    @State private var confirmsDiscard = false
    private let original: Samples.Filament?

    init(context: EntryContext, editing: Bool) {
        self.context = context
        self.editing = editing
        let filament = Samples.filaments[0]
        original = editing ? filament : nil
        _name = State(initialValue: editing ? context.text(filament.name) : "")
        _material = State(initialValue: filament.material)
        _color = State(initialValue: editing ? filament.color : .orange)
        _nozzle = State(initialValue: editing ? filament.nozzle + 5 : filament.nozzle)
    }

    private var saving: Bool { context.state == .loading || retrying }
    private var failed: Bool { context.state == .error && !retrying }
    private var valid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }
    private var changed: Bool {
        if let original { return nozzle != original.nozzle || name != context.text(original.name) || material != original.material || dries }
        return !name.isEmpty || dries
    }

    var body: some View {
        NavigationStack {
            Form {
                if failed {
                    Section {
                        Label(context.text("Couldn't save: the projects folder isn't available."), systemImage: "exclamationmark.triangle.fill")
                        Button(context.text("Retry")) { retrying = true }
                            .accessibilityIdentifier(context.id("retry"))
                    }
                }
                Section {
                    TextField(context.text("Name"), text: $name, prompt: Text(context.text("Ember Orange")))
                        .accessibilityIdentifier(context.id("name"))
                    Picker(context.text("Material"), selection: $material) {
                        ForEach(["PLA", "PETG", "TPU", "ASA"], id: \.self) { Text(context.text($0)).tag($0) }
                    }
                    ColorPicker(context.text("Color"), selection: $color, supportsOpacity: false)
                } footer: {
                    if !editing { Text(context.text("The check fills once the filament has a name.")) }
                }
                Section {
                    Stepper(value: $nozzle, in: 180...300, step: 5) {
                        // Beside the stepper's buttons there's room for the label and the value in
                        // one line at most sizes; at the largest the value goes under the label.
                        ViewThatFits(in: .horizontal) {
                            LabeledContent(context.text("Nozzle"), value: ListSamples.celsius(nozzle))
                            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                                Text(context.text("Nozzle"))
                                Text(ListSamples.celsius(nozzle)).foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .accessibilityIdentifier(context.id("nozzle"))
                    Toggle(isOn: $dries) {
                        Text(context.text("Dry before printing"))
                        Text(context.text("Reminds you to dry the spool when you pick it."))
                    }
                } header: {
                    Text(context.text("Printing"))
                }
            }
            .disabled(saving)
            .navigationTitle(editing ? context.text("Edit Filament") : context.text("New Filament"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) {
                        if changed { confirmsDiscard = true } else { dismiss() }
                    }
                    .disabled(saving)
                    .accessibilityIdentifier(context.id("close"))
                    .confirmationDialog(Text(context.text("Discard your changes?")), isPresented: $confirmsDiscard,
                                        titleVisibility: .visible) {
                        Button(context.text("Discard Changes"), role: .destructive) { dismiss() }
                        Button(context.text("Keep Editing"), role: .cancel) {}
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if saving {
                        ProgressView()
                            .accessibilityLabel(Text(context.text("Saving")))
                    } else {
                        Button(role: .confirm) { dismiss() }
                            .disabled(!(valid && changed))
                            .accessibilityIdentifier(context.id("save"))
                    }
                }
            }
            .task(id: retrying) {
                guard retrying else { return }
                try? await Task.sleep(for: .seconds(1.2))
                retrying = false
            }
        }
        .interactiveDismissDisabled(saving)
        .dismissalConfirmationDialog(Text(context.text("Discard your changes?")), shouldPresent: changed && !saving) {
            Button(context.text("Discard Changes"), role: .destructive) {}
        }
    }
}

/// A setup in steps, pushed inside one sheet (rule 15): Back is a circle and the last step says
/// Done (rule 18). A task's Next and Done fill as soon as the step is valid, changed or not
/// (rule 17), since a step opens on defaults that may already be right.
private struct SetupSheet: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss
    @State private var path: [Step] = []
    @State private var connector = "Moonraker"
    @State private var address = "ender.local"
    @State private var name = "Ender 3 Pro"

    private enum Step: Hashable { case address, name }

    /// Loading and failing happen on the address step, so those states open there.
    init(context: EntryContext) {
        self.context = context
        _path = State(initialValue: context.state == .full ? [] : [.address])
    }

    private var saving: Bool { context.state == .loading }
    private var failed: Bool { context.state == .error }

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                Picker(context.text("Connection"), selection: $connector) {
                    ForEach(["Moonraker", "OctoPrint", "Export"], id: \.self) { Text(context.text($0)).tag($0) }
                }
                .pickerStyle(.inline)
                .accessibilityIdentifier(context.id("connector"))
            }
            .navigationTitle(context.text("Step 1 of 3"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier(context.id("close"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(context.text("Next")) { path = [.address] }
                        .buttonStyle(.glassProminent).tint(.accentFill)
                        .accessibilityIdentifier(context.id("next"))
                }
            }
            .navigationDestination(for: Step.self) { step in
                switch step {
                case .address: addressStep
                case .name: nameStep
                }
            }
        }
    }

    private var addressStep: some View {
        Form {
            Section {
                TextField(context.text("Address"), text: $address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
            } footer: {
                Text(context.text("The printer's name or address on your network."))
            }
            if failed {
                Section {
                    Label(context.text("No printer answered at this address."), systemImage: "wifi.exclamationmark")
                    Button(context.text("Retry")) {}
                        .accessibilityIdentifier(context.id("retry"))
                }
            }
        }
        .navigationTitle(context.text("Step 2 of 3"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if saving {
                    ProgressView().accessibilityLabel(Text(context.text("Checking the connection")))
                } else {
                    Button(context.text("Next")) { path.append(.name) }
                        .buttonStyle(.glassProminent).tint(.accentFill)
                        .disabled(failed || address.isEmpty)
                }
            }
        }
    }

    private var nameStep: some View {
        Form {
            TextField(context.text("Name"), text: $name)
        }
        .navigationTitle(context.text("Step 3 of 3"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(context.text("Done")) { dismiss() }
                    .buttonStyle(.glassProminent).tint(.accentFill)
                    .disabled(name.isEmpty)
                    .accessibilityIdentifier(context.id("done"))
            }
        }
    }
}
