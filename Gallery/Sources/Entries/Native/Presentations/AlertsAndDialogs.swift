// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension PresentationsEntries {
    static let alerts = GalleryEntry(
        id: "native.alerts", name: "Alerts",
        summary: "Stops everything for something that needs an answer now.",
        group: .presentations, layer: .native,
        variants: [Variant("two", "Cancel and action"), Variant("one", "One button"), Variant("destructive", "Destructive"),
                   Variant("text-field", "With a text field"), Variant("error", "From an error"),
                   Variant("three", "Three buttons")],
        states: [.full],
        controls: [.textLength, .toggle("message", "Message", true)],
        rules: [21, 24, 30],
        builtFrom: [".alert(_:isPresented:actions:message:)", ".alert(error:actions:message:)", "Button(role: .cancel)",
                    "Button(role: .destructive)", "TextField", ".keyboardShortcut(.defaultAction)"],
        usedIn: ["Send to Printer", "Rename model", "Upload failures"],
        whenToUse: "A question or a failure that needs an answer before anything else: sending a print, a name for a copy, a file the printer refused. Three buttons when there are two real answers and Cancel, like saving changes before leaving the plate; they stack.",
        whenNotToUse: "Choosing between actions from a button (a confirmation dialog), news that needs no answer (a banner or the page itself), or anything with more than a field and a few buttons.",
        motion: "Fades in, settling from a touch larger, and dims the page; the chosen button highlights as it fades out. With Reduce Motion it only fades.",
        snippet: """
        .alert("Send to Ender 3 Pro?", isPresented: $confirmsSend) {
            Button("Cancel", role: .cancel) {}
            Button("Send") { send() }
        } message: {
            Text("Printing starts as soon as the bed is hot.")
        }
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        AlertsStage(context: context)
    }

    static let confirmationDialogs = GalleryEntry(
        id: "native.confirmation-dialogs", name: "Confirmation dialogs",
        summary: "Asks before you lose something, growing from the button you pressed.",
        group: .presentations, layer: .native,
        variants: [Variant("stop", "Stop print"), Variant("choices", "Several actions"), Variant("toolbar", "From a toolbar button"),
                   Variant("long", "Long message with Cancel")],
        states: [.full],
        controls: [.textLength, .toggle("title", "Show title", true), .toggle("message", "Message", true)],
        rules: [19, 21, 24, 30],
        builtFrom: [".confirmationDialog(_:isPresented:titleVisibility:actions:message:)", "Button(role: .destructive)",
                    "Button(role: .cancel)"],
        usedIn: ["Stop print", "Delete a model", "Export G-code", "Discard changes"],
        whenToUse: "Before stopping a print, deleting or discarding, and to pick between a few actions on one thing. Attach it to the button that started it (rule 21).",
        whenNotToUse: "A failure or a question that needs typing (an alert), or a long list of options (a menu or a sheet).",
        motion: "Grows out of its button as a small glass panel and dims the page lightly; it shrinks back into the button. With Reduce Motion it fades in place.",
        snippet: """
        Button("Stop", systemImage: "stop.fill", role: .destructive) { confirmsStop = true }
            .confirmationDialog("Stop print?", isPresented: $confirmsStop, titleVisibility: .visible) {
                Button("Stop Print", role: .destructive) { stop() }
                Button("Keep Printing", role: .cancel) {}
            } message: {
                Text("The part stays on the bed. This can't be undone.")
            }
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        ConfirmationDialogsStage(context: context)
    }
}

/// An upload the printer refused, as an error the alert reads its words from.
private struct UploadFailure: LocalizedError {
    let title: String
    let suggestion: String
    var errorDescription: String? { title }
    var recoverySuggestion: String? { suggestion }
}

