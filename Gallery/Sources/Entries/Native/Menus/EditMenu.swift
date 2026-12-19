// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension MenusAndPickersEntries {
    static let editMenu = GalleryEntry(
        id: "native.edit-menu", name: "Edit menu",
        summary: "Cut, Copy, Paste and the commands for what's selected.",
        group: .menusAndPickers, layer: .native,
        variants: [
            Variant("plate", "Objects on the plate"),
            Variant("text", "Selectable text"),
            Variant("editor", "Text being edited"),
        ],
        states: [.full, .empty, .disabled],
        controls: [.textLength, .toggle("clipboard", "Something to paste", true)],
        rules: [19, 21, 43],
        builtFrom: [".textSelection(.enabled)", "TextEditor(text:selection:)", "TextSelection",
                    ".contextMenu(menuItems:)", "ControlGroup", ".controlGroupStyle(.compactMenu)",
                    "Button(role: .destructive)", ".disabled(_:)"],
        usedIn: ["Plate editor (objects)", "Model notes", "Printer console (G-code)", "Print details"],
        whenToUse: """
            Whatever people select: words in a note, a line of G-code, an object on the plate. Text gets the \
            system's edit menu for free once it's selectable or editable. On the plate, touch and hold an \
            object for the same commands, in the same order: Cut, Copy, Paste in a row at the top, \
            then Duplicate, then Delete last in red. Paste stays, dimmed, when there's nothing to paste.
            """,
        whenNotToUse: """
            Commands that don't act on the selection (they go in the toolbar or the page's More menu), or a \
            selection people can't see: select first, then show the menu.
            """,
        motion: """
            The edit menu grows from the selection; on the plate the object lifts, the canvas dims, and the \
            menu grows beside it. With Reduce Motion it fades in place.
            """,
        snippet: """
            Text(gcode).textSelection(.enabled)
            TextEditor(text: $notes, selection: $selection)
            PlateObject(object)
                .contextMenu {
                    ControlGroup { Button("Cut") { … }; Button("Copy") { … }; Button("Paste") { … } }
                    Button("Duplicate", systemImage: "plus.square.on.square") { … }
                    Section { Button("Delete", systemImage: "trash", role: .destructive) { … } }
                }
            """,
        stage: .inline(minHeight: 340)
    ) { context in
        EditMenuStage(context: context)
            .id("\(context.variant).\(context.state.rawValue).\(context.flag("clipboard"))")
    }
}

private struct EditMenuStage: View {
    let context: EntryContext

    var body: some View {
        Group {
            switch context.variant {
            case "text": SelectableText(context: context)
            case "editor": NotesEditor(context: context)
            default: PlateEditor(context: context)
            }
        }
        .frame(maxWidth: 480)
    }
}

// MARK: - The plate

private struct PlateObject: Identifiable, Hashable {
    let id: Int
    let model: Samples.Model
    var x: Double
    var y: Double
}

private struct PlateEditor: View {
    let context: EntryContext
    @State private var objects: [PlateObject]
    @State private var selection: Int?
    @State private var clipboard: Samples.Model?
    @State private var nextID = 10
    @State private var last: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(context: EntryContext) {
        self.context = context
        let starting: [PlateObject] = context.state == .empty ? [] : [
            PlateObject(id: 1, model: Samples.models[0], x: 0.3, y: 0.4),
            PlateObject(id: 2, model: Samples.models[2], x: 0.68, y: 0.35),
            PlateObject(id: 3, model: Samples.models[4], x: 0.5, y: 0.72),
        ]
        _objects = State(initialValue: starting)
        _selection = State(initialValue: starting.first?.id)
        _clipboard = State(initialValue: context.flag("clipboard") ? Samples.models[3] : nil)
    }

