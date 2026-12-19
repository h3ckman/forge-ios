// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A form row with its title leading and its field trailing, so a filled field still says what it
/// is, as Settings' and Contacts' edit rows do. At the accessibility text sizes the field goes
/// under the title (UI-44), in the same layout so the field keeps its focus (SWIFTUI-25).
struct PrinterFieldRowView<Field: View>: View {
    let title: Text
    @ViewBuilder var field: Field
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacks = typeSize.isAccessibilitySize
        let layout = stacks
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
        layout {
            title.fixedSize(horizontal: !stacks, vertical: false)
            field.multilineTextAlignment(stacks ? .leading : .trailing)
        }
        .accessibilityElement(children: .contain)
    }
}

#Preview("Field row") {
    @Previewable @State var model = "Ender-3 Pro"
    Form {
        PrinterFieldRowView(title: Text("Model")) { TextField("Model", text: $model) }
    }
}

#Preview("Field row · AX5") {
    @Previewable @State var model = "Ender-3 Pro"
    Form {
        PrinterFieldRowView(title: Text("Model")) { TextField("Model", text: $model) }
    }
    .dynamicTypeSize(.accessibility5)
}
