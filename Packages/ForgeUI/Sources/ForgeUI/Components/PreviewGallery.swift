// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import SwiftUI

/// Component previews in a window of each layout class: one column when compact, a grid of
/// column-wide cells otherwise, so every component shows at the widths containers give it.
struct PreviewGallery<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView { Arrangement { content }.padding(Tokens.Spacing.l) }
            .background(Tokens.Color.background)
            .measuresWorkspaceLayout()
    }

    private struct Arrangement<Cells: View>: View {
        @ViewBuilder var cells: Cells
        @Environment(\.workspaceLayout) private var layout

        var body: some View {
            if layout == .compact {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xl) { cells }
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Tokens.Size.inspectorWidth), spacing: Tokens.Spacing.l,
                                             alignment: .topLeading)],
                          alignment: .leading, spacing: Tokens.Spacing.xl) { cells }
            }
        }
    }
}

/// A labelled cell in a preview gallery.
struct PreviewCell<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(verbatim: title).font(.forge(Tokens.Typography.caption)).foregroundStyle(Tokens.Color.Text.secondary)
            content
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.Color.surface, in: .rect(cornerRadius: Tokens.Radius.l))
    }
}
#endif