private struct AlertsStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var presented = false
    @State private var failure: UploadFailure?
    @State private var name = ""

    private var model: Samples.Model { Samples.models[0] }
    private var printer: Samples.Printer { Samples.printers[0] }
    private var showsMessage: Bool { context.flag("message") }

    var body: some View {
        NavigationStack {
            List {
                Section(context.text("Recent")) {
                    PresentationsEntries.ModelRows(context: context, count: 4)
                }
            }
            .navigationTitle(context.text("Library"))
            .stickyBar(.bottom) {
                PresentationsEntries.BottomButton(title: triggerTitle, systemImage: triggerSymbol, id: context.id("open")) {
                    present()
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.s)
            }
        }
        .alert(Text(title), isPresented: $presented) {
            actions
        } message: {
            if showsMessage { Text(message) }
        }
        .alert(error: $failure) { _ in
            Button(context.text("Try Again")) {}
            Button(context.text("Cancel"), role: .cancel) {}
        } message: { failure in
            if showsMessage { Text(failure.suggestion) }
        }
        .onAppear { if presentsOnAppear { present() } }
    }

    private func present() {
        if context.variant == "error" {
            failure = UploadFailure(title: context.text("The printer didn't accept the file"),
                                    suggestion: context.text("Check that the printer is on and connected, then try again."))
        } else {
            name = context.text(model.name)
            presented = true
        }
    }

    private var triggerTitle: String {
        switch context.variant {
        case "one": context.text("Finish Print")
        case "destructive": context.text("Delete")
        case "text-field": context.text("Rename")
        case "three": context.text("Close the Plate")
        default: context.text("Send to Printer")
        }
    }

    private var triggerSymbol: String {
        switch context.variant {
        case "one": "checkmark.circle"
        case "destructive": "trash"
        case "text-field": "pencil"
        case "three": "xmark"
        default: "paperplane"
        }
    }

    private var title: String {
        switch context.variant {
        case "one": context.text("Print finished")
        case "destructive": context.text("Delete \(model.name)?")
        case "text-field": context.text("Rename Model")
        case "three": context.text("Save changes to the plate?")
        default: context.text("Send to \(printer.name)?")
        }
    }

    private var message: String {
        switch context.variant {
        case "one": context.text("\(model.name) finished on \(printer.name) in \(model.minutes) minutes.")
        case "destructive": context.text("Its prints and slices are deleted too. This can't be undone.")
        case "text-field": context.text("The file keeps its name; Thingforge shows this one.")
        case "three": context.text("You moved and scaled two models since the last save.")
        default: context.text("Printing starts as soon as the bed is hot.")
        }
    }

    @ViewBuilder private var actions: some View {
        switch context.variant {
        case "one":
            Button(context.text("OK")) {}
                .accessibilityIdentifier(context.id("ok"))
        case "destructive":
            Button(context.text("Delete"), role: .destructive) {}
                .accessibilityIdentifier(context.id("delete"))
            Button(context.text("Cancel"), role: .cancel) {}
        case "text-field":
            TextField(context.text("Name"), text: $name)
                .accessibilityIdentifier(context.id("name"))
            Button(context.text("Rename")) {}
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityIdentifier(context.id("rename"))
            Button(context.text("Cancel"), role: .cancel) {}
        case "three":
            Button(context.text("Save")) {}
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier(context.id("save"))
            Button(context.text("Don't Save"), role: .destructive) {}
                .accessibilityIdentifier(context.id("dont-save"))
            Button(context.text("Cancel"), role: .cancel) {}
        default:
            Button(context.text("Cancel"), role: .cancel) {}
            Button(context.text("Send")) {}
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier(context.id("send"))
        }
    }
}

