// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

extension MenusAndPickersEntries {
    static let menus = GalleryEntry(
        id: "native.menus", name: "Menus",
        summary: "Commands and options that grow from the button that opens them.",
        group: .menusAndPickers, layer: .native,
        variants: [
            Variant("sections", "Sections and submenus"),
            Variant("pickers", "Pickers inside"),
            Variant("primary", "Primary action"),
            Variant("control-group", "Control group"),
            Variant("add", "Add menu"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .toggle("unavailable", "Show an unavailable item", true),
                   .toggle("destructive", "Show the destructive item", true)],
        rules: [19, 21, 43],
        builtFrom: ["Menu", "Section", "Menu (submenu)", "Picker in a Menu", ".pickerStyle(.palette)",
                    ".pickerStyle(.inline)", ".pickerStyle(.menu)", "Menu(content:label:primaryAction:)",
                    "ControlGroup", ".controlGroupStyle(.compactMenu)", "Button(role: .destructive)",
                    ".disabled(_:)", ".confirmationDialog"],
        usedIn: ["Printer (actions)", "Projects (sort and filter)", "Model detail (More)", "Plate (Print)"],
        whenToUse: """
            Commands that don't need to be on screen all the time: a printer's actions behind More, sort and \
            filter options, ways to print. Group related items in sections, most used first; keep submenus to \
            one level. A control group heads the menu with two to four quick actions. A primary action runs the \
            usual command on a tap and opens the rest on touch and hold. Unavailable items stay, dimmed, with a \
            line that says why; destructive items go last, in red, and ask before they act.
            """,
        whenNotToUse: """
            Confirming a destructive action (a confirmation dialog), moving between pages (a list or tabs), or \
            the one or two actions a page is for, which belong on screen as buttons.
            """,
        motion: """
            The menu grows out of its button on a spring without dimming the page, and shrinks back into \
            it on a choice or a tap outside; a submenu slides in over its parent. With Reduce Motion the menu \
            fades in place.
            """,
        snippet: """
            Menu("Printer Actions", systemImage: "ellipsis") {
                Section { Button("Pause", systemImage: "pause") { … } }
                Menu("Preheat", systemImage: "flame") { … }
                Button("Run Macro", systemImage: "terminal") { … }.disabled(true)
                Section { Button("Cancel Print", systemImage: "xmark.octagon", role: .destructive) { … } }
            }
            """,
        stage: .inline(minHeight: 240)
    ) { context in
        MenusStage(context: context)
    }
}

private struct MenusStage: View {
    enum Sort: Hashable { case added, name, printed }
    enum Layout: Hashable { case icons, list }

    let context: EntryContext
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var last: String?
    @State private var confirming = false
    @State private var sort = Sort.added
    @State private var layout = Layout.icons
    @State private var material = "All"
    @State private var showsUnsorted = true