    private var readOnly: Bool { context.state == .disabled }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            GeometryReader { geometry in
                ZStack {
                    plate
                        .contextMenu { plateMenu }
                    ForEach(objects) { object in
                        objectView(object)
                            .position(x: geometry.size.width * object.x, y: geometry.size.height * object.y)
                    }
                    if objects.isEmpty {
                        VStack(spacing: Tokens.Spacing.xs) {
                            Image(systemName: "square.dashed").font(.title)
                            Text(context.text("Empty plate")).font(.headline)
                            Text(context.text("Touch and hold to paste.")).font(.subheadline)
                        }
                        .foregroundStyle(.secondary)
                        .allowsHitTesting(false)
                    }
                }
            }
            .aspectRatio(4 / 3, contentMode: .fit)
            .paced(.forge(), value: objects, moves: true)
            Text(status)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
        }
    }

    private var status: String {
        if let last { return last }
        if readOnly { return context.text("Printing: the plate is read-only. Copy still works.") }
        guard let selected = objects.first(where: { $0.id == selection }) else {
            return context.text("Tap an object to select it.")
        }
        return context.text("\(selected.model.name) is selected. Touch and hold it for its edit menu.")
    }

    private var plate: some View {
        RoundedRectangle(cornerRadius: Tokens.Radius.l)
            .fill(Color.secondary.opacity(0.12))
            .overlay {
                Canvas { canvas, size in
                    let step = size.width / 12
                    var path = Path()
                    var x = step
                    while x < size.width { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)); x += step }
                    var y = step
                    while y < size.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)); y += step }
                    canvas.stroke(path, with: .color(.secondary.opacity(0.25)), lineWidth: 0.5)
                }
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            }
            .onTapGesture { selection = nil }
            .accessibilityLabel(Text(context.text("Build plate")))
            .accessibilityIdentifier(context.id("plate"))
    }

    private func objectView(_ object: PlateObject) -> some View {
        let selected = selection == object.id
        return Button {
            selection = object.id
        } label: {
            VStack(spacing: Tokens.Spacing.xxs) {
                // The object keeps its size on the plate, as a part does on a real bed.
                Image(systemName: object.model.systemImage)
                    .font(.title)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(.white)
                    .frame(width: Tokens.Size.hitTarget * 1.5, height: Tokens.Size.hitTarget * 1.5)
                    .background(object.model.color.gradient, in: .rect(cornerRadius: Tokens.Radius.m))
                    .overlay {
                        if selected {
                            RoundedRectangle(cornerRadius: Tokens.Radius.m + Tokens.Spacing.xs)
                                .strokeBorder(.tint, lineWidth: Tokens.Spacing.xxs + 1)
                                .padding(-Tokens.Spacing.xs)
                        }
                    }
                // At the accessibility sizes the names would cover each other and run off the
                // plate; the line under the plate names the selected object instead.
                if !typeSize.isAccessibilitySize {
                    Text(context.text(object.model.name))
                        .font(.caption2.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .frame(maxWidth: Tokens.Size.hitTarget * 2.5)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(context.text(object.model.name)))
        .contextMenu { objectMenu(object) }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(context.id("object-\(object.id)"))
    }

    @ViewBuilder private func objectMenu(_ object: PlateObject) -> some View {
        ControlGroup {
            Button(context.text("Cut"), systemImage: "scissors") { cut(object) }
                .disabled(readOnly)
            Button(context.text("Copy"), systemImage: "doc.on.doc") {
                clipboard = object.model
                last = context.text("Copied \(object.model.name)")
            }
            Button(context.text("Paste"), systemImage: "doc.on.clipboard") { paste(near: object) }
                .disabled(clipboard == nil || readOnly)
        }
        .controlGroupStyle(.compactMenu)
        Button(context.text("Duplicate"), systemImage: "plus.square.on.square") { duplicate(object) }
            .disabled(readOnly)
        Button(context.text("Center on Plate"), systemImage: "dot.scope") {
            move(object, x: 0.5, y: 0.5)
        }
        .disabled(readOnly)
        Section {
            Button(context.text("Delete"), systemImage: "trash", role: .destructive) { remove(object) }
                .disabled(readOnly)
        }
    }

    @ViewBuilder private var plateMenu: some View {
        Button(context.text("Paste"), systemImage: "doc.on.clipboard") { paste(near: nil) }
            .disabled(clipboard == nil || readOnly)
        Button(context.text("Select All"), systemImage: "checkmark.circle") {}
            .disabled(objects.isEmpty)
        Button(context.text("Arrange"), systemImage: "square.grid.3x3") { arrange() }
            .disabled(objects.isEmpty || readOnly)
    }

    private func cut(_ object: PlateObject) {
        clipboard = object.model
        objects.removeAll { $0.id == object.id }
        selection = nil
        last = context.text("Cut \(object.model.name)")
    }

    private func paste(near object: PlateObject?) {
        guard let clipboard else { return }
        let x = min(0.85, (object?.x ?? 0.5) + 0.12)
        let y = min(0.85, (object?.y ?? 0.5) + 0.08)
        let new = PlateObject(id: nextID, model: clipboard, x: x, y: y)
        nextID += 1
        objects.append(new)
        selection = new.id
        last = context.text("Pasted \(clipboard.name)")
    }

    private func duplicate(_ object: PlateObject) {
        let new = PlateObject(id: nextID, model: object.model, x: min(0.85, object.x + 0.14), y: min(0.85, object.y + 0.1))
        nextID += 1
        objects.append(new)
        selection = new.id
        last = context.text("Duplicated \(object.model.name)")
    }

    private func move(_ object: PlateObject, x: Double, y: Double) {
        guard let index = objects.firstIndex(where: { $0.id == object.id }) else { return }
        objects[index].x = x
        objects[index].y = y
    }

    private func remove(_ object: PlateObject) {
        objects.removeAll { $0.id == object.id }
        selection = nil
        last = context.text("Deleted \(object.model.name)")
    }

    private func arrange() {
        let count = max(1, objects.count)
        for index in objects.indices {
            objects[index].x = (Double(index) + 0.5) / Double(count)
            objects[index].y = 0.5
        }
        last = context.text("Arranged \(objects.count) objects")
    }
}

// MARK: - Selectable text

private struct SelectableText: View {
    let context: EntryContext

    private var gcode: String {
        """
        ; tower.3mf · 0.20 mm · PETG
        M140 S80 ; bed
        M104 S235 ; nozzle
        G28 ; home all axes
        M190 S80
        M109 S235
        G1 Z0.2 F3000
        """
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            if context.state == .empty {
                ContentUnavailableView {
                    Label(context.text("No G-code Yet"), systemImage: "doc.text")
                } description: {
                    Text(context.text("Slice the plate to see the start of its G-code here."))
                } actions: {
                    Button(context.text("Slice the Plate")) {}
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier(context.id("slice"))
                }
            } else {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    Text(context.text("Start of tower.gcode"))
                        .font(.headline)
                    Text(gcode)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                        .accessibilityIdentifier(context.id("gcode"))
                    Divider()
                    Text(context.text("Benchy by Workshop sample, CC BY 4.0. Printed 2026-12-13 on Ender 3 Pro in 52 min.",
                                      long: "Benchy by Workshop sample, licensed CC BY 4.0. Printed on 2026-12-13 on Ender 3 Pro in the workshop, in 52 minutes, with 14 g of Ember Orange PLA."))
                        .font(.subheadline)
                        .modifier(SelectableUnlessDisabled(disabled: context.state == .disabled))
                        .accessibilityIdentifier(context.id("details"))
                }
                .padding(Tokens.Spacing.l)
                .background(.background, in: .rect(cornerRadius: Tokens.Radius.l))
                Text(context.state == .disabled
                     ? context.text("The details aren't selectable here; the G-code still is.")
                     : context.text("Touch and hold the text, then drag the handles. Copy, Share and Look Up are the system's."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// `.textSelection` takes a type, not a value, so the two cases are two branches.
private struct SelectableUnlessDisabled: ViewModifier {
    let disabled: Bool

    func body(content: Content) -> some View {
        if disabled {
            content.textSelection(.disabled)
        } else {
            content.textSelection(.enabled)
        }
    }
}

// MARK: - A text editor with a selection

private struct NotesEditor: View {
    let context: EntryContext
    @State private var notes: String
    @State private var selection: TextSelection?

    init(context: EntryContext) {
        self.context = context
        _notes = State(initialValue: context.state == .empty ? "" : context.text(
            "Printed at 235 °C with a 0.4 mm nozzle. The overhangs at the top curled; try 230 °C and more fan.",
            long: "Printed at 235 °C with a 0.4 mm nozzle on the Workshop Voron. The overhangs at the top curled a little; next time try 230 °C, more part cooling, and a brim."))
    }

    private var selectedText: String? {
        guard let selection, case .selection(let range) = selection.indices, !range.isEmpty else { return nil }
        return String(notes[range])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            TextEditor(text: $notes, selection: $selection)
                .disabled(context.state == .disabled)
                .scrollContentBackground(.hidden)
                .padding(Tokens.Spacing.s)
                .frame(minHeight: Tokens.Size.hitTarget * 4)
                .background(.background, in: .rect(cornerRadius: Tokens.Radius.l))
                .overlay(alignment: .topLeading) {
                    if notes.isEmpty {
                        Text(context.text("Notes about this print"))
                            .foregroundStyle(.tertiary)
                            .padding(Tokens.Spacing.l)
                            .allowsHitTesting(false)
                    }
                }
                .accessibilityIdentifier(context.id("notes"))
            HStack(spacing: Tokens.Spacing.s) {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer(minLength: Tokens.Spacing.s)
                Button(context.text("Insert Temperature"), systemImage: "thermometer.medium") { insertTemperature() }
                    .buttonStyle(.bordered)
                    .disabled(context.state == .disabled)
                    .accessibilityIdentifier(context.id("insert"))
            }
        }
    }

    private var summary: String {
        if context.state == .disabled { return context.text("Read-only while the print runs.") }
        if let selectedText { return context.text("Selected \(selectedText.count) characters: the edit menu acts on them.") }
        return context.text("Select a word: the edit menu shows over it.")
    }

    /// Replaces the selection, or inserts at the cursor, with the nozzle temperature.
    private func insertTemperature() {
        let value = "\(Samples.printers[0].nozzle) °C"
        if let selection, case .selection(let range) = selection.indices {
            notes.replaceSubrange(range, with: value)
        } else {
            notes += (notes.isEmpty ? "" : " ") + value
        }
        self.selection = nil
    }
}
