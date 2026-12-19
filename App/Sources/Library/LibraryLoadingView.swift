// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Library's first read: the grid laid out with sample cards that print themselves in (UI-47),
/// what's being read, and that nothing downloads.
struct LibraryLoadingView: View {
    /// The folder being read, as Files names it.
    let location: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                Label {
                    Text("Reading \(location)…")
                } icon: {
                    ProgressView()
                }
                .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: CardSize.regular.minimumWidth(for: typeSize)), spacing: Tokens.Spacing.m,
                                             alignment: .top)],
                          spacing: Tokens.Spacing.m) {
                    ForEach(0..<8, id: \.self) { index in
                        Button {} label: {
                            ModelCard(title: Text(verbatim: "Sample model \(index)"), source: Text(verbatim: "1 model · 1 G-code")) {
                                Rectangle().fill(.fill.tertiary)
                            }
                        }
                        .buttonStyle(.card)
                        .cardState(.loading)
                        .disabled(true)
                        .accessibilityHidden(true)
                    }
                }
                Text("Thingforge lists the folder without downloading your files.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
        .contentMargins(.vertical, Tokens.Spacing.s, for: .scrollContent)
        .scrollDisabled(true)
        .accessibilityIdentifier("library.loading")
    }
}

#if DEBUG
#Preview("Loading · compact") { NavigationStack { LibraryLoadingView(location: "iCloud Drive › 3d Printing") } }
#Preview("Loading · expanded") {
    NavigationStack { LibraryLoadingView(location: "iCloud Drive › 3d Printing") }
        .environment(\.horizontalSizeClass, .regular)
}
#Preview("Loading · AX5") {
    NavigationStack { LibraryLoadingView(location: "On My iPhone › Thingforge") }.dynamicTypeSize(.accessibility5)
}
#endif
