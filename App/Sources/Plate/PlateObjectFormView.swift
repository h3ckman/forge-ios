// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ModelViewer
import SwiftUI
import simd

/// The selected object in numbers, a page of the inspector: its name, where it stands in the
/// person's length unit, its turn in degrees, its size and scale with the proportions lock, then
/// its actions, Delete last. Typed values are exact (no snapping), and the object stays on the bed.
struct PlateObjectFormView: View {
    @Bindable var editor: PlateEditor
    let object: PlateObject
    @State private var uniform = true
    @Environment(\.displayUnits) private var units

    private var inches: Bool { units.lengthUnit == .inches }
    private var lengthSymbol: String { units.lengthUnit.symbol }
    private var lengthDigits: Int { inches ? 2 : 1 }
    private var lengthStep: Double { inches ? 0.05 : 1 }

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    TextField(text: $editor[name: object.id]) {
                        Text("Name", tableName: "Plate", comment: "Plate: an object's name")
                    }
                    .multilineTextAlignment(.trailing)
                    .submitLabel(.done)
                } label: {
                    Text("Name", tableName: "Plate", comment: "Plate: an object's name")
                }
                if !editor.fit(of: object.id).fits {
                    Label {
                        Text("Outside the build volume", tableName: "Plate", comment: "Plate: an object that doesn't fit")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                    }
                    .foregroundStyle(Tokens.Color.Status.warning)
                }
            }
            Section {
                ForEach([ModelViewer.Axis.x, .y], id: \.self) { axis in
                    NumberEntry(Text(verbatim: axis.name), value: $editor[position: axis, of: object.id, millimetersPerUnit: unit],
                                in: lengthRange, step: lengthStep, unit: lengthSymbol, fractionDigits: lengthDigits)
                }
            } header: {
                Text("Position", tableName: "Plate", comment: "Plate: an object's place on the bed")
            }
            Section {
                ForEach(ModelViewer.Axis.allCases, id: \.self) { axis in
                    NumberEntry(Text(verbatim: axis.name), value: $editor[rotation: axis, of: object.id], in: -180...180, step: 15, unit: "°")
                }
            } header: {
                Text("Rotation", tableName: "Plate", comment: "Plate: an object's turn about each axis")
            }
            Section {
                ForEach(ModelViewer.Axis.allCases, id: \.self) { axis in
                    NumberEntry(Text(verbatim: axis.name), value: $editor[size: axis, of: object.id, uniform: uniform, millimetersPerUnit: unit],
                                in: (0.01 / unit)...(5000 / unit), step: lengthStep, unit: lengthSymbol, fractionDigits: lengthDigits)
                }
                NumberEntry(Text("Scale", tableName: "Plate", comment: "Plate: an object's size as a percentage"),
                            value: $editor[scalePercent: object.id, uniform: uniform], in: 0.1...10_000, step: 5, unit: "%", fractionDigits: 0)
                Toggle(isOn: $uniform) {
                    Text("Keep Proportions", tableName: "Plate", comment: "Plate: scales every axis together")
                }
            } header: {
                Text("Size", tableName: "Plate", comment: "Plate: an object's size")
            }
            PlateObjectListView.actions(editor: editor, id: object.id)
        }
        .navigationTitle(object.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Millimeters per shown length unit.
    private var unit: Double { inches ? 25.4 : 1 }

    private var lengthRange: ClosedRange<Double> { (-1000 / unit)...(2000 / unit) }
}
