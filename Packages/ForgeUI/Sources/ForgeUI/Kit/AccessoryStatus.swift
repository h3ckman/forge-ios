// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What goes in the tab bar's bottom accessory: a symbol, a title and a detail above the full
/// bar, and the symbol with a short detail inline beside the minimized bar (`docs/ui-rules.md`
/// rule 6). Wrap it in a `Button` that opens its live page; the system draws the glass.
public struct AccessoryStatus: View {
    private let systemImage: String
    private let title: Text
    private let detail: Text
    private let inlineDetail: Text?
    private let progress: Double?
    #if os(iOS)
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    #endif

    /// - Parameters:
    ///   - inlineDetail: what's left when the bar minimizes; the detail if nil.
    ///   - progress: 0…1 for a ring beside the symbol, such as a print's.
    public init(systemImage: String, title: Text, detail: Text, inlineDetail: Text? = nil, progress: Double? = nil) {
        self.systemImage = systemImage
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
        .font(.subheadline)
        .padding(.horizontal, Tokens.Spacing.l)
        .frame(maxHeight: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var symbol: some View {
        Image(systemName: systemImage)
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(.tint)
            .overlay {
                if let progress {
                    Circle().trim(from: 0, to: progress).stroke(.tint, lineWidth: 2).rotationEffect(.degrees(-90))
                        .padding(-Tokens.Spacing.xs)
                }
            }
    }

    private var isInline: Bool {
        #if os(iOS)
        placement == .inline
        #else
        false
        #endif
    }
}
