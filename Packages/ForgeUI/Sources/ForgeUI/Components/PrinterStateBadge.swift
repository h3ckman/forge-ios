// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A printer's state as a tinted capsule: a symbol, a word, and an optional detail
/// (a percentage, a temperature). Color is never the only cue: each state has its own
/// symbol and word. The color is the state's printer color token (rule 32), and the
/// symbol moves as the symbol language says (`PrinterStateSymbol`): heating's flame fills from
/// the base up, printing breathes, paused replaces the printer, done draws its check on, an
/// error wiggles once. A detail that's a number rolls in place when it changes. Spec: forge `design/components/printer-state-badge.md`.
public struct PrinterStateBadge: View {
    /// The states every Forge app shows, with the printer color tokens.
    public enum State: String, CaseIterable, Hashable, Sendable {
        case offline, idle, heating, printing, paused, error, done

        /// The word for the state.
        public var title: String {
            switch self {
            case .offline: String(localized: "Not connected", bundle: .module, comment: "Printer state")
            case .idle: String(localized: "Ready", bundle: .module, comment: "Printer state: connected, nothing printing")
            case .heating: String(localized: "Heating", bundle: .module, comment: "Printer state")
            case .printing: String(localized: "Printing", bundle: .module, comment: "Printer state")
            case .paused: String(localized: "Paused", bundle: .module, comment: "Printer state")
            case .error: String(localized: "Error", bundle: .module, comment: "Printer state")
            case .done: String(localized: "Finished", bundle: .module, comment: "Printer state: the print finished")
            }
        }

        /// The SF Symbol for the state, from the symbol language (forge `docs/plans/polish/00-phase-0.md`,
        /// "Symbols"). Ready and printing share the printer, outline and filled; the check is the
        /// outline one, whose strokes Draw On follows.
        public var systemImage: String {
            switch self {
            case .offline: "wifi.slash"
            case .idle: "printer"
            case .heating: "flame.fill"
            case .printing: "printer.fill"
            case .paused: "pause.circle.fill"
            case .error: "exclamationmark.triangle.fill"
            case .done: "checkmark.circle"
            }
        }

        /// The state's color token.
        public var color: AdaptiveColor {
            switch self {
            case .offline: Tokens.Color.Printer.offline
            case .idle: Tokens.Color.Printer.idle
            case .heating: Tokens.Color.Printer.heating
            case .printing: Tokens.Color.Printer.printing
            case .paused: Tokens.Color.Printer.paused
            case .error: Tokens.Color.Printer.error
            case .done: Tokens.Color.Printer.done
            }
        }
    }

    private let state: State
    private let label: Text?
    private let detail: Text?
    private let rolling: Double?

    /// - Parameters:
    ///   - label: Replaces the state's word when a screen knows more ("Halted", "Starting up").
    ///   - detail: Shown after the word: progress, a temperature.
    public init(_ state: State, label: Text? = nil, detail: Text? = nil) {
        self.init(state, label: label, detail: detail, rolling: nil)
    }

    /// - Parameter rolling: The number behind `detail`, so its digits roll in place when it changes.
    public init(_ state: State, label: Text? = nil, detail: Text?, rolling: Double?) {
        self.state = state
        self.label = label
        self.detail = detail
        self.rolling = rolling
    }

    public var body: some View {
        Label {
            HStack(spacing: Tokens.Spacing.xs) {
                (label ?? Text(state.title)).textRole(.button)
                    .contentTransition(.interpolate)
                if let detail { detail.textRole(.number).rollingNumber(rolling ?? 0) }
            }
        } icon: {
            PrinterStateSymbol(state)
        }
        .labelStyle(BadgeLabelStyle(color: Color(state.color)))
    }
}

/// iOS's `Label`, drawn as a tinted capsule: the icon and title in the color, on the color at
/// 15%. VoiceOver reads it as one element, the title.
struct BadgeLabelStyle: LabelStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Tokens.Spacing.xs) {
            configuration.icon
            configuration.title
        }
        .font(.forge(Tokens.Typography.callout).weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, Tokens.Spacing.s)
        .padding(.vertical, Tokens.Spacing.xs)
        .background(color.opacity(0.15), in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
private struct BadgeGallery: View {
    var body: some View {
        PreviewGallery {
            PreviewCell(title: "Every state") {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    ForEach(PrinterStateBadge.State.allCases, id: \.self) { PrinterStateBadge($0) }
                }
            }
            PreviewCell(title: "With detail and a custom word") {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    PrinterStateBadge(.printing, detail: Text(verbatim: "62 %"))
                    PrinterStateBadge(.heating, detail: Text(verbatim: "184 / 210 °C"))
                    PrinterStateBadge(.error, label: Text(verbatim: "Halted"))
                }
            }
        }
    }
}

#Preview("Compact", traits: .fixedLayout(width: 393, height: 852)) { BadgeGallery() }
#Preview("Compact height", traits: .fixedLayout(width: 852, height: 393)) { BadgeGallery() }
#Preview("Medium", traits: .fixedLayout(width: 744, height: 1133)) { BadgeGallery() }
#Preview("Expanded", traits: .fixedLayout(width: 1180, height: 820)) { BadgeGallery() }
#Preview("Large", traits: .fixedLayout(width: 1366, height: 1024)) { BadgeGallery() }
#Preview("Large text", traits: .fixedLayout(width: 393, height: 852)) {
    BadgeGallery().environment(\.dynamicTypeSize, .accessibility3)
}
#Preview("Dark", traits: .fixedLayout(width: 393, height: 852)) { BadgeGallery().preferredColorScheme(.dark) }
#endif
