// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FlowPatternEntries {
    static let nestedPresentations = GalleryEntry(
        id: "kit.nested-presentations", name: "Nested Presentations",
        summary: "Seven hops deep, from a page to an alert, each with its rule for how it closes.",
        group: .presentations, layer: .pattern, status: .needsReview,
        variants: [
            Variant("page", "From the Page", note: "Print… opens the sheet; follow the captions down to the alert."),
            Variant("step", "Into the Step", note: "The sheet opens with Slicing Settings already pushed."),
            Variant("popover", "Popover", note: "A popover on iPad; on iPhone a sheet at a medium detent."),
        ],
        states: [.full],
        controls: [
            .toggle("captions", "Show each hop's rule", true),
            .toggle("printing", "Printer is printing", true),
            .textLength,
        ],
        rules: [8, 15, 16, 17, 18, 19, 20, 21, 43],
        builtFrom: [".sheet", "TaskSheet", "NavigationStack", "NavigationLink(value:)", ".navigationDestination(for:)",
                    "TaskSheet(path:)", "Menu", "Picker in a Menu",
                    ".pickerStyle(.menu)", ".pickerStyle(.inline)", ".adaptivePopover(isPresented:)",
                    ".presentationCompactAdaptation", ".confirmationDialog", ".alert", ".dismissalConfirmationDialog",
                    ".zoomSource / .zoomTransition"],
        usedIn: ["Printer setup", "Slicing settings", "Export", "Send to printer"],
        whenToUse: """
            A task that goes deeper than one screen. Each hop closes its own way: the page with Back; the sheet with \
            X (asking first if anything changed) or a swipe; a pushed step with the back circle; a menu by choosing \
            or tapping outside; a popover by tapping outside on iPad or swiping its sheet down on iPhone; a \
            confirmation dialog with Cancel or a tap outside; an alert only with its buttons. Closing an outer hop \
            closes everything inside it.
            """,
        whenNotToUse: """
            A second sheet over a sheet: push a step inside it instead (rule 15). An alert for a choice that isn't \
            urgent (a confirmation dialog), or a confirmation dialog for something that can't be undone without \
            saying so.
            """,
        motion: """
            The sheet grows out of Print…; steps push from the trailing edge; the menu grows from its button and its \
            submenus slide over it; the popover grows from its row, or rises as a sheet; the dialog grows from the \
            button that asked; the alert fades and scales in. With Reduce Motion each fades.
            """,
        snippet: """
            .sheet(isPresented: $prints) {
                TaskSheet(title: Text("Print"), hasChanges: changed, discardWords: words, onConfirm: send, path: $path) {
                    Form { … NavigationLink("Slicing Settings", value: Step.settings) }
                        .navigationDestination(for: Step.self) { _ in SettingsStep() }
                }
            }
            // in the step:
            .toolbar { Menu("Options", systemImage: "ellipsis") { Picker(…).pickerStyle(.menu) … } }
            row.adaptivePopover(isPresented: $choosesSpool) { SpoolList() }
            button.confirmationDialog("Unload Ember Orange?", isPresented: $unloads) { … }
            .alert("Can't Unload While Printing", isPresented: $blocked) { Button("OK") {} }
            """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        NestedPresentationStage(context: context)
    }
}

/// A hop's caption: where it is in the chain and how it closes.
private struct HopCaption: View {
    let context: EntryContext
    let number: Int
    let name: String
    let closes: String

    var body: some View {
        if context.flag("captions") {
            Label {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text("Hop \(number) of 7 · \(name)"))
                        .textRole(.header)
                        .font(.subheadline.weight(.semibold))
                    Text(context.text(closes))
                        .textRole(.caption)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "\(number).circle.fill")
                    .foregroundStyle(.tint)
            }
            // The number beside the words, above them at the accessibility sizes.
            .labelStyle(.feature)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(context.id("hop-\(number)"))
        }
    }
}

