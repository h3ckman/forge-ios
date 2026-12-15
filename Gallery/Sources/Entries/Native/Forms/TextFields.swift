// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FormsAndInputEntries {
    static let textFields = GalleryEntry(
        id: "native.text-fields", name: "Text fields",
        summary: "Types a name, an address, a key or a number, with a prompt that shows what goes in.",
        group: .formsAndInput, layer: .native,
        variants: [
            Variant("prompt", "Prompt"),
            Variant("secure", "Secure"),
            Variant("number", "Number formats"),
            Variant("multi-line", "Multi-line"),
            Variant("focus", "Focus and submit"),
            Variant("keyboards", "Keyboard types"),
        ],
        states: [.full, .empty, .error, .disabled],
        controls: [.textLength, .toggle("footer", "Explain it", true)],
        rules: [17, 35, 42, 43],
        builtFrom: ["TextField", "SecureField", "TextField(value:format:)", "axis: .vertical", ".lineLimit(3...6)",
                    "@FocusState", ".submitLabel", ".keyboardType", "ToolbarItemGroup(placement: .keyboard)"],
        usedIn: ["Add Printer", "Edit Filament", "Rename", "Slicing settings"],
        whenToUse: """
            Free text and exact numbers: a printer's name and address, an API key, a temperature or a layer \
            height. Give every field a label and a prompt that shows an example; check it as it's typed and say \
            what's wrong under the field. Numbers use a format with their unit beside them, and the keyboard that \
            fits. Return moves to the next field, and the sheet's check stays grey until the form is valid and \
            changed.
            """,
        whenNotToUse: """
            Choosing from a known set (a picker), on/off (a toggle), or a value where the feel matters more than \
            the number (a slider). Don't validate with an alert, and don't clear what was typed when it's wrong.
            """,
        motion: """
            The cursor and keyboard are the system's: the keyboard slides up as a field takes focus and the form \
            scrolls the field above it. A validation message appears under its field at once; with Reduce Motion \
            the keyboard fades instead of sliding.
            """,
        snippet: """
            TextField("Address", text: $host, prompt: Text("ender.local"))
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .focused($focus, equals: .host)
                .submitLabel(.next)
                .onSubmit { focus = .port }
            """,
        stage: .inline(minHeight: 340)
    ) { context in
        TextFieldsStage(context: context)
    }
}

private struct TextFieldsStage: View {
    let context: EntryContext

    var body: some View {
        Group {
            switch context.variant {
            case "secure": SecureVariant(context: context)
            case "number": NumberVariant(context: context)
            case "multi-line": MultilineVariant(context: context)
            case "focus": FocusVariant(context: context)
            case "keyboards": KeyboardsVariant(context: context)
            default: PromptVariant(context: context)
            }
        }
        .disabled(context.state == .disabled)
        // Each variant seeds its fields from the state, so a new state starts it again.
        .id("\(context.variant).\(context.state.rawValue)")
    }
}

/// A validation message under its field: a symbol and words, so colour isn't the only cue.
private struct FieldMessage: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.circle.fill")
            .font(.footnote)
            .foregroundStyle(Tokens.Color.Status.critical)
    }
}

private struct PromptVariant: View {
    let context: EntryContext
    @State private var name: String
    @State private var host: String

    init(context: EntryContext) {
        self.context = context
        switch context.state {
        case .empty:
            _name = State(initialValue: "")
            _host = State(initialValue: "")
        case .error:
            _name = State(initialValue: context.text("Ender 3 Pro"))
            _host = State(initialValue: "ender local")
        default:
            _name = State(initialValue: context.text("Ender 3 Pro"))
            _host = State(initialValue: "ender.local")
        }
    }

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    TextField(text: $name, prompt: Text(context.text("Ender 3 Pro"))) { Text(context.text("Name")) }
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier(context.id("name"))
                } label: {
                    Text(context.text("Name"))
                }
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    TextField(text: $host, prompt: Text(verbatim: "printer.local")) { Text(context.text("Address")) }
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier(context.id("address"))
                    if host.contains(" ") {
                        FieldMessage(text: context.text("An address has no spaces, like ender.local."))
                    }
                }
            } header: {
                Text(context.text("Printer"))
            } footer: {
                if context.flag("footer") {
                    Text(context.text("The name is yours to choose. The address is how Thingforge finds the printer.",
                                      long: "The name is yours to choose and only shows in Thingforge. The address is the host name or IP address Thingforge uses to find the printer on your network."))
                }
            }
        }
        .formsStageHeight(280)
    }
}

private struct SecureVariant: View {
    let context: EntryContext
    @State private var key: String
    @State private var revealed = false

