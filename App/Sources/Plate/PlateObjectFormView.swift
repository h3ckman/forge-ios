// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ModelViewer
import SwiftUI
import simd

/// The selected object in numbers, a page of the inspector: its name, where it stands in the
/// person's length unit, its turn in degrees, its size and scale with the proportions lock, then
/// its actions, Delete last. Typed values are exact (no snapping), and the object stays on the bed.
struct PlateObjectFormView: View {
    let editor: PlateEditor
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
                    TextField(text: Binding(get: { object.name }, set: { editor.rename(object.id, to: $0) })) {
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
                let center = object.worldBounds.center
                NumberEntry(Text(verbatim: "X"), value: length(center.x) { move(x: $0 - center.x) }, in: lengthRange,
                            step: lengthStep, unit: lengthSymbol, fractionDigits: lengthDigits)
                NumberEntry(Text(verbatim: "Y"), value: length(center.y) { move(y: $0 - center.y) }, in: lengthRange,
                            step: lengthStep, unit: lengthSymbol, fractionDigits: lengthDigits)
            } header: {
                Text("Position", tableName: "Plate", comment: "Plate: an object's place on the bed")
            }
            Section {
                let angles = object.transform.eulerDegrees
                ForEach(ModelViewer.Axis.allCases, id: \.self) { axis in
                    NumberEntry(Text(verbatim: axis.name), value: Binding(get: { angles[axis.rawValue] }, set: { turn(axis, to: $0, from: angles) }),
                                in: -180...180, step: 15, unit: "°")
                }
            } header: {
                Text("Rotation", tableName: "Plate", comment: "Plate: an object's turn about each axis")
            }
            Section {
                let size = object.mesh.bounds.size * object.transform.scale
                ForEach(ModelViewer.Axis.allCases, id: \.self) { axis in
                    NumberEntry(Text(verbatim: axis.name), value: length(size[axis.rawValue]) { resize(axis, to: $0, from: size) },
                                in: lengthUnit(0.01)...lengthUnit(5000), step: lengthStep, unit: lengthSymbol, fractionDigits: lengthDigits)
                }
                NumberEntry(Text("Scale", tableName: "Plate", comment: "Plate: an object's size as a percentage"),
                            value: Binding(get: { object.transform.scale.x * 100 }, set: { scale(to: $0) }),
                            in: 0.1...10_000, step: 5, unit: "%", fractionDigits: 0)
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

    // MARK: Units

    /// A length in millimeters, shown and typed in the person's unit.
    private func length(_ millimeters: Double, set: @escaping (Double) -> Void) -> Binding<Double> {
        Binding(get: { lengthUnit(millimeters) }, set: { set(inches ? $0 * 25.4 : $0) })
    }

    private func lengthUnit(_ millimeters: Double) -> Double { inches ? millimeters / 25.4 : millimeters }

    private var lengthRange: ClosedRange<Double> { lengthUnit(-1000)...lengthUnit(2000) }

    // MARK: Changes

    private func move(x: Double = 0, y: Double = 0) {
        guard abs(x) > 1e-6 || abs(y) > 1e-6 else { return }
        var t = object.transform
        t.position += SIMD3(x, y, 0)
        editor.setTransform(object.id, t, name: "Move")
    }

    private func turn(_ axis: ModelViewer.Axis, to degrees: Double, from angles: SIMD3<Double>) {
        guard abs(degrees - angles[axis.rawValue]) > 1e-6 else { return }
        var t = object.transform
        var turned = angles
        turned[axis.rawValue] = degrees
        t.eulerDegrees = turned
        editor.setTransform(object.id, t, name: "Rotate")
    }

    private func resize(_ axis: ModelViewer.Axis, to millimeters: Double, from size: SIMD3<Double>) {
        guard abs(millimeters - size[axis.rawValue]) > 1e-6 else { return }
        var s = size
        s[axis.rawValue] = max(0.01, millimeters)
        editor.setSize(object.id, s, uniform: uniform)
    }

    private func scale(to percent: Double) {
        var t = object.transform
        let f = max(0.001, percent / 100)
        guard abs(f - t.scale.x) > 1e-9 else { return }
        t.scale = uniform ? SIMD3(repeating: f) : SIMD3(f, t.scale.y, t.scale.z)
        editor.setTransform(object.id, t, name: "Scale")
    }
}