private struct NestedPresentationStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Namespace private var zoom
    @State private var prints = false
    @State private var sent: String?

    var body: some View {
        NavigationStack {
            List {
                if context.flag("captions") {
                    Section {
                        HopCaption(context: context, number: 1, name: context.text("Page"),
                                   closes: "Back, or the edge swipe. Print… opens the next hop.")
                    }
                }
                if let sent {
                    Section { Label(sent, systemImage: "checkmark.circle.fill") }
                }
                Section {
                    KitEntries.ModelArt(model: Samples.models[1])
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                        .listRowInsets(EdgeInsets())
                }
                Section(context.text("Details")) {
                    LabeledContent(context.text("Material"), value: Samples.models[1].material)
                    LabeledContent(context.text("Weight"), value: "\(Samples.models[1].grams) g")
                    LabeledContent(context.text("License"), value: Samples.models[1].license)
                }
            }
            .navigationTitle(context.text(Samples.models[1].name))
            .stickyBar(.bottom) {
                PresentationsEntries.BottomButton(title: context.text("Print…"), systemImage: "printer", id: context.id("print")) {
                    prints = true
                }
                .zoomSource(id: "print", in: zoom)
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.s)
            }
        }
        .sheet(isPresented: $prints) {
            PrintSheet(context: context) { sent = $0 }
                .zoomTransition(from: "print", in: zoom)
        }
        .onAppear { if presentsOnAppear { presentOnAppear() } }
    }

    /// The popover variant opens on the sheet already in place, so the popover, the hop it's
    /// about, can present at once instead of waiting for the sheet to finish rising.
    private func presentOnAppear() {
        var transaction = Transaction()
        transaction.disablesAnimations = context.variant == "popover"
        withTransaction(transaction) { prints = true }
    }
}

/// Hop 2: the sheet with its own navigation.
private struct PrintSheet: View {
    let context: EntryContext
    let sent: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var printer = Samples.printers[0].id
    @State private var copies = 1
    @State private var path: NavigationPath
    @State private var settings = PrintSettings()

    private enum Step: Hashable { case settings }

    init(context: EntryContext, sent: @escaping (String) -> Void) {
        self.context = context
        self.sent = sent
        _path = State(initialValue: NavigationPath(context.variant == "page" ? [Step]() : [Step.settings]))
    }

    private var hasChanges: Bool { printer != Samples.printers[0].id || copies != 1 || settings != PrintSettings() }

    var body: some View {
        TaskSheet(title: Text(context.text("Print")), hasChanges: hasChanges,
                  discardWords: .init(question: Text(context.text("Discard these print settings?")),
                                      discard: Text(context.text("Discard")),
                                      keepEditing: Text(context.text("Keep Editing"))),
                  onConfirm: {
                      sent(context.text("Sent to \(Samples.printers.first { $0.id == printer }?.name ?? "")"))
                      dismiss()
                  }, path: $path) {
            Form {
                Section {
                    HopCaption(context: context, number: 2, name: context.text("Sheet"),
                               closes: "X, asking first once something changed, or a swipe down. The check sends it, and fills only after a change.")
                }
                Section {
                    Picker(context.text("Printer"), selection: $printer) {
                        ForEach(Samples.printers.filter { $0.state != .offline }) { printer in
                            Text(context.text(printer.name)).tag(printer.id)
                        }
                    }
                    Stepper(value: $copies, in: 1...8) {
                        LabeledContent(context.text("Copies"), value: "\(copies)")
                    }
                }
                Section {
                    NavigationLink(value: Step.settings) {
                        LabeledContent(context.text("Slicing Settings"), value: context.text(settings.quality))
                    }
                    .accessibilityIdentifier(context.id("settings"))
                } footer: {
                    Text(context.text("Pushes inside this sheet: never a second sheet over it."))
                }
            }
            .navigationDestination(for: Step.self) { _ in
                SettingsStep(context: context, settings: $settings, hasChanges: hasChanges,
                             discardQuestion: context.text("Discard these print settings?")) {
                    dismiss()
                }
            }
        }
    }
}