private struct ConfirmationDialogsStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var presented = false
    @State private var presentedOnAppear = false

    private var printer: Samples.Printer { Samples.printers[0] }
    private var model: Samples.Model { Samples.models[0] }
    private var titleVisibility: Visibility { context.flag("title") ? .visible : .hidden }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: Tokens.Spacing.m) {
                        IconTile(systemImage: printer.systemImage, color: printer.color)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(printer.job ?? "")).font(.headline)
                            Text("\(context.text("Time left")): \(printer.minutesLeft ?? 0) min")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    ProgressView(value: printer.progress)
                        .accessibilityLabel(Text(context.text("Printing")))
                }
                Section {
                    LabeledContent(context.text("Nozzle"), value: "\(printer.nozzle) °C")
                    LabeledContent(context.text("Bed"), value: "\(printer.bed) °C")
                }
                if context.variant == "stop" {
                    Section { stopRow }
                }
            }
            .navigationTitle(context.text(printer.name))
            .navigationSubtitle("\(context.text("Printing")) · \(Int(printer.progress * 100)) %")
            .toolbar {
                if context.variant == "toolbar" {
                    // In the bottom toolbar, clear of a sheet's rounded corners.
                    ToolbarItem(placement: .bottomBar) {
                        Button(role: .destructive) {
                            presented = true
                        } label: {
                            Label(context.text("Delete"), systemImage: "trash")
                        }
                        .accessibilityIdentifier(context.id("open"))
                        .task { await presentOnceAnchored() }
                        .confirmationDialog(Text(context.text("Delete \(model.name)?")), isPresented: $presented,
                                            titleVisibility: titleVisibility) {
                            Button(context.text("Delete Model"), role: .destructive) {}
                            Button(context.text("Cancel"), role: .cancel) {}
                        } message: {
                            if context.flag("message") { Text(context.text("Its prints and slices are deleted too.")) }
                        }
                    }
                }
            }
            .stickyBar(.bottom) {
                if context.variant != "toolbar" {
                    bottomButtons
                        .padding(.horizontal, Tokens.Spacing.l)
                        .padding(.bottom, Tokens.Spacing.s)
                }
            }
        }
        .onAppear { if presentsOnAppear && context.variant != "stop" && context.variant != "toolbar" { presented = true } }
    }

    /// Stop sits in the list, away from the filled Pause at the bottom, so its dialog grows over
    /// the plain page rather than over the tinted button.
    private var stopRow: some View {
        Button(role: .destructive) {
            presented = true
        } label: {
            Label(context.text("Stop"), systemImage: "stop.fill")
        }
        .accessibilityIdentifier(context.id("open"))
        .confirmationDialog(Text(context.text("Stop print?")), isPresented: $presented, titleVisibility: titleVisibility) {
            Button(context.text("Stop Print"), role: .destructive) {}
            Button(context.text("Keep Printing"), role: .cancel) {}
        } message: {
            if context.flag("message") {
                Text(context.text("\(printer.job ?? "") is \(Int(printer.progress * 100)) % done. The part stays on the bed; stopping can't be undone."))
            }
        }
        .task { await presentOnceAnchored() }
    }

    /// Presents from its button's own task, which runs once the button is in the window: a dialog
    /// asked for before its anchor is in a window has nothing to grow from, and on iPad shows
    /// centered instead. Once only, so the button coming back doesn't reopen it.
    private func presentOnceAnchored() async {
        guard presentsOnAppear, !presentedOnAppear else { return }
        await Task.yield()
        guard !Task.isCancelled else { return }
        presentedOnAppear = true
        presented = true
    }

    @ViewBuilder private var bottomButtons: some View {
        if context.variant == "long" {
            PresentationsEntries.BottomButton(title: context.text("Forget Printer"), systemImage: "trash", prominent: false,
                                              id: context.id("open")) {
                presented = true
            }
            .confirmationDialog(Text(context.text("Forget \(printer.name)?")), isPresented: $presented, titleVisibility: titleVisibility) {
                Button(context.text("Forget Printer"), role: .destructive) {}
                Button(context.text("Cancel"), role: .cancel) {}
                    .accessibilityIdentifier(context.id("cancel"))
            } message: {
                if context.flag("message") {
                    Text(context.text("Thingforge forgets its address and its key in the Keychain. Its print history and slices stay in the projects folder, and the printer keeps printing whatever it's printing now. To use it again, add it again from the Printer tab.",
                                      long: "Thingforge forgets its address, its connector settings and its key in the Keychain on this iPhone and on your other devices. Its print history and slices stay in the projects folder, and the printer keeps printing whatever it's printing now. To use it again, add it again from the Printer tab."))
                }
            }
        } else if context.variant == "choices" {
            PresentationsEntries.BottomButton(title: context.text("Export G-code"), systemImage: "square.and.arrow.up.on.square",
                                              id: context.id("open")) {
                presented = true
            }
            .confirmationDialog(Text(context.text("Export G-code")), isPresented: $presented, titleVisibility: titleVisibility) {
                Button(context.text("Save to Files")) {}
                Button(context.text("Send to Printer")) {}
                Button(context.text("Share")) {}
                Button(context.text("Cancel"), role: .cancel) {}
            } message: {
                if context.flag("message") { Text(context.text("tower.3mf, sliced for \(printer.name).")) }
            }
        } else {
            PresentationsEntries.BottomButton(title: context.text("Pause"), systemImage: "pause.fill", id: context.id("pause")) {}
        }
    }
}
