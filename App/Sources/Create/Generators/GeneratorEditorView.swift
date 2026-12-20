// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Sampo3DGeometry
import SwiftUI

/// A generator's editor (UI-7, SWIFTUI-59): a full-screen cover with its own stack, titled with
/// the generator's name, X leading and Make where the check goes. Its form is built from the
/// manifest (the settings it declares, in its groups, and nothing else), with the size of what
/// the values make on top, in the person's unit, and the core's findings under the settings
/// they're about. Make waits until the values check out; while it builds and saves, the form
/// rests and Make shows Making…. The presenter saves what Make hands it and closes the cover.
struct GeneratorEditorView: View {
    @Bindable var model: GeneratorEditorModel
    let onMake: @MainActor (GeneratorResult) async throws -> Void
    @State private var showsError = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayUnits) private var units

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent {
                        sizeText.monospacedDigit()
                    } label: {
                        Text("Size", tableName: "Create", comment: "Generator editor: the size of what the settings make")
                    }
                    .accessibilityIdentifier("create.generator.size")
                } footer: {
                    Text(verbatim: model.manifest.summary)
                }
                ForEach(model.visibleGroups.filter { !$0.isAdvanced }) { group in
                    section(group)
                }
                let advanced = model.visibleGroups.filter(\.isAdvanced)
                if !advanced.isEmpty {
                    Section {
                        DisclosureGroup {
                            ForEach(advanced) { group in
                                ForEach(group.fields) { field in GeneratorFieldRowView(model: model, field: field) }
                            }
                        } label: {
                            Text("More", tableName: "Create", comment: "Generator editor: the less-used settings, collapsed")
                        }
                    }
                }
                if !model.generalFindings.isEmpty {
                    Section {
                        ForEach(model.generalFindings, id: \.self) { finding in
                            GeneratorFindingRowView(finding: finding)
                        }
                    }
                }
            }
            .disabled(model.phase == .making)
            .navigationTitle(Text(verbatim: model.manifest.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier("create.generator.close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    if model.phase == .making {
                        ProgressView {
                            Text("Making…", tableName: "Create", comment: "Generator editor: Make is building and saving")
                        }
                        .accessibilityIdentifier("create.generator.making")
                    } else {
                        Button(role: .confirm) {
                            Task { await model.make(save: onMake) }
                        } label: {
                            Text("Make", tableName: "Create", comment: "Generator editor: builds the part and puts it on a plate")
                        }
                        .disabled(!model.canMake)
                        .accessibilityIdentifier("create.generator.make")
                    }
                }
            }
            .onChange(of: model.errorMessage) { _, message in showsError = message != nil }
            .onChange(of: showsError) { _, shown in if !shown { model.errorMessage = nil } }
            .alert(Text("Couldn’t Make It", tableName: "Create", comment: "Generator editor: Make failed"),
                   isPresented: $showsError, presenting: model.errorMessage) { _ in
                Button {} label: { Text("OK", tableName: "Create", comment: "Create: closes the alert") }
            } message: { message in
                Text(verbatim: message)
            }
        }
        .interactiveDismissDisabled(model.phase == .making)
    }

    private func section(_ group: GeneratorForm.Group) -> some View {
        Section {
            ForEach(group.fields) { field in
                GeneratorFieldRowView(model: model, field: field)
            }
        } header: {
            if !group.title.isEmpty { Text(verbatim: group.title) }
        }
    }

    /// "82 × 24 × 3.6 mm" in the person's unit; Checking… until the values are built, and a
    /// dash when they can't be.
    private var sizeText: Text {
        if let size = model.size {
            let unit = units.lengthUnit
            let digits = unit == .inches ? 0...2 : 0...1
            let shown = [size.x, size.y, size.z].map { mm in
                Measurement(value: Double(mm), unit: UnitLength.millimeters).converted(to: unit).value
                    .formatted(.number.precision(.fractionLength(digits)).locale(units.locale))
            }
            return Text("\(shown[0]) × \(shown[1]) × \(shown[2]) \(unit.symbol)", tableName: "Create",
                        comment: "Generator editor: width, depth and height of what the settings make, then the unit")
        }
        if model.isChecking {
            return Text("Checking…", tableName: "Create", comment: "Generator editor: the settings are being checked and built")
        }
        return Text(verbatim: "—")
    }
}
