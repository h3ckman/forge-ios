// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension NavigationEntries {
    static let toolbars = GalleryEntry(
        id: "native.toolbars", name: "Toolbars",
        summary: "A page's actions, at the top, the bottom, or above the keyboard.",
        group: .navigation, layer: .native,
        variants: [Variant("top-bottom", "Top and Bottom"), Variant("grouped", "Grouped"),
                   Variant("overflow", "Overflow"), Variant("keyboard", "Keyboard Toolbar"),
                   Variant("minimizing", "Minimizing")],
        states: [.full, .disabled],
        controls: [.textLength],
        rules: [7, 12, 23, 33],
        builtFrom: [".toolbar", "ToolbarItem(placement: .bottomBar)", "ToolbarItemGroup", "ToolbarSpacer",
                    "ToolbarItemGroup(placement: .secondaryAction)", "ToolbarOverflowMenu", ".visibilityPriority", "ToolbarItem(placement: .keyboard)",
                    ".toolbarMinimizationBehavior"],
        usedIn: ["Library's select mode", "The live printer", "The plate editor", "Printer settings"],
        whenToUse: "For the page's own actions: the most used at the top trailing, the less used in the secondary placement, which iOS gathers into its own More menu, the ones that act on a selection at the bottom, and a Done or unit above the keyboard while a field is being edited.",
        whenNotToUse: "Not for navigation between places (the tab bar) or for long forms of settings (a sheet). Don't fill the bar: let the system move the least used into its overflow menu.",
        motion: "Items group into glass capsules; a prominent action takes the tint. Scrolling down shrinks the navigation bar; with Reduce Motion they fade instead of morphing.",
        snippet: """
        .toolbar {
            ToolbarItemGroup(placement: .secondaryAction) {
                Button("Open in Fluidd", systemImage: "arrow.up.right.square") { … }
            }
            ToolbarItemGroup(placement: .bottomBar) {
                Button("Share", systemImage: "square.and.arrow.up") { … }
                Button("Move", systemImage: "folder") { … }
            }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) {
                Button("Delete", systemImage: "trash", role: .destructive) { … }
            }
        }
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        ToolbarsStage(context: context)
            .id("\(context.variant).\(context.state.rawValue)")
    }
}

private struct ToolbarsStage: View {
    let context: EntryContext

    var body: some View {
        switch context.variant {
        case "grouped": Grouped(context: context)
        case "overflow": Overflow(context: context)
        case "keyboard": KeyboardBar(context: context)
        case "minimizing": Minimizing(context: context)
        default: TopAndBottom(context: context)
        }
    }
}

/// Library in select mode: the count as the title, and the bottom actions wake when something
/// is selected (rule 12). The Disabled state starts with nothing selected and the whole page
/// disabled, the bar's items included.
private struct TopAndBottom: View {
    let context: EntryContext
    @State private var selection: Set<String>
    @State private var editMode = EditMode.active

    init(context: EntryContext) {
        self.context = context
        _selection = State(initialValue: context.state == .disabled ? [] : [Samples.models[0].id, Samples.models[2].id])
    }

    private var isDisabled: Bool { context.state == .disabled }

    var body: some View {
        NavigationStack {
            List(Samples.models, selection: $selection) { model in
                NavigationEntries.ModelRow(model: model, context: context)
            }
            .environment(\.editMode, $editMode)
            .disabled(isDisabled)
            .navigationTitle(selection.isEmpty ? Text(context.text("Select Models")) : Text(context.text("\(selection.count) Selected")))
            .navigationBarTitleDisplayMode(.inline)
            // Each item takes `.disabled` itself, so the bar draws every one dimmed, the
            // prominent ones included.
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(context.text("Select All")) {
                        selection = Set(Samples.models.map(\.id))
                    }
                    .disabled(isDisabled)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {}
                        .disabled(isDisabled)
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button(context.text("Share"), systemImage: "square.and.arrow.up") {}
                        .disabled(isDisabled || selection.isEmpty)
                    Button(context.text("Move"), systemImage: "folder") {}
                        .disabled(isDisabled || selection.isEmpty)
                }
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button(context.text("Delete"), systemImage: "trash", role: .destructive) {}
                        .disabled(isDisabled || selection.isEmpty)
                        .accessibilityIdentifier(context.id("delete"))
                }
            }
        }
    }
}

/// The live printer: its actions grouped in capsules with spacers between the groups, and the
/// less used ones in the system's More menu.
private struct Grouped: View {
    let context: EntryContext
    @State private var showsGrid = true
    @Environment(\.tintColor) private var tintColor

    private var isDisabled: Bool { context.state == .disabled }

    var body: some View {
        NavigationStack {
            NavigationEntries.PrinterDetail(printer: Samples.printers[0], context: context)
                .disabled(isDisabled)
                // Each item takes `.disabled` itself, so the bar draws every one dimmed, the
                // grid toggle's on state and Slice's fill included.
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button(context.text("Pause"), systemImage: "pause.fill") {}
                            .disabled(isDisabled)
                        Button(context.text("Camera"), systemImage: "video") {}
                            .disabled(isDisabled)
                    }
                    ToolbarItemGroup(placement: .secondaryAction) {
                        Button(context.text("Open in Fluidd"), systemImage: "arrow.up.right.square") {}
                            .disabled(isDisabled)
                        Button(context.text("Cancel Print"), systemImage: "xmark.octagon", role: .destructive) {}
                            .disabled(isDisabled)
                    }
                    ToolbarItemGroup(placement: .bottomBar) {
                        Button(context.text("Move"), systemImage: "arrow.up.and.down.and.arrow.left.and.right") {}
                            .disabled(isDisabled)
                        Button(context.text("Rotate"), systemImage: "rotate.3d") {}
                            .disabled(isDisabled)
                        Button(context.text("Scale"), systemImage: "arrow.up.left.and.arrow.down.right") {}
                            .disabled(isDisabled)
                    }
                    ToolbarSpacer(.fixed, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        // Its on state fills with the tint, which a disabled toggle keeps; gray
                        // in the Disabled state, so it reads as disabled too.
                        Toggle(context.text("Grid"), systemImage: "grid", isOn: $showsGrid)
                            .tint(isDisabled ? Color.secondary : tintColor)
                            .disabled(isDisabled)
                    }
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        Button(context.text("Slice"), systemImage: "square.stack.3d.up") {}
                            .buttonStyle(.glassProminent).tint(.accentFill)
                            .disabled(isDisabled)
                            .accessibilityIdentifier(context.id("slice"))
                    }
                }
        }
    }
}

/// More actions than fit: the system keeps the high-priority ones and moves the rest into its
/// overflow menu, with ours added at the end.
private struct Overflow: View {
    let context: EntryContext

    var body: some View {
        NavigationStack {
            NavigationEntries.ModelDetail(model: Samples.models[0], context: context)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button(context.text("Print"), systemImage: "printer") {}
                        Button(context.text("Share"), systemImage: "square.and.arrow.up") {}
                    }
                    .visibilityPriority(.high)
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button(context.text("Favorite"), systemImage: "star") {}
                        Button(context.text("Measure"), systemImage: "ruler") {}
                        Button(context.text("Duplicate"), systemImage: "plus.square.on.square") {}
                        Button(context.text("Move"), systemImage: "folder") {}
                    }
                    .visibilityPriority(.low)
                    ToolbarOverflowMenu {
                        Button(context.text("Export as 3MF"), systemImage: "arrow.down.doc") {}
                        Button(context.text("Show in Files"), systemImage: "folder.badge.gearshape") {}
                        Button(context.text("Delete"), systemImage: "trash", role: .destructive) {}
                    }
                }
                .disabled(context.state == .disabled)
                .accessibilityIdentifier(context.id("page"))
        }
    }
}

/// A unit and Done above the keyboard while a temperature is being typed.
private struct KeyboardBar: View {
    let context: EntryContext
    @State private var nozzle = 215
    @State private var bed = 60
    @FocusState private var focused: Field?
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGallerySnapshot) private var isSnapshot

    private enum Field { case nozzle, bed }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent(context.text("Nozzle")) {
                        TextField(context.text("Nozzle"), value: $nozzle, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .focused($focused, equals: .nozzle)
                            .accessibilityIdentifier(context.id("nozzle"))
                    }
                    LabeledContent(context.text("Bed")) {
                        TextField(context.text("Bed"), value: $bed, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .focused($focused, equals: .bed)
                    }
                } header: {
                    Text(context.text("Preheat"))
                } footer: {
                    Text(context.text("PLA prints well at 205–220 °C with the bed at 60 °C."))
                }
            }
            .disabled(context.state == .disabled)
            .navigationTitle(Text(context.text("Ember Orange")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .keyboard) {
                    Text(verbatim: "°C").foregroundStyle(.secondary)
                }
                ToolbarSpacer(.flexible, placement: .keyboard)
                ToolbarItem(placement: .keyboard) {
                    Button(role: .confirm) { focused = nil }
                        .accessibilityIdentifier(context.id("done"))
                }
            }
            .onAppear {
                if presentsOnAppear && !isSnapshot && context.state != .disabled { focused = .nozzle }
            }
        }
    }
}

/// A long list whose navigation bar shrinks as it scrolls down and comes back at the top.
private struct Minimizing: View {
    let context: EntryContext

    var body: some View {
        NavigationStack {
            NavigationEntries.LibraryList(context: context, count: 50,
                                          hint: "Scroll down: the title bar shrinks out of the way. Scroll back to the top to bring it back.")
                .navigationTitle(Text(context.text("Library")))
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(context.text("Select"), systemImage: "checkmark.circle") {}
                    }
                    ToolbarItem(placement: .bottomBar) {
                        Button(context.text("Sort"), systemImage: "arrow.up.arrow.down") {}
                    }
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        Button(context.text("Import"), systemImage: "plus") {}
                            .buttonStyle(.glassProminent).tint(.accentFill)
                    }
                }
                .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
                .disabled(context.state == .disabled)
                .accessibilityIdentifier(context.id("list"))
        }
    }
}