private struct PrintSettings: Equatable {
    var quality = "Standard"
    var supports = "None"
    var infill = 15
    var spool = Samples.filaments[0].id
}

/// Hop 3: a step pushed inside the sheet, the back circle leading and the sheet's X trailing
/// (rule 16), with the ··· menu, hop 4, in the X's group. The spool row's popover is hop 5.
private struct SettingsStep: View {
    let context: EntryContext
    @Binding var settings: PrintSettings
    let hasChanges: Bool
    let discardQuestion: String
    /// Closes the whole sheet: `dismiss` here would only pop the step.
    let close: () -> Void
    @State private var choosesSpool = false
    @State private var confirmsDiscard = false
    @State private var presentedSpool = false

    private var spool: Samples.Filament { Samples.filaments.first { $0.id == settings.spool } ?? Samples.filaments[0] }

    var body: some View {
        Form {
            Section {
                HopCaption(context: context, number: 3, name: context.text("Pushed step"),
                           closes: "The back circle, or the edge swipe; the sheet's X still closes everything. The ··· menu is the next hop.")
            }
            Section(context.text("Quality")) {
                LabeledContent(context.text("Layers"), value: context.text(settings.quality))
                LabeledContent(context.text("Supports"), value: context.text(settings.supports))
                LabeledContent(context.text("Infill"), value: "\(settings.infill)%")
            }
            Section {
                Button { choosesSpool = true } label: {
                    LabeledContent {
                        Text(context.text(spool.name))
                    } label: {
                        Label {
                            Text(context.text("Spool"))
                        } icon: {
                            Image(systemName: "circle.circle.fill").foregroundStyle(spool.color)
                        }
                    }
                }
                .adaptivePopover(isPresented: $choosesSpool) {
                    SpoolPopover(context: context, spool: $settings.spool)
                }
                .accessibilityIdentifier(context.id("spool"))
                .task { await presentSpoolOnceAnchored() }
            } footer: {
                Text(context.text("Choose Spool… in the menu opens the same popover from this row."))
            }
        }
        .navigationTitle(context.text("Slicing Settings"))
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                menu
                Button(role: .close) {
                    if hasChanges { confirmsDiscard = true } else { close() }
                }
                .accessibilityIdentifier(context.id("step-close"))
                // Anchored to the X, which started it (rule 21).
                .confirmationDialog(Text(discardQuestion), isPresented: $confirmsDiscard, titleVisibility: .visible) {
                    Button(context.text("Discard"), role: .destructive) { close() }
                    Button(context.text("Keep Editing"), role: .cancel) {}
                }
            }
        }
    }

    /// The popover variant opens on hop 5, from the row's own task, which runs once the row is
    /// in the window: on iPad a popover asked for before its anchor is in a window has nothing to
    /// grow from. Once only, so scrolling the row back doesn't reopen it.
    private func presentSpoolOnceAnchored() async {
        guard context.variant == "popover", !presentedSpool else { return }
        await Task.yield()
        guard !Task.isCancelled else { return }
        presentedSpool = true
        choosesSpool = true
    }

    /// The layer height as an inline picker: checkmarks right in the menu.
    private var layers: some View {
        Picker(selection: $settings.quality) {
            ForEach(["Draft", "Standard", "Fine"], id: \.self) { Text(context.text($0)).tag($0) }
        } label: {
            Label(context.text("Layers"), systemImage: "square.stack.3d.up")
        }
        .pickerStyle(.inline)
    }

    /// Hop 4: a menu with submenus and pickers inside.
    private var menu: some View {
        Menu {
            if context.flag("captions") {
                Section(context.text("Hop 4 · Menu: closes when you choose, or tap outside")) { layers }
            } else {
                layers
            }
            Picker(selection: $settings.supports) {
                ForEach(["None", "Touching Plate", "Everywhere"], id: \.self) { Text(context.text($0)).tag($0) }
            } label: {
                Label(context.text("Supports"), systemImage: "building.columns")
            }
            .pickerStyle(.menu)
            Menu {
                Picker(context.text("Infill"), selection: $settings.infill) {
                    ForEach([10, 15, 20, 40, 100], id: \.self) { Text(verbatim: "\($0)%").tag($0) }
                }
                .pickerStyle(.inline)
                Button(context.text("Gyroid Pattern"), systemImage: "water.waves") {}
                Button(context.text("Grid Pattern"), systemImage: "squareshape.split.3x3") {}
            } label: {
                Label(context.text("Infill"), systemImage: "circle.grid.3x3")
                Text(verbatim: "\(settings.infill)%")
            }
            Divider()
            Button(context.text("Choose Spool…"), systemImage: "circle.circle") { choosesSpool = true }
            Button(context.text("Reset to Defaults"), systemImage: "arrow.counterclockwise", role: .destructive) {
                settings = PrintSettings()
            }
            .disabled(settings == PrintSettings())
        } label: {
            Label(context.text("Options"), systemImage: "ellipsis")
        }
        .accessibilityIdentifier(context.id("options"))
    }
}

