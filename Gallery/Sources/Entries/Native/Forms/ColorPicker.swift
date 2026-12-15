// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FormsAndInputEntries {
    static let colorPicker = GalleryEntry(
        id: "native.color-picker", name: "Colour picker",
        summary: "Picks a colour from a well that opens the system's grid, spectrum and sliders.",
        group: .formsAndInput, layer: .native,
        variants: [
            Variant("swatch", "Filament swatch"),
            Variant("opacity", "With opacity"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .toggle("footer", "Explain it", true)],
        rules: [36, 42, 43],
        builtFrom: ["ColorPicker", "supportsOpacity:", "Binding<Color>"],
        usedIn: ["Edit Filament", "Filament library", "Plate colours"],
        whenToUse: """
            A filament's colour, so the plate and the G-code preview look like the spool. The row keeps the \
            filament's name and material beside the well, so colour is never the only cue. Turn opacity on only \
            when it means something, like a translucent PETG.
            """,
        whenNotToUse: """
            Choosing among a few known colours (a palette picker in a menu), or the app's own theme colours, \
            which come from the design tokens and aren't picked by hand.
            """,
        motion: """
            Tapping the well opens the system colour sheet from the bottom on iPhone and as a popover on iPad; \
            the well's colour changes live as the colour is picked. With Reduce Motion the sheet fades in.
            """,
        snippet: """
            ColorPicker(selection: $filament.color, supportsOpacity: false) {
                Text(filament.name)
                Text(filament.material)
            }
            """,
        stage: .inline(minHeight: 260)
    ) { context in
        ColorPickerStage(context: context)
    }
}

private struct ColorPickerStage: View {
    let context: EntryContext
    @State private var colors: [String: Color] = Dictionary(uniqueKeysWithValues: Samples.filaments.map { ($0.id, $0.color) })
    @State private var translucent = Color.cyan.opacity(0.45)

    var body: some View {
        Group {
            if context.variant == "opacity" { opacity } else { swatches }
        }
        .disabled(context.state == .disabled)
    }

    private var swatches: some View {
        Form {
            Section {
                ForEach(Samples.filaments.prefix(4)) { filament in
                    ColorPicker(selection: binding(filament.id), supportsOpacity: false) {
                        Text(context.text(filament.name))
                        Text(filament.material)
                    }
                    .accessibilityIdentifier(context.id(filament.id))
                }
            } header: {
                Text(context.text("Filament"))
            } footer: {
                if context.flag("footer") {
                    Text(context.text("The plate and the G-code preview use these colours."))
                }
            }
        }
        .formsStageHeight(340)
    }

    private var opacity: some View {
        Form {
            Section {
                LabeledContent(context.text("Name"), value: context.text("Clear PETG"))
                ColorPicker(selection: $translucent, supportsOpacity: true) {
                    Text(context.text("Color"))
                    Text(context.text("Translucent"))
                }
                .accessibilityIdentifier(context.id("translucent"))
            } header: {
                Text(context.text("Edit Filament"))
            } footer: {
                if context.flag("footer") {
                    Text(context.text("Opacity shows how much light the filament lets through, so the preview looks like the print."))
                }
            }
        }
        .formsStageHeight(220)
    }

    private func binding(_ id: String) -> Binding<Color> {
        Binding(get: { colors[id] ?? .gray }, set: { colors[id] = $0 })
    }
}
