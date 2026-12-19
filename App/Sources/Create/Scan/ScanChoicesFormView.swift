// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import MeshKit
import SwiftUI

/// The built model's choices, before Use This Model: a flat base cut at a height (against the
/// side view), the size (as scanned, matched to a measured dimension, or typed) along an axis,
/// what repair did, and the Mac's full-detail rebuild.
struct ScanChoicesFormView: View {
    @Bindable var session: ScanModelSession
    let onAskMac: () -> Void
    @State private var typedSize: Double?

    var body: some View {
        Form {
            base
            size
            mesh
            Section {
                Button(action: onAskMac) {
                    Label {
                        session.macRequested
                            ? Text("Mac Asked for Full Detail", tableName: "Create", comment: "Build Model: the Mac was asked to rebuild")
                            : Text("Ask My Mac for Full Detail", tableName: "Create", comment: "Build Model: asks the Mac to rebuild")
                    } icon: {
                        Image(systemName: "desktopcomputer")
                    }
                }
                .disabled(session.macRequested)
            } footer: {
                Text("This device builds at reduced detail. Your Mac can rebuild the same capture with far more triangles once the project syncs; the steps here apply to it again.",
                     tableName: "Create", comment: "Build Model: what the Mac adds")
            }
        }
        .formStyle(.grouped)
        .scrollDismissesKeyboard(.interactively)
    }

    private var base: some View {
        Section {
            Toggle(isOn: $session.flatBase) { Text("Flat Base", tableName: "Create", comment: "Build Model: cuts the bottom flat") }
            if session.flatBase {
                LabeledContent {
                    Text("\(session.cutHeight, format: .number.precision(.fractionLength(1))) mm up", tableName: "Create",
                         comment: "Build Model: where the base is cut")
                        .monospacedDigit()
                } label: {
                    Text("Cut", tableName: "Create", comment: "Build Model: the cut's height")
                }
                Slider(value: $session.cutHeight, in: 0...max(session.maximumCutHeight, 0.1)) {
                    Text("Cut Height", tableName: "Create", comment: "Build Model: the cut's slider")
                }
                if abs(session.cutHeight - session.suggestedCutHeight) > 0.05 {
                    Button { session.cutHeight = session.suggestedCutHeight } label: {
                        Text("Back to the Suggestion", tableName: "Create", comment: "Build Model: the suggested cut")
                    }
                }
            }
        } header: {
            Text("Base", tableName: "Create", comment: "Build Model: the base's section")
        } footer: {
            Text("Cuts away the bottom and closes it flat, so the model sits on the bed. Thingforge suggests the lowest flat area.",
                 tableName: "Create", comment: "Build Model: what the flat base does")
        }
    }

    private var size: some View {
        Section {
            Picker(selection: $session.sizeTarget) {
                Text("As Scanned", tableName: "Create", comment: "Build Model: the scan's own size").tag(ScanModelSession.SizeTarget.asScanned)
                ForEach(session.dimensions) { dimension in
                    if let best = dimension.best {
                        Text(verbatim: "\(dimension.label): \(best.valueMM.formatted(.number.precision(.fractionLength(0...1)))) mm")
                            .tag(ScanModelSession.SizeTarget.dimension(dimension.id))
                    }
                }
                if case .typed(let mm) = session.sizeTarget {
                    Text("Typed: \(mm, format: .number.precision(.fractionLength(0...2))) mm", tableName: "Create",
                         comment: "Build Model: a typed size")
                        .tag(session.sizeTarget)
                }
            } label: {
                Text("Match", tableName: "Create", comment: "Build Model: what the size matches")
            }
            LabeledContent {
                HStack(spacing: Tokens.Spacing.s) {
                    TextField(value: $typedSize, format: .number.precision(.fractionLength(0...2)), prompt: Text(verbatim: "—")) {
                        Text("Size", tableName: "Create", comment: "Build Model: a typed size's field")
                    }
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .onSubmit(applyTyped)
                    Text(verbatim: "mm").foregroundStyle(.secondary).accessibilityHidden(true)
                    Button(action: applyTyped) { Text("Use", tableName: "Create", comment: "Build Model: uses the typed size") }
                        .disabled((typedSize ?? 0) <= 0)
                }
            } label: {
                Text("Enter a Size", tableName: "Create", comment: "Build Model: types a size")
            }
            if session.sizeTarget != .asScanned {
                Picker(selection: $session.sizeAxis) {
                    Text("Width", tableName: "Create", comment: "Build Model: along X").tag(MeshAxis.x)
                    Text("Depth", tableName: "Create", comment: "Build Model: along Y").tag(MeshAxis.y)
                    Text("Height", tableName: "Create", comment: "Build Model: along Z").tag(MeshAxis.z)
                } label: {
                    Text("Along", tableName: "Create", comment: "Build Model: the axis the size is along")
                }
                .pickerStyle(.segmented)
            }
            if let size = session.result?.bounds.size {
                LabeledContent {
                    Text(verbatim: "\(size.x.formatted(.number.precision(.fractionLength(1)))) × \(size.y.formatted(.number.precision(.fractionLength(1)))) × \(size.z.formatted(.number.precision(.fractionLength(1)))) mm")
                        .monospacedDigit()
                } label: {
                    Text("Size", tableName: "Create", comment: "Build Model: the model's size")
                }
            }
        } header: {
            Text("Size", tableName: "Create", comment: "Build Model: the size's section")
        } footer: {
            session.unitsStated
                ? Text("Object Capture scans come out at real size from LiDAR; match a measured dimension to be sure. Scaling keeps the proportions.",
                       tableName: "Create", comment: "Build Model: sizes from Object Capture")
                : Text("The file didn’t say its units, so Thingforge read it as meters. Match a measured dimension to be sure.",
                       tableName: "Create", comment: "Build Model: sizes without units")
        }
    }

    private var mesh: some View {
        Section {
            if let result = session.result {
                LabeledContent {
                    Text(result.triangleCount, format: .number)
                } label: {
                    Text("Triangles", tableName: "Create", comment: "Build Model: the mesh's triangle count")
                }
            }
            if let health = session.resultHealth {
                if health.isWatertight {
                    Label { Text("Watertight, ready to slice", tableName: "Create", comment: "Build Model: the mesh is closed") } icon: {
                        Image(systemName: "checkmark.seal").foregroundStyle(Tokens.Color.Status.success)
                    }
                } else {
                    Label {
                        Text("\(health.boundaryEdges + health.nonManifoldEdges) open or doubled edges left; the slicer will try to close them",
                             tableName: "Create", comment: "Build Model: the mesh has holes")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.warning)
                    }
                }
            }
            if let report = session.scan?.repairReport {
                if report.filledHoles > 0 {
                    Text("Closed ^[\(report.filledHoles) hole](inflect: true)", tableName: "Create", comment: "Build Model: repair")
                }
                if report.removedComponents > 0 {
                    Text("Removed ^[\(report.removedComponents) floating bit](inflect: true)", tableName: "Create", comment: "Build Model: repair")
                }
                if report.flippedFaces > 0 {
                    Text("Turned ^[\(report.flippedFaces) face](inflect: true) the right way", tableName: "Create", comment: "Build Model: repair")
                }
            }
        } header: {
            Text("Mesh", tableName: "Create", comment: "Build Model: the mesh's section")
        }
    }

    private func applyTyped() {
        guard let mm = typedSize, mm > 0, mm.isFinite else { return }
        session.sizeTarget = .typed(mm)
    }
}