    init(context: EntryContext) {
        self.context = context
        switch context.state {
        case .empty: _key = State(initialValue: "")
        case .error: _key = State(initialValue: "3F2A")
        default: _key = State(initialValue: "SAMPLE0KEY0FOR0THE0GALLERY00001")
        }
    }

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    HStack {
                        Group {
                            if revealed {
                                TextField(text: $key, prompt: Text(context.text("Paste the key"))) { Text(context.text("API key")) }
                            } else {
                                SecureField(text: $key, prompt: Text(context.text("Paste the key"))) { Text(context.text("API key")) }
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .monospaced()
                        .accessibilityIdentifier(context.id("key"))
                        Button {
                            revealed.toggle()
                        } label: {
                            Label(revealed ? context.text("Hide Key") : context.text("Show Key"),
                                  systemImage: revealed ? "eye.slash" : "eye")
                                .labelStyle(.iconOnly)
                                .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier(context.id("reveal"))
                    }
                    if !key.isEmpty && key.count < 16 {
                        FieldMessage(text: context.text("That key is too short. Copy the whole key from OctoPrint."))
                    }
                }
            } header: {
                Text(verbatim: "OctoPrint")
            } footer: {
                if context.flag("footer") {
                    Text(context.text("In OctoPrint, open Settings › Application Keys. Thingforge keeps the key in your Keychain.",
                                      long: "In OctoPrint, open Settings › Application Keys and make a key for Thingforge. Thingforge keeps the key in your Keychain and sends it only to this printer."))
                }
            }
        }
        .formsStageHeight(240)
    }
}

private struct NumberVariant: View {
    let context: EntryContext
    @State private var nozzle: Double?
    @State private var layer: Double?
    @State private var flow: Double?

    init(context: EntryContext) {
        self.context = context
        switch context.state {
        case .empty:
            _nozzle = State(initialValue: nil)
            _layer = State(initialValue: nil)
            _flow = State(initialValue: nil)
        case .error:
            _nozzle = State(initialValue: 400)
            _layer = State(initialValue: 0.6)
            _flow = State(initialValue: 0.98)
        default:
            _nozzle = State(initialValue: 215)
            _layer = State(initialValue: 0.2)
            _flow = State(initialValue: 0.98)
        }
    }

    var body: some View {
        Form {
            Section {
                row(context.text("Nozzle"), unit: "°C", error: (nozzle ?? 0) > 300 ? context.text("Up to 300 °C on this printer.") : nil) {
                    TextField(context.text("Nozzle"), value: $nozzle, format: .number, prompt: Text(verbatim: "215"))
                        .keyboardType(.numberPad)
                        .accessibilityIdentifier(context.id("nozzle"))
                }
                row(context.text("Layer height"), unit: "mm",
                    error: (layer ?? 0) > 0.32 ? context.text("Up to 0.32 mm with a 0.4 mm nozzle.") : nil) {
                    TextField(context.text("Layer height"), value: $layer, format: .number.precision(.fractionLength(2)),
                              prompt: Text(verbatim: "0.20"))
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier(context.id("layer-height"))
                }
                row(context.text("Flow"), unit: nil, error: nil) {
                    TextField(context.text("Flow"), value: $flow, format: .percent, prompt: Text(verbatim: "100%"))
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier(context.id("flow"))
                }
            } header: {
                Text(context.text("Ember Orange"))
            } footer: {
                if context.flag("footer") {
                    Text(context.text("Numbers keep their format as you type: whole degrees, two decimals for millimetres, and percent for flow."))
                }
            }
        }
        .formsStageHeight(300)
    }

    private func row(_ label: String, unit: String?, error: String?, @ViewBuilder field: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            LabeledContent {
                HStack(spacing: Tokens.Spacing.xs) {
                    field()
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                    if let unit {
                        Text(verbatim: unit).foregroundStyle(.secondary)
                    }
                }
            } label: {
                Text(label)
            }
            if let error { FieldMessage(text: error) }
        }
    }
}

private struct MultilineVariant: View {
    let context: EntryContext
    @State private var notes: String
    private let limit = 160

    init(context: EntryContext) {
        self.context = context
        let usual = context.text("Dry the PETG for four hours first. Brim on the tall parts; the tower leans without it.")
        switch context.state {
        case .empty: _notes = State(initialValue: "")
        case .error: _notes = State(initialValue: Array(repeating: usual, count: 3).joined(separator: " "))
        default: _notes = State(initialValue: usual)
        }
    }

    var body: some View {
        Form {
            Section {
                TextField(context.text("Notes"), text: $notes,
                          prompt: Text(context.text("What to remember for the next print")), axis: .vertical)
                    .lineLimit(3...6)
                    .accessibilityIdentifier(context.id("notes"))
                HStack {
                    if notes.count > limit {
                        FieldMessage(text: context.text("Keep notes under \(limit) characters."))
                    }
                    Spacer()
                    Text(verbatim: "\(notes.count)/\(limit)")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("\(notes.count) of \(limit) characters"))
                }
            } header: {
                Text(context.text("Temperature tower"))
            } footer: {
                if context.flag("footer") {
                    Text(context.text("The field grows to six lines, then scrolls."))
                }
            }
        }
        .formsStageHeight(300)
    }
}

