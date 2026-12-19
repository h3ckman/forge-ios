// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import SwiftUI

/// Scan's lens choice, Macro · 1× · 2× · 5× as the phone has them: dark glass circles over the
/// bottom of the feed, as Camera draws its zoom stops, the chosen one in the accent (UI-48).
/// App-side because the kit's `ZoomDial` has stops only, no Macro and no lens names (kit gap 3).
/// The state is CaptureKit's `PhotoControls`, shared with Camera Control's lens picker.
struct LensPickerView: View {
    let controls: PhotoControls

    var body: some View {
        if controls.lenses.count > 1 {
            GlassEffectContainer(spacing: Tokens.Spacing.xs) {
                HStack(spacing: Tokens.Spacing.xs) {
                    ForEach(controls.lenses) { lens in
                        stop(lens)
                    }
                }
            }
            // Camera chrome: it grows with the text, but not past what fits over the camera.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Lens", tableName: "Create", comment: "Camera: the lens choice, spoken"))
            .sensoryFeedback(.selection, trigger: controls.selected)
            .accessibilityIdentifier("create.camera.lens")
        }
    }

    private func stop(_ lens: PhotoLens) -> some View {
        let selected = lens == controls.selected
        return Button {
            controls.select(lens)
        } label: {
            Group {
                if lens.kind == .macro {
                    Image(systemName: "camera.macro")
                } else {
                    Text(verbatim: Self.factorText(lens.factor))
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                }
            }
            .frame(width: 36, height: 36)
            .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.white))
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(lens.kind == .macro
                            ? Text("Macro", tableName: "Create", comment: "Camera: the macro lens")
                            : Text("\(Self.factorText(lens.factor)) zoom", tableName: "Create", comment: "Camera: a zoom stop, spoken"))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityShowsLargeContentViewer()
    }

    /// `1×`, `5×`; `2.5×` keeps its decimal.
    static func factorText(_ factor: Double) -> String {
        let number = factor.rounded() == factor ? String(Int(factor)) : factor.formatted(.number.precision(.fractionLength(1)))
        return number + "×"
    }
}
