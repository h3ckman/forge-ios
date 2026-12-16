// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// About, below the stage: when to use it and when not, its rules as chips, where it's used,
/// what it's built from, how it moves, the code, its checks and its history.
struct AboutEntry: View {
    let entry: GalleryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
            section("When to Use It", systemImage: "hand.thumbsup") {
                Text(entry.whenToUse)
            }
            section("When Not To", systemImage: "hand.raised") {
                Text(entry.whenNotToUse)
            }
            section("Rules", systemImage: "list.number") {
                FlowLayout {
                    ForEach(entry.rules, id: \.self) { RuleChip(number: $0) }
                }
            }
            section("Used In", systemImage: "app.connected.to.app.below.fill") {
                if entry.usedIn.isEmpty {
                    Text("No app screen uses it yet.").foregroundStyle(.secondary)
                } else {
                    FlowLayout {
                        ForEach(Array(entry.usedIn.enumerated()), id: \.offset) { _, screen in
                            Text(screen).font(.subheadline)
                                .padding(.horizontal, Tokens.Spacing.s).padding(.vertical, Tokens.Spacing.xxs)
                                .background(.quaternary, in: .capsule)
                        }
                    }
                }
            }
            section("Built From", systemImage: "shippingbox") {
                FlowLayout {
                    ForEach(entry.builtFrom, id: \.self) { part in
                        Text(verbatim: part).font(.subheadline.monospaced())
                            .padding(.horizontal, Tokens.Spacing.s).padding(.vertical, Tokens.Spacing.xxs)
                            .background(.quaternary, in: .capsule)
                    }
                }
            }
            section("How It Moves", systemImage: "wind") {
                Text(entry.motion)
            }
            section("Code", systemImage: "chevron.left.forwardslash.chevron.right") {
                CodeBlock(entry.snippet, copyTitle: Text("Copy"), copiedTitle: Text("Copied"))
            }
            section("Checks", systemImage: "checkmark.shield") {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    check(Text("Snapshots"), passed: entry.layer != .scene,
                          detail: Text("\(entry.variants.count + entry.states.count - 1) pictures, five environments"))
                    check(Text("Accessibility audit"), passed: nil, detail: Text("Phase 0c"))
                    check(Text("Contrast"), passed: nil, detail: Text("Phase 0c"))
                    check(Text("Hit targets"), passed: nil, detail: Text("Phase 0c"))
                }
            }
            section("History", systemImage: "clock") {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    LabeledContent("Added") { Text(verbatim: entry.added) }
                    LabeledContent("Changed") { Text(verbatim: entry.changed) }
                    if !entry.openIssues.isEmpty {
                        LabeledContent("Open issues") {
                            Text(verbatim: entry.openIssues.map { "#\($0)" }.joined(separator: ", "))
                        }
                    }
                }
                .font(.subheadline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Tokens.Spacing.l)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
    }

    private func section(_ title: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    /// A check's row: a tick when it passed, a clock when it comes later, a warning when it failed.
    private func check(_ title: Text, passed: Bool?, detail: Text) -> some View {
        HStack {
            Image(systemName: passed == true ? "checkmark.circle.fill" : passed == false ? "exclamationmark.triangle.fill" : "clock")
                .foregroundStyle(passed == true ? AnyShapeStyle(Tokens.Color.Status.success)
                                 : passed == false ? AnyShapeStyle(Tokens.Color.Status.warning) : AnyShapeStyle(.secondary))
            title
            Spacer()
            detail.foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}
