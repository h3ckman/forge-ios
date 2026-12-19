// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A long page in sections with the horizontal menu stuck under its bar as anchors: a chip
/// jumps to its section, and as the page scrolls the highlight follows the section at the top.
/// Both run through the scroll view's own position (`scrollPosition(id:)`), so the jump is the
/// system's scroll and nothing is tied to scrolling beyond it (`docs/conventions/ui.md` rule 38). The
/// jump is quick with Reduce Motion (rule 39). Following the scroll is silent: the menu plays its
/// haptic only for a tap.
///
/// Use it on a page people read through and come back to: a model's details, a printer's
/// settings, the Gallery's rules. A page that switches between different content uses
/// `HorizontalMenu` with one selected instead.
public struct AnchoredSections<ID: Hashable & Sendable, Anchors: View, Section: View>: View {
    private let anchors: Anchors
    private let section: (ID) -> Section
    @State private var position: ID?
    @Environment(\.forgeMotion) private var motion

    /// - Parameters:
    ///   - anchors: the anchors in the page's order, as `HorizontalMenu` takes them: each one
    ///     tagged with its section's id is a chip and a section.
    ///   - section: draws the section for an anchor, header and all.
    public init(@ViewBuilder anchors: () -> Anchors, @ViewBuilder section: @escaping (ID) -> Section) {
        self.anchors = anchors()
        self.section = section
    }

    public var body: some View {
        Group(subviews: anchors) { subviews in
            let ids = subviews.compactMap { $0.containerValues.tag(for: ID.self) }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                    ForEach(ids, id: \.self) { id in
                        section(id).id(id)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, Tokens.Spacing.l)
                // Room under the last section, so it too can reach the top and take the highlight.
                Color.clear
                    .containerRelativeFrame(.vertical) { height, _ in height / 2 }
                    .accessibilityHidden(true)
            }
            .scrollPosition(id: $position, anchor: .top)
            .stickyBar {
                if let first = ids.first {
                    HorizontalMenu(selection: Binding {
                        position ?? first
                    } set: { id in
                        withAnimation(motion.resolveMovement(.forge(duration: Tokens.Motion.Duration.slow))) { position = id }
                    }) {
                        anchors
                    }
                }
            }
        }
    }
}

public extension View {
    /// Cross-fades this view when `value` changes, at the kit's pace: the page under a
    /// horizontal menu as its chip changes. A quicker fade with Reduce Motion (rule 39).
    func crossFades<V: Hashable>(on value: V) -> some View {
        modifier(CrossFade(value: value))
    }
}

private struct CrossFade<V: Hashable>: ViewModifier {
    let value: V

    func body(content: Content) -> some View {
        ZStack {
            content
                .id(value)
                .transition(.opacity)
        }
        .paced(.forge(duration: Tokens.Motion.Duration.standard), value: value)
    }
}

#Preview("Anchored sections") {
    NavigationStack {
        AnchoredSections {
            Text(verbatim: "About").tag("about")
            Text(verbatim: "Files").tag("files")
            Text(verbatim: "License").tag("license")
        } section: { id in
            VStack(alignment: .leading) {
                Text(verbatim: id).font(.title2.bold())
                ForEach(0..<8, id: \.self) { Text(verbatim: "Line \($0)") }
            }
        }
        .navigationTitle(Text(verbatim: "Benchy"))
    }
}
