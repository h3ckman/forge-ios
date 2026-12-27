// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

/// The plate's one prominent action, at the bottom bar's trailing end: Slice; while slicing, its
/// progress with Cancel Slice; once a current slice has G-code, Print… (Export… with no printer),
/// which opens the hand-off; after an edit, Slice again.
struct PlateSliceButtonView: View {
    /// What the button does now, from the plate's model.
    enum Phase: Equatable {
        case choose(WorkspaceModel.InspectorPage)
        /// Slice; `enabled` is false while `sliceBlocker` says why.
        case slice(enabled: Bool)
        case slicing(progress: Double)
        case print
        case export
        /// A slice exists but the plate or its settings changed since.
        case stale
    }

    let model: WorkspaceModel
    /// A print is being started, so its page stays where it is.
    var isStartingPrint = false
    /// Opens the inspector at the hand-off page.
    let handOff: () -> Void
    @Environment(\.openHelp) private var openHelp
    private let firstSliceTip = FirstSliceTip()

    @MainActor static func phase(for model: WorkspaceModel) -> Phase {
        if case .slicing(let progress, _) = model.slice { return .slicing(progress: progress) }
        if model.hasGCode, !model.resultIsStale { return model.printer == nil ? .export : .print }
        if model.result != nil, model.resultIsStale { return .stale }
        return .slice(enabled: model.canSlice)
    }

    var body: some View {
        switch Self.phase(for: model) {
        case .choose: EmptyView()
        case .slicing(let progress):
            Button {
                model.cancelSlice()
            } label: {
                Label {
                    Text("Cancel Slice", tableName: "Plate", comment: "Plate: stops the slice in progress")
                } icon: {
                    ProgressView(value: progress)
                        .progressViewStyle(.circular)
                }
            }
            .labelStyle(.iconOnly)
            .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
            .accessibilityIdentifier("plate.cancel-slice")
        case .print, .export:
            let exports = model.printer == nil
            Button(action: handOff) {
                Label {
                    exports ? Text("Export…", tableName: "Plate", comment: "Plate: the slice's hand-off with no printer")
                            : Text("Print…", tableName: "Plate", comment: "Plate: the slice's hand-off to the printer")
                } icon: {
                    Image(systemName: exports ? "square.and.arrow.up" : "printer")
                }
            }
            .labelStyle(.titleOnly)
            .prominentButton(.glass)
            .popoverTip(firstSliceTip, arrowEdge: .bottom) { _ in
                firstSliceTip.invalidate(reason: .actionPerformed)
                openHelp(.slicing)
            }
            .disabled(isStartingPrint)
            .accessibilityIdentifier("plate.hand-off")
        case .slice(let enabled):
            sliceButton.disabled(!enabled)
        case .stale:
            sliceButton
        }
    }

    private var sliceButton: some View {
        Button {
            model.startSlice()
        } label: {
            Label {
                Text("Slice", tableName: "Plate", comment: "Plate: slices the plate")
            } icon: {
                Image(systemName: "square.stack.3d.up")
            }
        }
        .labelStyle(.titleOnly)
        .prominentButton(.glass)
        .help(Text("Slice (⌘R)", tableName: "Plate", comment: "Plate: the Slice button's pointer help"))
        .accessibilityIdentifier("plate.slice")
    }
}
