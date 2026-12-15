// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FormsAndInputEntries {
    static let toggles = GalleryEntry(
        id: "native.toggles", name: "Toggles",
        summary: "Turns one setting on or off, at once, with a line that says what it does.",
        group: .formsAndInput, layer: .native,
        variants: [
            Variant("form", "In a Form, with a footer"),
            Variant("subtitle", "With a line under its label"),
            Variant("button", "Button style"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .toggle("footer", "Explain it", true)],
        rules: [25, 30, 43],
        builtFrom: ["Toggle", ".toggleStyle(.switch)", ".toggleStyle(.button)", "Section(footer:)"],
        usedIn: ["Settings", "Printer settings", "Notifications", "Library filters"],
        whenToUse: """
            A setting that takes effect the moment it's flipped: notifications, turning the heaters off after a \
            print, timelapses. Every toggle is explained, by a footer under its section or a line under its \
            label. The switch stays system green whatever the accent. The button style suits filters that \
            switch on and off side by side, like materials in the library.
            """,
        whenNotToUse: """
            Choosing between more than two options (a picker), an action that runs once (a button), or a \
            change that waits for Save in a sheet; there, a toggle still flips at once but nothing applies \
            until the check.
            """,
        motion: """
            The knob slides across on a spring as the track fills green; the button style fills with the tint. \
            With Reduce Motion the knob moves without the overshoot.
            """,
        snippet: """
            Section {
                Toggle("Print finished", isOn: $notifiesWhenDone)
            } footer: {
                Text("Thingforge tells you on this iPhone, even when the app is closed.")
            }
            """,
        stage: .fill(minHeight: 300)
    ) { context in
        TogglesStage(context: context)
    }
}

private struct TogglesStage: View {
    let context: EntryContext
    @State private var finished = true
    @State private var failed = true
    @State private var lowFilament = false
    @State private var heatersOff = true
    @State private var timelapse = true
    @State private var chamberLight = false
    @State private var materials: Set<String> = ["PLA", "PETG"]
    @State private var pinned = false

    var body: some View {
        Group {
            switch context.variant {
            case "subtitle": subtitle
            case "button": button
            default: form
            }
        }
        .disabled(context.state == .disabled)
    }

    private var form: some View {
        Form {
            Section {
                Toggle(context.text("Print finished"), isOn: $finished)
                    .accessibilityIdentifier(context.id("finished"))
                Toggle(context.text("Print failed or paused"), isOn: $failed)
                    .accessibilityIdentifier(context.id("failed"))
                Toggle(context.text("Filament running low"), isOn: $lowFilament)
                    .accessibilityIdentifier(context.id("low-filament"))
            } header: {
                Text(context.text("Notifications"))
            } footer: {
                if context.flag("footer") {
                    Text(context.text("Thingforge tells you on this iPhone, even when the app is closed.",
                                      long: "Thingforge tells you on this iPhone, even when the app is closed, as long as the printer can reach the internet or this iPhone is on the same network."))
                }
            }
            Section {
                Toggle(context.text("Turn off heaters when done"), isOn: $heatersOff)
                    .accessibilityIdentifier(context.id("heaters-off"))
            } footer: {
                if context.flag("footer") {
                    Text(context.text("The nozzle and bed cool as soon as the last layer is printed."))
                }
            }
        }
        .formsStageHeight(380)
    }

    private var subtitle: some View {
        Form {
            Section(context.text("Ender 3 Pro")) {
                Toggle(isOn: $timelapse) {
                    Text(context.text("Timelapse"))
                    if context.flag("footer") {
                        Text(context.text("Takes a frame at every layer. Needs the printer's camera."))
                    }
                }
                .accessibilityIdentifier(context.id("timelapse"))
                Toggle(isOn: $chamberLight) {
                    Text(context.text("Chamber light while printing"))
                    if context.flag("footer") {
                        Text(context.text("Turns the light on for the camera, and off at the end."))
                    }
                }
                .accessibilityIdentifier(context.id("chamber-light"))
            }
        }
        .formsStageHeight(260)
    }

    private var button: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            FlowLayout {
                ForEach(["PLA", "PETG", "TPU", "ASA"], id: \.self) { material in
                    Toggle(material, isOn: Binding(
                        get: { materials.contains(material) },
                        set: { on in if on { materials.insert(material) } else { materials.remove(material) } }))
                        .toggleStyle(.button)
                        .accessibilityIdentifier(context.id("material-\(material.lowercased())"))
                }
                Toggle(isOn: $pinned) {
                    Label(context.text("Pinned"), systemImage: "pin")
                }
                .toggleStyle(.button)
                .accessibilityIdentifier(context.id("pinned"))
            }
            if context.flag("footer") {
                Text(context.text("Shows models in the materials that are on."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: 420, alignment: .leading)
        // The other variants are forms that fill the stage; this one sits on it like an inline entry.
        .onStage(.inline())
    }
}
