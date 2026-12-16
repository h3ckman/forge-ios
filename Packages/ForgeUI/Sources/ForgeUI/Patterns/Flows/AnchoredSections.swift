// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A long page in sections with the horizontal menu stuck under its bar as anchors: a chip
/// jumps to its section, and as the page scrolls the highlight follows the section at the top.
/// Both run through the scroll view's own position (`scrollPosition(id:)`), so the jump is the
/// system's scroll and nothing is tied to scrolling beyond it (`docs/ui-rules.md` rule 38). The
/// jump is quick with Reduce Motion (rule 39). Following the scroll is silent: the menu plays its
/// haptic only for a tap.
///
/// Use it on a page people read through and come back to: a model's details, a printer's
/// settings, the Gallery's rules. A page that switches between different content uses
/// `HorizontalMenu` with one selected instead.
public struct AnchoredSections<ID: Hashable & Sendable, Section: View>: View {
    private let items: [HorizontalMenu<ID>.Item]
    private let section: (ID) -> Section
    @State private var position: ID?
    @Environment(\.forgeMotion) private var motion

    /// - Parameters:
    ///   - items: the anchors, in the page's order; each is a chip and a section.
    ///   - section: draws the section for an anchor, header and all.
    public init(_ items: [HorizontalMenu<ID>.Item], @ViewBuilder section: @escaping (ID) -> Section) {
        self.items = items
        self.section = section
    }

    public var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                ForEach(items) { item in
                    section(item.id).id(item.id)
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
            if let first = items.first {
                HorizontalMenu(items, selection: Binding {
                    position ?? first.id
                } set: { id in
                    withAnimation(motion.resolveMovement(.forge(duration: Tokens.Motion.Duration.slow))) { position = id }
                })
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
        AnchoredSections([
            .init("about", title: Text(verbatim: "About")),
            .init("files", title: Text(verbatim: "Files")),
            .init("license", title: Text(verbatim: "License")),
        ]) { id in
            VStack(alignment: .leading) {
                Text(verbatim: id).font(.title2.bold())
                ForEach(0..<8, id: \.self) { Text(verbatim: "Line \($0)") }
            }
        }
        .navigationTitle(Text(verbatim: "Benchy"))
    }
}
