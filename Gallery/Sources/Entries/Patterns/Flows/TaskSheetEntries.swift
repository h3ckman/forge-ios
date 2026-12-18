// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FlowPatternEntries {
    static let taskSheet = GalleryEntry(
        id: "kit.task-sheet", name: "Task Sheet",
        summary: "Create or edit one thing: X, a centered title, and a check that stays gray until it's valid and changed.",
        group: .presentations, layer: .component, status: .needsReview,
        variants: [
            Variant("add-printer", "Add Printer"),
            Variant("edit-filament", "Edit Filament"),
            Variant("rename", "Rename", note: "One field at a medium detent; the keyboard comes up with it."),
        ],
        states: [.full, .loading, .error],
        controls: [
            .choice("detents", "Detents", ["Automatic", "Large", "Medium and Large"]),
            .toggle("changed", "Start with changes"),
            .textLength,
        ],
        rules: [15, 16, 17, 21, 22, 25, 43],
        builtFrom: ["TaskSheet", "NavigationStack", "Form", "Button(role: .close)", "Button(role: .confirm)",
                    ".confirmationDialog", ".dismissalConfirmationDialog", ".interactiveDismissDisabled",
                    ".presentationDetents", ".scrollDismissesKeyboard(.interactively)", "@FocusState"],
        usedIn: ["Add Printer", "Edit Filament", "Rename a project", "New Project"],
        whenToUse: """
            Creating or editing one thing in a sheet. The check fills with the tint only when the form is valid and \
            something changed; X with changes, or a swipe down, asks before discarding (rule 21). Saving puts a \
            spinner in the check's place; a failed save keeps the form, says what happened and offers Retry. Pick \
            detents for the form: medium for a field or two, large for a form that scrolls.
            """,
        whenNotToUse: """
            Settings that apply at once (a page), a choice with no form (a menu or a confirmation dialog), or a flow \
            of several decisions that each need a page (push steps inside the sheet, or use the welcome pager).
            """,
        motion: """
            The sheet rises and settles at its detent; the check cross-fades from gray to filled as the form becomes \
            valid. The discard dialog grows from the X. With Reduce Motion the sheet fades in.
            """,
        snippet: """
            .sheet(isPresented: $addsPrinter) {
                TaskSheet(title: Text("Add Printer"), isValid: isValid, hasChanges: hasChanges, isSaving: saving,
                          discardWords: .init(question: Text("Discard this printer?"),
                                              discard: Text("Discard"), keepEditing: Text("Keep Editing")),
                          onConfirm: save) {
                    Form { … }
                }
                .presentationDetents([.medium, .large])
            }
            """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        TaskSheetStage(context: context)
    }
}

private struct TaskSheetStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var presented = false
    @State private var saved: String?

    var body: some View {
        NavigationStack {
            List {
                if let saved {
                    Section {
                        Label(saved, systemImage: "checkmark.circle.fill")
                    }
                }
                Section(context.text(context.variant == "edit-filament" ? "Filament" : "Printers")) {
                    if context.variant == "edit-filament" {
                        ForEach(context.filaments.prefix(4)) { filament in
                            Label {
                                Text(context.text(filament.name))
                            } icon: {
                                Image(systemName: "circle.circle.fill").foregroundStyle(filament.color)
                            }
                        }
                    } else {
                        ForEach(context.printers.prefix(4)) { printer in
                            Label {
                                Text(context.text(printer.name))
                            } icon: {
                                IconTile(systemImage: printer.systemImage, color: printer.color, size: .small)
                            }
                        }
                    }
                }
            }
            .navigationTitle(context.text(context.variant == "edit-filament" ? "Spools" : "Printer"))
            .stickyBar(.bottom) {
                PresentationsEntries.BottomButton(title: trigger.title, systemImage: trigger.symbol, id: context.id("open")) {
                    presented = true
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.s)
            }
        }
        .sheet(isPresented: $presented) {
            TaskSheetForm(context: context) { saved = $0 }
                .presentationDetents(detents)
        }
        .onAppear { if presentsOnAppear { presented = true } }
    }

    private var trigger: (title: String, symbol: String) {
        switch context.variant {
        case "edit-filament": (context.text("Edit Filament"), "pencil")
        case "rename": (context.text("Rename Printer"), "character.cursor.ibeam")
        default: (context.text("Add Printer"), "plus")
        }
    }

    private var detents: Set<PresentationDetent> {
        switch context.choice("detents") {
        case "Large": [.large]
        case "Medium and Large": [.medium, .large]
        default: context.variant == "rename" ? [.medium] : [.large]
        }
    }
}

/// The form in the sheet. Saving takes a moment; the Error state opens on a failed first save.
private struct TaskSheetForm: View {
    let context: EntryContext
    let saved: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @FocusState private var focused: Bool

    @State private var name: String
    @State private var connector = "Moonraker"
    @State private var address: String
    @State private var material = "PLA"
    @State private var nozzle: Int
    @State private var dries = false
    @State private var saving: Bool
    @State private var failed: Bool
    @State private var attempts = 0

