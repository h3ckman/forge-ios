// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What's New: a large title, a list of features as icon-tile rows with an optional Open
/// button each, and Continue, full width at the bottom (`docs/ui-rules.md` rules 24 and 36).
/// Present it in a sheet; Continue closes it. The full family (steps, links, hero, hand-off)
/// comes with the starter patterns.
public struct WhatsNewSheet: View {
    public struct Feature: Identifiable {
        public let id: String
        public let title: Text
        public let detail: Text
        public let systemImage: String
        public let color: Color
        public let open: (() -> Void)?

        public init(id: String, title: Text, detail: Text, systemImage: String, color: Color, open: (() -> Void)? = nil) {
            self.id = id
            self.title = title
            self.detail = detail
            self.systemImage = systemImage
            self.color = color
            self.open = open
        }
    }

    private let title: Text
    private let features: [Feature]
    private let openTitle: Text
    private let continueTitle: Text
    private let onContinue: () -> Void
    @State private var shown = false

    public init(title: Text, features: [Feature], openTitle: Text, continueTitle: Text, onContinue: @escaping () -> Void) {
        self.title = title
        self.features = features
        self.openTitle = openTitle
        self.continueTitle = continueTitle
        self.onContinue = onContinue
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                title
                    .textRole(.title)
                    .font(.largeTitle.bold())
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.top, Tokens.Spacing.xxl)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                    row(feature)
                        .opacity(shown ? 1 : 0)
                        .offset(y: shown ? 0 : Tokens.Spacing.l)
                        .paced(.forge(duration: Tokens.Motion.Duration.slow).delay(Double(index) * 0.06), value: shown)
                }
            }
            .padding(.horizontal, Tokens.Spacing.xl)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaBar(edge: .bottom) {
            Button(action: onContinue) { continueTitle.textRole(.button) }
                .actionButton(.primary, fillsWidth: true)
                .padding(.horizontal, Tokens.Spacing.xl)
                .padding(.bottom, Tokens.Spacing.l)
                .frame(maxWidth: 560)
        }
        .onAppear { shown = true }
    }

    private func row(_ feature: Feature) -> some View {
        HStack(alignment: .center, spacing: Tokens.Spacing.l) {
            IconTile(systemImage: feature.systemImage, color: feature.color)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                feature.title.textRole(.header).font(.headline)
                feature.detail.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let open = feature.open {
                Button(action: open) { openTitle.textRole(.button) }.actionButton(.secondary)
            }
        }
        .accessibilityElement(children: .contain)
    }
}
