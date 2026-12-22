// SPDX-License-Identifier: AGPL-3.0-only
import ProjectFormat
import SwiftUI

/// Make It As, on the typing page (Part only): Make a Part's four shapes, the description's
/// match chosen until the person picks, and the built generators, which open their editor
/// rather than being chosen. Its footer says what the shape is.
struct PartPickerView: View {
    @Bindable var session: CaptureSession
    @Environment(\.generatorShelf) private var generators
    @Environment(\.openGenerator) private var openGenerator

    var body: some View {
        Section {
            Picker(selection: $session.shapeChoice) {
                if session.shapeChoice == nil {
                    Text("Choose…", tableName: "Create", comment: "Typing page: no shape chosen yet").tag(PartShape?.none)
                }
                Section {
                    ForEach(PartShape.allCases) { shape in
                        Label { Text(verbatim: shape.title) } icon: { Image(systemName: shape.symbol) }
                            .tag(PartShape?.some(shape))
                    }
                } header: {
                    Text("Shapes", tableName: "Create", comment: "Typing page: Make a Part's shapes in the picker")
                }
                if let openGenerator, !generators.items.isEmpty {
                    Section {
                        ForEach(generators.items) { item in
                            Button { openGenerator(item.id, session: session) } label: { Text(verbatim: item.name) }
                                .accessibilityIdentifier("create.typing.generator.\(item.id)")
                        }
                    } header: {
                        Text("Generators", tableName: "Create", comment: "Typing page: the built generators in the picker")
                    }
                }
            } label: {
                Text("Make It As", tableName: "Create", comment: "Typing page: what the part is made as")
            }
            .pickerStyle(.navigationLink)
            .accessibilityIdentifier("create.typing.shape")
        } footer: {
            if let shape = session.shapeChoice {
                Text(verbatim: shape.summary)
            } else {
                Text("Thingforge can make these on this device so far; hooks, brackets, clips and knobs come later.", tableName: "Create",
                     comment: "Typing page: what Make It can make today")
            }
        }
    }
}

extension CaptureSession {
    /// The shape Make It builds, for the picker: the person's choice, else the description's
    /// match. Choosing one keeps it.
    var shapeChoice: PartShape? {
        get { partShape ?? PartShape.matching(description) }
        set { partShape = newValue }
    }
}