    private let printer = Samples.printers[0]
    private let model = Samples.models[0]

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            switch context.variant {
            case "pickers": card(model.systemImage, model.color, context.text(model.name), subtitle: pickerSummary) { pickersMenu }
            case "primary": primary
            case "control-group": controlGroup
            case "add": addMenu
            default: card(printer.systemImage, printer.color, context.text(printer.name),
                          subtitle: context.text("Printing tower.3mf · 42 %")) { actionsMenu }
            }
            Text(last.map { context.text("Chose \($0)") } ?? hint)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
        }
        .frame(maxWidth: 440)
        .disabled(context.state == .disabled)
    }

    private var hint: String {
        switch context.variant {
        case "primary": context.text("Tap to print on the last printer; touch and hold to pick another.")
        case "control-group": context.text("Open the menu for quick actions in a row at the top.")
        case "add": context.text("One Add button for every kind of thing a project can hold.")
        default: context.text("Open the menu to see its sections.")
        }
    }

    // MARK: The sample cards the menus belong to

    private func card(_ symbol: String, _ color: Color, _ title: String, subtitle: String,
                      @ViewBuilder menu: () -> some View) -> some View {
        // The tile, the words and the menu stack at the accessibility sizes, so the words keep the
        // card's width and never break mid-word.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
                             : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
        return layout {
            IconTile(systemImage: symbol, color: color)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(title).font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            if !stacked { Spacer(minLength: Tokens.Spacing.s) }
            menu()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Tokens.Spacing.l)
        .background(.background, in: .rect(cornerRadius: Tokens.Radius.l))
    }

    private func moreLabel(_ title: String, systemImage: String = "ellipsis") -> some View {
        Label(title, systemImage: systemImage)
            .labelStyle(.iconOnly)
            .frame(width: Tokens.Size.hitTarget * 0.75, height: Tokens.Size.hitTarget * 0.75)
    }

    // MARK: Sections and submenus

    private var actionsMenu: some View {
        Menu {
            Section {
                Button(context.text("Pause"), systemImage: "pause") { last = context.text("Pause") }
                Button(context.text("Open Camera"), systemImage: "video") { last = context.text("Open Camera") }
            }
            Section(context.text("Temperatures")) {
                Menu(context.text("Preheat"), systemImage: "flame") {
                    ForEach(Samples.filaments) { filament in
                        Button {
                            last = context.text("Preheat for \(filament.material)")
                        } label: {
                            Text(filament.material)
                            Text("\(filament.nozzle) °C · \(filament.bed) °C")
                        }
                    }
                }
                Button(context.text("Cool Down"), systemImage: "snowflake") { last = context.text("Cool Down") }
            }
            Section {
                Button(context.text("Send G-code File"), systemImage: "doc.text") { last = context.text("Send G-code File") }
                if context.flag("unavailable") {
                    Button {} label: {
                        Label {
                            Text(context.text("Run Macro"))
                            Text(context.text("No macros on this printer"))
                        } icon: {
                            Image(systemName: "terminal")
                        }
                    }
                    .disabled(true)
                }
            }
            if context.flag("destructive") {
                Section {
                    Button(context.text("Cancel Print"), systemImage: "xmark.octagon", role: .destructive) { confirming = true }
                }
            }
        } label: {
            moreLabel(context.text("Printer Actions"))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .accessibilityIdentifier(context.id("printer-actions"))
        .confirmationDialog(context.text("Cancel the print?"), isPresented: $confirming, titleVisibility: .visible) {
            Button(context.text("Cancel Print"), role: .destructive) { last = context.text("Cancel Print") }
            Button(context.text("Keep Printing"), role: .cancel) {}
        } message: {
            Text(context.text("tower.3mf is 42 % done. A canceled print can't be resumed."))
        }
    }

    // MARK: Pickers inside

    private var pickerSummary: String {
        let sortName = switch sort {
        case .added: context.text("Added")
        case .name: context.text("Name")
        case .printed: context.text("Printed")
        }
        let layoutName = layout == .icons ? context.text("Icons") : context.text("List")
        return "\(sortName) · \(layoutName) · \(material == "All" ? context.text("All materials") : material)"
    }

    private var pickersMenu: some View {
        Menu {
            Picker(context.text("Sort By"), selection: $sort) {
                Label(context.text("Added"), systemImage: "calendar").tag(Sort.added)
                Label(context.text("Name"), systemImage: "textformat").tag(Sort.name)
                Label(context.text("Printed"), systemImage: "printer").tag(Sort.printed)
            }
            .pickerStyle(.palette)
            Picker(context.text("View As"), selection: $layout) {
                Label(context.text("Icons"), systemImage: "square.grid.2x2").tag(Layout.icons)
                Label(context.text("List"), systemImage: "list.bullet").tag(Layout.list)
            }
            .pickerStyle(.inline)
            Picker(selection: $material) {
                Text(context.text("All materials")).tag("All")
                ForEach(["PLA", "PETG", "TPU", "ASA"], id: \.self) { Text($0).tag($0) }
            } label: {
                Label(context.text("Material"), systemImage: "circle.lefthalf.filled")
            }
            .pickerStyle(.menu)
            Section {
                Toggle(isOn: $showsUnsorted) {
                    Label(context.text("Show Unsorted"), systemImage: "tray")
                }
                if context.flag("unavailable") {
                    Button {} label: {
                        Label {
                            Text(context.text("Group by Printer"))
                            Text(context.text("Add a printer first"))
                        } icon: {
                            Image(systemName: "printer")
                        }
                    }
                    .disabled(true)
                }
            }
            if context.flag("destructive") {
                Section {
                    Button(context.text("Reset Filters"), systemImage: "arrow.counterclockwise", role: .destructive) {
                        sort = .added
                        layout = .icons
                        material = "All"
                    }
                }
            }
        } label: {
            moreLabel(context.text("Sort and Filter"), systemImage: "line.3.horizontal.decrease")
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .accessibilityIdentifier(context.id("sort-filter"))
    }

    // MARK: Primary action

    private var primary: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            card(model.systemImage, model.color, context.text(model.name),
                 subtitle: context.text("\(model.material) · \(model.minutes) min · \(model.grams) g")) { EmptyView() }
            Menu {
                ForEach(Samples.printers.dropFirst().prefix(2)) { other in
                    Button(context.text("Print on \(other.name)"), systemImage: "printer") {
                        last = context.text("Print on \(other.name)")
                    }
                }
                if context.flag("unavailable") {
                    Button {} label: {
                        Label {
                            Text(context.text("Print on Garage i3"))
                            Text(context.text("Offline"))
                        } icon: {
                            Image(systemName: "printer.dotmatrix")
                        }
                    }
                    .disabled(true)
                }
                Divider()
                Button(context.text("Export G-code"), systemImage: "square.and.arrow.up") { last = context.text("Export G-code") }
                if context.flag("destructive") {
                    Section {
                        Button(context.text("Discard Slice"), systemImage: "trash", role: .destructive) { confirming = true }
                    }
                }
            } label: {
                Label(context.text("Print on \(printer.name)"), systemImage: "printer.fill")
                    .frame(maxWidth: .infinity)
            } primaryAction: {
                last = context.text("Print on \(printer.name)")
            }
            .buttonStyle(.glassProminent).tint(.accentFill)
            .controlSize(.large)
            .accessibilityIdentifier(context.id("print"))
            .confirmationDialog(context.text("Discard the slice?"), isPresented: $confirming, titleVisibility: .visible) {
                Button(context.text("Discard Slice"), role: .destructive) { last = context.text("Discard Slice") }
                Button(context.text("Cancel"), role: .cancel) {}
            } message: {
                Text(context.text("Slicing again takes about a minute."))
            }
        }
    }

    // MARK: Add: several kinds of thing behind one button

    private var addMenu: some View {
        card("folder.fill", .blue, context.text("Desk organizer"), subtitle: context.text("4 models · 2 prints")) {
            Menu {
                Section {
                    Button(context.text("Import a File"), systemImage: "doc.badge.plus") { last = context.text("Import a File") }
                    Button(context.text("Scan an Object"), systemImage: "cube.transparent") { last = context.text("Scan an Object") }
                    Button(context.text("Find in Discover"), systemImage: "safari") { last = context.text("Find in Discover") }
                }
                Section(context.text("From a Template")) {
                    Button(context.text("Gridfinity Bin"), systemImage: "tray") { last = context.text("Gridfinity Bin") }
                    Button(context.text("Cable Clip"), systemImage: "paperclip") { last = context.text("Cable Clip") }
                    if context.flag("unavailable") {
                        Button {} label: {
                            Label {
                                Text(context.text("Text Plate"))
                                Text(context.text("Needs Design on this \(UIDevice.current.localizedModel)"))
                            } icon: {
                                Image(systemName: "textformat")
                            }
                        }
                        .disabled(true)
                    }
                }
                Section {
                    Button(context.text("New Group"), systemImage: "folder.badge.plus") { last = context.text("New Group") }
                }
            } label: {
                moreLabel(context.text("Add"), systemImage: "plus")
            }
            .buttonStyle(.borderedProminent).tint(.accentFill)
            .buttonBorderShape(.circle)
            .accessibilityIdentifier(context.id("add"))
        }
    }

    // MARK: Control group

    private var controlGroup: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            card(model.systemImage, model.color, context.text(model.name), subtitle: context.text(model.author)) {
                Menu {
                    ControlGroup {
                        Button(context.text("Copy"), systemImage: "doc.on.doc") { last = context.text("Copy") }
                        Button(context.text("Duplicate"), systemImage: "plus.square.on.square") { last = context.text("Duplicate") }
                        Button(context.text("Share"), systemImage: "square.and.arrow.up") { last = context.text("Share") }
                    }
                    .controlGroupStyle(.compactMenu)
                    Section {
                        Button(context.text("Rename"), systemImage: "pencil") { last = context.text("Rename") }
                        Button(context.text("Open on the Plate"), systemImage: "square.stack.3d.up") {
                            last = context.text("Open on the Plate")
                        }
                        if context.flag("unavailable") {
                            Button {} label: {
                                Label {
                                    Text(context.text("Send to Printer"))
                                    Text(context.text("Slice it first"))
                                } icon: {
                                    Image(systemName: "printer")
                                }
                            }
                            .disabled(true)
                        }
                    }
                    if context.flag("destructive") {
                        Section {
                            Button(context.text("Delete Model"), systemImage: "trash", role: .destructive) { confirming = true }
                        }
                    }
                } label: {
                    moreLabel(context.text("More"))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .accessibilityIdentifier(context.id("more"))
                .confirmationDialog(context.text("Delete Benchy?"), isPresented: $confirming, titleVisibility: .visible) {
                    Button(context.text("Delete Model"), role: .destructive) { last = context.text("Delete Model") }
                    Button(context.text("Cancel"), role: .cancel) {}
                } message: {
                    Text(context.text("The file stays in its folder; Thingforge forgets it."))
                }
            }
            ControlGroup {
                Button(context.text("Zoom Out"), systemImage: "minus.magnifyingglass") { last = context.text("Zoom Out") }
                Button(context.text("Zoom In"), systemImage: "plus.magnifyingglass") { last = context.text("Zoom In") }
            } label: {
                Text(context.text("Zoom"))
            }
            .accessibilityIdentifier(context.id("zoom"))
        }
    }
}
