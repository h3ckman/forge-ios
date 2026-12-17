// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What goes in the tab bar's bottom accessory: a symbol, a title and a detail above the full
/// bar, and the symbol with a short detail inline beside the minimized bar (`docs/conventions/ui.md`
/// rule 6). Wrap it in a `Button` that opens its live page; the system draws the glass.
public struct AccessoryStatus: View {
    /// How the symbol draws attention: it wiggles once when `change` changes, breathes while
    /// `ongoing` is on, and wiggles repeatedly while `pointing` is on (a tip pointing at it).
    /// All of it follows the motion policy, and holds still when motion is reduced (rule 39).
    public struct Attention: Equatable, Sendable {
        public var change: Int
        public var ongoing: Bool
        public var pointing: Bool
        public init(change: Int = 0, ongoing: Bool = false, pointing: Bool = false) {
            self.change = change
            self.ongoing = ongoing
            self.pointing = pointing
        }
    }

    private let systemImage: String
    private let title: Text
    private let detail: Text
    private let inlineDetail: Text?
    private let progress: Double?
    private let attention: Attention
    @Environment(\.forgeMotion) private var motion
    #if os(iOS)
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    #endif

    /// - Parameters:
    ///   - inlineDetail: what's left when the bar minimizes; the detail if nil.
    ///   - progress: 0…1 for a ring beside the symbol, such as a print's.
    ///   - attention: when the symbol animates to draw the eye.
    public init(systemImage: String, title: Text, detail: Text, inlineDetail: Text? = nil, progress: Double? = nil,
                attention: Attention = Attention()) {
        self.systemImage = systemImage
        self.attention = attention
        self.title = title
        self.detail = detail
        self.inlineDetail = inlineDetail
        self.progress = progress
    }

    public var body: some View {
        Group {
            if isInline {
                HStack(spacing: Tokens.Spacing.s) {
                    symbol
                    (inlineDetail ?? detail).textRole(.body).lineLimit(1)
                }
            } else {
                HStack(spacing: Tokens.Spacing.s) {
                    symbol
                    title.textRole(.body).fontWeight(.semibold).lineLimit(1)
                    Spacer(minLength: Tokens.Spacing.s)
                    detail.textRole(.body).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
        // The label's color, not the tint a button gives its label, so the detail's `.secondary`
        // is the secondary label color, legible on the accessory's glass (rule 41).
        .foregroundStyle(Color.primary)
        .font(.subheadline)
        .padding(.horizontal, Tokens.Spacing.l)
        .frame(maxHeight: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityShowsLargeContentViewer {
            Label { title } icon: { Image(systemName: systemImage) }
        }
    }

    private var symbol: some View {
        Image(systemName: systemImage)
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(.tint)
            .symbolEffect(.wiggle, options: effectOptions, value: plays ? attention.change : 0)
            .symbolEffect(.breathe, options: effectOptions, isActive: plays && attention.ongoing && !attention.pointing)
            .symbolEffect(.wiggle, options: effectOptions.repeat(.periodic(delay: 1.2)), isActive: plays && attention.pointing)
            .overlay {
                if let progress {
                    // The detail says how far, so the ring stays out of VoiceOver.
                    ProgressView(value: min(max(progress, 0), 1))
                        .progressViewStyle(.ring(lineWidth: Self.ringWidth, track: false))
                        .padding(-(Tokens.Spacing.xs + Self.ringWidth / 2))
                        .accessibilityHidden(true)
                }
            }
    }

    private static let ringWidth: Double = 2

    private var plays: Bool { !motion.reduced && motion.speed > 0 }

    private var effectOptions: SymbolEffectOptions { motion.speed == 1 ? .default : .speed(motion.speed) }

    private var isInline: Bool {
        #if os(iOS)
        placement == .inline
        #else
        false
        #endif
    }
}