private struct FocusVariant: View {
    enum Field: Hashable { case name, host, port }

    let context: EntryContext
    private let original: (name: String, host: String, port: String)
    @State private var name: String
    @State private var host: String
    @State private var port: String
    @State private var saved = false
    @FocusState private var focus: Field?

    init(context: EntryContext) {
        self.context = context
        switch context.state {
        case .empty: original = ("", "", "")
        case .error: original = ("", "voron.local", "7125")
        default: original = (context.text("Workshop Voron"), "voron.local", "7125")
        }
        _name = State(initialValue: original.name)
        _host = State(initialValue: original.host)
        _port = State(initialValue: original.port)
    }

    private var nameMissing: Bool { name.trimmingCharacters(in: .whitespaces).isEmpty }
    private var hostInvalid: Bool { host.isEmpty || host.contains(" ") }
    private var changed: Bool { name != original.name || host != original.host || port != original.port }
    private var canSave: Bool { !nameMissing && !hostInvalid && changed }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                        TextField(context.text("Name"), text: $name, prompt: Text(context.text("Workshop Voron")))
                            .focused($focus, equals: .name)
                            .submitLabel(.next)
                            .onSubmit { focus = .host }
                            .accessibilityIdentifier(context.id("name"))
                        if nameMissing && context.state == .error {
                            FieldMessage(text: context.text("Give the printer a name."))
                        }
                    }
                    TextField(context.text("Address"), text: $host, prompt: Text(verbatim: "printer.local"))
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .host)
                        .submitLabel(.next)
                        .onSubmit { focus = .port }
                        .accessibilityIdentifier(context.id("address"))
                    TextField(context.text("Port"), text: $port, prompt: Text(verbatim: "7125"))
                        .keyboardType(.numbersAndPunctuation)
                        .focused($focus, equals: .port)
                        .submitLabel(.done)
                        .onSubmit { focus = nil }
                        .accessibilityIdentifier(context.id("port"))
                } footer: {
                    if context.flag("footer") {
                        Text(context.text("Return moves to the next field. The check stays grey until the printer has a name and an address, and something changed."))
                    }
                }
                if saved {
                    Section {
                        Label(context.text("Saved"), systemImage: "checkmark.circle")
                    }
                }
            }
            .navigationTitle(context.text("Add Printer"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(context.text("Save"), systemImage: "checkmark") {
                        focus = nil
                        saved = true
                    }
                    .disabled(!canSave)
                    .accessibilityIdentifier(context.id("save"))
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Button(context.text("Previous Field"), systemImage: "chevron.up") { move(by: -1) }
                        .disabled(focus == .name)
                    Button(context.text("Next Field"), systemImage: "chevron.down") { move(by: 1) }
                        .disabled(focus == .port)
                    Spacer()
                    Button(context.text("Done")) { focus = nil }
                }
            }
        }
        .formsStageHeight(340)
    }

    private func move(by step: Int) {
        let order: [Field] = [.name, .host, .port]
        guard let focus, let index = order.firstIndex(of: focus) else { return }
        self.focus = order[min(max(index + step, 0), order.count - 1)]
    }
}

private struct KeyboardsVariant: View {
    let context: EntryContext
    @State private var host: String
    @State private var port: String
    @State private var email: String
    @State private var size: String

    init(context: EntryContext) {
        self.context = context
        let filled = context.state != .empty
        _host = State(initialValue: filled ? "ender.local" : "")
        _port = State(initialValue: context.state == .error ? "71a5" : filled ? "7125" : "")
        _email = State(initialValue: filled ? "maker@example.com" : "")
        _size = State(initialValue: filled ? "235" : "")
    }

    var body: some View {
        Form {
            Section {
                field(context.text("Address"), text: $host, prompt: "printer.local", keyboard: .URL,
                      kind: "URL keyboard", id: "address")
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    field(context.text("Port"), text: $port, prompt: "7125", keyboard: .numberPad,
                          kind: "Number pad", id: "port")
                    if !port.allSatisfy(\.isNumber) {
                        FieldMessage(text: context.text("A port is a number, like 7125."))
                    }
                }
                field(context.text("Email for alerts"), text: $email, prompt: "name@example.com", keyboard: .emailAddress,
                      kind: "Email keyboard", id: "email")
                field(context.text("Bed size"), text: $size, prompt: "235", keyboard: .decimalPad,
                      kind: "Decimal pad", id: "bed-size")
            } footer: {
                if context.flag("footer") {
                    Text(context.text("Each field brings up the keyboard that fits what goes in it."))
                }
            }
        }
        .formsStageHeight(340)
    }

    private func field(_ label: String, text: Binding<String>, prompt: String, keyboard: UIKeyboardType,
                       kind: LocalizedStringResource, id: String) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            TextField(label, text: text, prompt: Text(verbatim: prompt))
                .keyboardType(keyboard)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier(context.id(id))
            Text(kind)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