/// Hop 5: a popover on iPad, a sheet on iPhone. Unload Spool… asks with a
/// confirmation dialog (hop 6), and the printer may refuse with an alert (hop 7).
private struct SpoolPopover: View {
    let context: EntryContext
    @Binding var spool: String
    @Environment(\.dismiss) private var dismiss
    @State private var unloads = false
    @State private var blocked = false
    @State private var unloaded: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HopCaption(context: context, number: 5, name: context.text("Popover"),
                               closes: "Tap outside on iPad, or X. On iPhone it's a sheet at a medium detent: swipe it down.")
                }
                Section(context.text("Loaded")) {
                    Picker(context.text("Spool"), selection: $spool) {
                        ForEach(Samples.filaments) { filament in
                            Label {
                                Text(context.text(filament.name))
                                Text(verbatim: "\(filament.material) · \(Int(filament.remaining * 100))%")
                            } icon: {
                                Image(systemName: "circle.circle.fill").foregroundStyle(filament.color)
                            }
                            .tag(filament.id)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section {
                    Button(context.text("Unload Spool…"), systemImage: "eject", role: .destructive) { unloads = true }
                        .accessibilityIdentifier(context.id("unload"))
                        // Hop 6, anchored to the button that asked (rule 21).
                        .confirmationDialog(Text(context.text("Unload \(name)?")), isPresented: $unloads,
                                            titleVisibility: .visible) {
                            Button(context.text("Unload"), role: .destructive) {
                                if context.flag("printing") { blocked = true } else { unloaded = name }
                            }
                            Button(context.text("Cancel"), role: .cancel) {}
                        } message: {
                            Text(context.text("Hop 6 · Confirmation dialog. Closes with Cancel, or a tap outside on iPad."))
                        }
                } footer: {
                    if let unloaded { Text(context.text("Unloading \(unloaded). The nozzle heats first.")) }
                }
            }
            .navigationTitle(context.text("Spool"))
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            // Hop 7: only its buttons close it.
            .alert(Text(context.text("Can't Unload While Printing")), isPresented: $blocked) {
                Button(context.text("OK"), role: .cancel) {}
            } message: {
                Text(context.text("Ender 3 Pro is printing tower.3mf. Pause it first, then unload. (Hop 7 · Alert: only its buttons close it.)"))
            }
        }
        // A popover takes its content's ideal size, and a list has none of its own: without one
        // the popover on iPad shows only its bar.
        .frame(idealWidth: Tokens.Size.inspectorWidth, idealHeight: Tokens.Size.inspectorWidth * 1.6)
    }

    private var name: String {
        context.text(Samples.filaments.first { $0.id == spool }?.name ?? "")
    }
}

private extension View {
    func inlineTitle() -> some View { navigationBarTitleDisplayMode(.inline) }
}
