// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import SwiftUI

// Scan's photo mode over the camera (docs/plans/create-camera.md, E4): the lens choice
// *Macro · 1× · 2× · 5×*, the *Macro* badge while the ultra-wide is active, and the focus
// square where a tap focused (a long press locks it: "AE/AF Lock"). The state is CaptureKit's
// `PhotoControls`, shared with Camera Control's lens picker.

/// Where the person last focused, in the camera view's coordinates.
struct FocusMark: Equatable, Identifiable {
    var point: CGPoint
    var locked: Bool
    let id = UUID()
}

/// The *Macro* badge and the lens choice, one row above Scan's photo line.
struct LensRow: View {
    let controls: PhotoControls

    var body: some View {
        // Side by side where they fit, the badge above the picker where they don't (large text).
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { content }
            VStack(spacing: 8) { content }
        }
        // Camera chrome: it grows with the text size, but not past what fits over the camera.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .animation(.snappy, value: controls.isMacroActive)
    }

    @ViewBuilder private var content: some View {
        if controls.isMacroActive {
            MacroBadge()
                .transition(.scale.combined(with: .opacity))
        }
        if controls.lenses.count > 1 {
            LensChoice(controls: controls)
        }
    }
}

/// *Macro* in a small capsule, as the Camera app marks its macro mode.
struct MacroBadge: View {
    var body: some View {
        Label("Macro", systemImage: "camera.macro")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.yellow)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .glassEffect(.regular, in: .capsule)
            .accessibilityLabel("Macro is on")
    }
}

/// *Macro · 1× · 2× · 5×*: a segmented picker over the camera.
struct LensChoice: View {
    let controls: PhotoControls

    var body: some View {
        Picker("Lens", selection: Binding(get: { controls.selected }, set: { controls.select($0) })) {
            ForEach(controls.lenses) { lens in
                Self.label(lens).tag(lens)
            }
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .glassEffect(.regular, in: .capsule)
    }

    @ViewBuilder static func label(_ lens: PhotoLens) -> some View {
        if lens.kind == .macro {
            Label("Macro", systemImage: "camera.macro")
        } else {
            Text(factorText(lens.factor))
                .accessibilityLabel(Text("\(factorText(lens.factor)) zoom"))
        }
    }

    /// `1×`, `5×`; `2.5×` keeps its decimal.
    static func factorText(_ factor: Double) -> String {
        let number = factor.rounded() == factor
            ? String(Int(factor))
            : factor.formatted(.number.precision(.fractionLength(1)))
        return number + "×"
    }
}

/// The yellow square where a tap focused; locked, it says so above it.
struct FocusSquare: View {
    let mark: FocusMark
    var size: CGFloat = 76

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 2)
                .stroke(.yellow, lineWidth: 1.5)
                .frame(width: size, height: size)
            if mark.locked {
                Text("AE/AF Lock")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.yellow, in: .rect(cornerRadius: 3))
                    .fixedSize()
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .offset(y: -24)
            }
        }
        .frame(width: size, height: size)
        .position(mark.point)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel(mark.locked ? Text("Focus and exposure locked") : Text("Focused here"))
    }
}

#Preview("Lens row · macro on") {
    ZStack {
        Color(white: 0.2).ignoresSafeArea()
        VStack(spacing: 20) {
            LensRow(controls: PhotoControls(hardware: .proWithLiDAR))
            LensRow(controls: PhotoControls(lenses: PhotoLensHardware.proWithLiDAR.lenses, isMacroActive: true))
            LensRow(controls: PhotoControls(hardware: .dualWide))
        }
    }
}

#Preview("Focus square") {
    ZStack {
        Color(white: 0.2).ignoresSafeArea()
        FocusSquare(mark: FocusMark(point: CGPoint(x: 120, y: 200), locked: false))
        FocusSquare(mark: FocusMark(point: CGPoint(x: 260, y: 420), locked: true))
    }
}
