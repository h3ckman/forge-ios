// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A short message that floats over the bottom of a page in a glass panel, with at most one
/// action. Pages show it through `.safeAreaInset(edge: .bottom)`, so the content scrolls clear
/// of it. Glass sits on the control layer, over the content (rule 33).
struct ListsBanner: View {
    let title: String
    let systemImage: String
    var actionTitle: String?
    var actionID = ""
    var action: () -> Void = {}

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            Label(title, systemImage: systemImage)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle {
                Button(actionTitle, action: action)
                    .fontWeight(.semibold)
                    .accessibilityIdentifier(actionID)
            }
        }
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.vertical, Tokens.Spacing.m)
        .glassEffect(.regular, in: .rect(cornerRadius: Tokens.Radius.xl))
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.bottom, Tokens.Spacing.s)
        .accessibilityElement(children: .contain)
    }
}

/// The banner after a removal that's easy to take back: Undo instead of a question first
/// (rule 21). It stays long enough to read and act on, and never goes while a snapshot draws.
struct ListsUndoBanner: View {
    struct Removal: Equatable {
        let item: ListSampleItem
        let index: Int
        let title: String
    }

    let context: EntryContext
    @Binding var removal: Removal?
    let undo: (Removal) -> Void
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGallerySnapshot) private var isSnapshot

    /// Reading time, not motion: it doesn't follow the motion speed.
    private static let shown = Duration.seconds(6)

    var body: some View {
        ZStack {
            if let removal {
                ListsBanner(title: context.text("Removed \(removal.title)"), systemImage: "trash",
                            actionTitle: context.text("Undo"), actionID: context.id("undo")) {
                    undo(removal)
                    self.removal = nil
                }
                .transition(motion.reduced ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .paced(.forge(), value: removal)
        .task(id: removal) {
            guard removal != nil, !isSnapshot else { return }
            try? await Task.sleep(for: Self.shown)
            if !Task.isCancelled { removal = nil }
        }
    }
}