    private let original: (name: String, address: String, material: String, nozzle: Int)

    init(context: EntryContext, saved: @escaping (String) -> Void) {
        self.context = context
        self.saved = saved
        let filament = Samples.filaments[0]
        let printer = Samples.printers[0]
        let start: (name: String, address: String, material: String, nozzle: Int) = switch context.variant {
        case "edit-filament": (context.text(filament.name), "", filament.material, filament.nozzle)
        case "rename": (context.text(printer.name), "", "PLA", 0)
        default: ("", "", "PLA", 0)
        }
        original = start
        // The Error state opens on a save that has just failed: the form filled in, the message
        // and Retry above it, and the next save going through.
        let failedSave = context.state == .error
        let changed = context.flag("changed") || failedSave
        _name = State(initialValue: changed && context.variant != "edit-filament" ? context.text("Workshop Voron") : start.name)
        _address = State(initialValue: changed && context.variant == "add-printer" ? "voron.local" : start.address)
        _material = State(initialValue: start.material)
        _nozzle = State(initialValue: changed && context.variant == "edit-filament" ? start.nozzle + 5 : start.nozzle)
        _saving = State(initialValue: context.state == .loading)
        _failed = State(initialValue: failedSave)
        _attempts = State(initialValue: failedSave ? 1 : 0)
    }

    private var isValid: Bool {
        let named = !name.trimmingCharacters(in: .whitespaces).isEmpty
        switch context.variant {
        case "add-printer": return named && address.contains(".")
        default: return named
        }
    }

    private var hasChanges: Bool {
        name != original.name || address != original.address || material != original.material
            || nozzle != original.nozzle || dries
    }

    private var title: String {
        switch context.variant {
        case "edit-filament": context.text("Edit Filament")
        case "rename": context.text("Rename Printer")
        default: context.text("Add Printer")
        }
    }

    var body: some View {
        TaskSheet(title: Text(title), isValid: isValid, hasChanges: hasChanges, isSaving: saving,
                  discardWords: .init(question: Text(context.text("Discard your changes?")),
                                      discard: Text(context.text("Discard Changes")),
                                      keepEditing: Text(context.text("Keep Editing"))),
                  onConfirm: save) {
            Form {
                if failed {
                    Section {
                        Label(context.text("Couldn't save: the projects folder isn't available right now."),
                              systemImage: "exclamationmark.triangle.fill")
                            .symbolRenderingMode(.multicolor)
                        Button(context.text("Retry"), systemImage: "arrow.clockwise", action: save)
                            .accessibilityIdentifier(context.id("retry"))
                    }
                }
                switch context.variant {
                case "edit-filament": filamentFields
                case "rename": renameField
                default: printerFields
                }
            }
        }
        .task(id: saving) {
            guard saving else { return }
            try? await Task.sleep(for: .seconds(1.2))
            guard context.state != .loading else { return }
            saving = false
            if context.state == .error, attempts == 1 {
                failed = true
            } else {
                saved(context.text("Saved \(name)"))
                dismiss()
            }
        }
        .onAppear { if context.variant == "rename", !isSnapshot { focused = true } }
    }

    private func save() {
        attempts += 1
        failed = false
        saving = true
    }

    @ViewBuilder private var printerFields: some View {
        Section {
            TextField(context.text("Name"), text: $name, prompt: Text(context.text("Ender 3 Pro")))
                .accessibilityIdentifier(context.id("name"))
            Picker(context.text("Connection"), selection: $connector) {
                ForEach(["Moonraker", "OctoPrint", "Export Only"], id: \.self) { Text(context.text($0)).tag($0) }
            }
        } footer: {
            Text(context.text("The check fills once the printer has a name and an address."))
        }
        if connector != "Export Only" {
            Section {
                TextField(context.text("Address"), text: $address, prompt: Text(verbatim: "ender.local"))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .accessibilityIdentifier(context.id("address"))
            } header: {
                Text(context.text("Network"))
            } footer: {
                Text(context.text("A name on this network, or an address. Thingforge connects to it only from here."))
            }
        }
    }

    @ViewBuilder private var filamentFields: some View {
        Section {
            TextField(context.text("Name"), text: $name)
                .accessibilityIdentifier(context.id("name"))
            Picker(context.text("Material"), selection: $material) {
                ForEach(["PLA", "PETG", "TPU", "ASA"], id: \.self) { Text(context.text($0)).tag($0) }
            }
        }
        Section {
            Stepper(value: $nozzle, in: 180...300, step: 5) {
                LabeledContent(context.text("Nozzle"), value: context.temperature(Double(nozzle)))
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

    private var renameField: some View {
        Section {
            TextField(context.text("Name"), text: $name)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit { if isValid && hasChanges { save() } }
                .accessibilityIdentifier(context.id("name"))
        } footer: {
            Text(context.text("Shown on the Printer tab, in the Live Activity and in widgets."))
        }
    }
}
