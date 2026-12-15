// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A progress view as steps, for a welcome or a setup wizard: one capsule per step, the done ones
/// in the tint, and the current value label beside them.
public struct StepsProgressViewStyle: ProgressViewStyle {
    private let count: Int

    public init(count: Int) { self.count = count }

    public func makeBody(configuration: Configuration) -> some View {
        let filled = Int(((configuration.fractionCompleted ?? 0) * Double(count)).rounded())
        HStack(spacing: Tokens.Spacing.s) {
            HStack(spacing: Tokens.Spacing.xs) {
                ForEach(0..<count, id: \.self) { step in
                    Capsule()
                        .fill(step < filled ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                        .frame(height: StyleMetrics.stepHeight)
                }
            }
            configuration.currentValueLabel
                .textRole(.number)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

public extension ProgressViewStyle where Self == StepsProgressViewStyle {
    /// One capsule per step: `ProgressView(value: 2, total: 5).progressViewStyle(.steps(5))`.
    static func steps(_ count: Int) -> StepsProgressViewStyle { StepsProgressViewStyle(count: count) }
}
