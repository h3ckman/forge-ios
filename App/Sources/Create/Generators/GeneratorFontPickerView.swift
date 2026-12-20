// SPDX-License-Identifier: AGPL-3.0-only
import Sampo3DGeometry
import SwiftUI

/// A text generator's font setting: the fonts Sampo3D bundles, in its picker order and grouped
/// as it groups them, on a page of their own (UI-20, SWIFTUI-62).
struct GeneratorFontPickerView: View {
    let title: String
    @Binding var selection: String
    var fonts: [GeneratorFont] = Generators.fonts

    var body: some View {
        Picker(selection: $selection) {
            ForEach(GeneratorFont.Group.allCases, id: \.self) { group in
                let members = fonts.filter { $0.group == group }
                if !members.isEmpty {
                    Section {
                        ForEach(members) { font in
                            Text(verbatim: font.name).tag(font.id)
                        }
                    } header: {
                        Self.name(of: group)
                    }
                }
            }
            let others = fonts.filter { $0.group == nil }
            if !others.isEmpty {
                Section {
                    ForEach(others) { font in
                        Text(verbatim: font.name).tag(font.id)
                    }
                } header: {
                    Text("On This Device", tableName: "Create", comment: "Generator editor: fonts from the device, in the font picker")
                }
            }
        } label: {
            Text(verbatim: title)
        }
        .pickerStyle(.navigationLink)
    }

    static func name(of group: GeneratorFont.Group) -> Text {
        switch group {
        case .bold: Text("Bold", tableName: "Create", comment: "Generator editor: heavy sans-serif fonts, in the font picker")
        case .rounded: Text("Rounded", tableName: "Create", comment: "Generator editor: soft, rounded fonts, in the font picker")
        case .script: Text("Script", tableName: "Create", comment: "Generator editor: handwriting fonts, in the font picker")
        case .slab: Text("Slab", tableName: "Create", comment: "Generator editor: slab-serif fonts, in the font picker")
        case .stencil: Text("Stencil", tableName: "Create", comment: "Generator editor: stencil fonts, in the font picker")
        case .display: Text("Display", tableName: "Create", comment: "Generator editor: decorative fonts, in the font picker")
        case .mono: Text("Monospaced", tableName: "Create", comment: "Generator editor: monospaced fonts, in the font picker")
        case .legible: Text("Easy to Read", tableName: "Create", comment: "Generator editor: fonts made to be legible, in the font picker")
        }
    }
}
