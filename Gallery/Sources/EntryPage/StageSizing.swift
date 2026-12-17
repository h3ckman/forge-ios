// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// How big the stage draws an inline entry: its control size, a forced width and height, its
/// padding and the margins of scroll views inside. The ranges go well past sensible on purpose,
/// to show where a piece breaks; Stress breaks it at once, Reset puts it back.
struct StageSizing: Equatable {
    enum Size: String, CaseIterable, Identifiable {
        case designed, mini, small, regular, large, extraLarge
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .designed: "As designed"
            case .mini: "Mini"
            case .small: "Small"
            case .regular: "Regular"
            case .large: "Large"
            case .extraLarge: "Extra Large"
            }
        }
        var controlSize: ControlSize? {
            switch self {
            case .designed: nil
            case .mini: .mini
            case .small: .small
            case .regular: .regular
            case .large: .large
            case .extraLarge: .extraLarge
            }
        }
    }

    var size = Size.designed
    var width: Double?
    var height: Double?
    var padding: Double?
    var margins: Double?

    /// Everything a piece shouldn't have to survive, at once.
    static let stress = StageSizing(size: .mini, width: 88, height: 72, padding: 0, margins: 0)

    var isDesigned: Bool { self == StageSizing() }

    /// The width and height sliders' range: from too small for anything to far past a window.
    static let lengths: ClosedRange<Double> = 16...1600
    static let spacings: ClosedRange<Double> = 0...120
}

extension View {
    /// Draws an entry on its `stage` at `sizing`. As designed, it keeps its stage kind's padding
    /// and a scroll view's own margins; the size controls override them.
    @ViewBuilder func stageSizing(_ sizing: StageSizing, on stage: StageKind) -> some View {
        let sized = frame(width: sizing.width.map { CGFloat($0) }, height: sizing.height.map { CGFloat($0) })
            .onStage(stage, padding: sizing.padding.map { CGFloat($0) })
            .contentMargins(sizing.margins.map { _ in .all } ?? [], CGFloat(sizing.margins ?? 0), for: .scrollContent)
        if let size = sizing.size.controlSize {
            sized.controlSize(size)
        } else {
            sized
        }
    }
}

/// The Controls panel's Size section.
struct StageSizingControls: View {
    @Binding var sizing: StageSizing
    let stress: () -> Void
    let reset: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Section {
            Picker(selection: $sizing.size) {
                ForEach(StageSizing.Size.allCases) { Text($0.name).tag($0) }
            } label: {
                Label("Control size", systemImage: "textformat.size")
            }
            length(Text("Width"), systemImage: "arrow.left.and.right", value: $sizing.width, range: StageSizing.lengths)
            length(Text("Height"), systemImage: "arrow.up.and.down", value: $sizing.height, range: StageSizing.lengths)
            length(Text("Padding"), systemImage: "square.dashed", value: $sizing.padding, range: StageSizing.spacings)
            length(Text("Margins"), systemImage: "rectangle.inset.filled", value: $sizing.margins, range: StageSizing.spacings)
            // Side by side up to XXL, one above the other from XXXL, where the panel is too narrow
            // for both and their words would break.
            let buttons = typeSize >= .xxxLarge ? AnyLayout(VStackLayout(alignment: .leading))
                                                : AnyLayout(HStackLayout())
            buttons {
                stressButton
                if typeSize < .xxxLarge { Spacer() }
                resetButton
            }
        } header: {
            Text("Size")
        } footer: {
            Text("The ranges go past sensible on purpose, to show where a piece breaks. Stress sets the smallest size, a tiny frame, no padding, the longest text and the most items.")
        }
    }

    private var stressButton: some View {
        Button("Stress", systemImage: "bolt.trianglebadge.exclamationmark", action: stress)
            .buttonStyle(.bordered)
            .accessibilityIdentifier("controls.stress")
    }

    private var resetButton: some View {
        Button("Reset", systemImage: "arrow.counterclockwise", action: reset)
            .buttonStyle(.bordered)
            .accessibilityIdentifier("controls.reset")
    }

    /// A length that's either as designed (off) or a slider value.
    private func length(_ title: Text, systemImage: String, value: Binding<Double?>, range: ClosedRange<Double>) -> some View {
        let isOn = Binding(get: { value.wrappedValue != nil },
                           set: { value.wrappedValue = $0 ? (range.upperBound > 200 ? 320 : 16) : nil })
        let label = Label { title } icon: { Image(systemName: systemImage) }
        let reading = value.wrappedValue.map { Text("\(Int($0)) pt").monospacedDigit().foregroundStyle(.secondary) }
        return VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            // The label, its reading and the switch on one line while they fit; else the switch
            // under them, still titled for VoiceOver, so no word breaks at large text.
            ViewThatFits(in: .horizontal) {
                Toggle(isOn: isOn) {
                    HStack {
                        label
                        Spacer()
                        reading
                    }
                }
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    label.accessibilityHidden(true)
                    reading
                    Toggle(isOn: isOn) { title }
                        .labelsHidden()
                }
            }
            if let current = value.wrappedValue {
                Slider(value: Binding(get: { current }, set: { value.wrappedValue = $0 }), in: range, step: 1) { title }
            }
        }
    }
}
