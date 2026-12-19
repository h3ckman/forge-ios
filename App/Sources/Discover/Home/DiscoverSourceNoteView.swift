// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A source that failed, in place of its shelf, so a shelf never just goes missing: the site's
/// name, what happened, and the way back: Try Again, or Sign In when the site wants it.
struct DiscoverSourceNoteView: View {
    let note: DiscoverHomePhase.Note
    let retry: () async -> Void
    let signIn: () -> Void
    @State private var retrying = false

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                Text(verbatim: note.explanation)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if note.offersSignIn {
                    Button(action: signIn) {
                        Text("Sign In", tableName: "Discover", comment: "A failed source's note: signs in to the site again")
                    }
                    .actionButton(.secondary)
                    .accessibilityLabel(Text("Sign In to \(note.name)", tableName: "Discover",
                                             comment: "VoiceOver: a failed source's Sign In; the site's name"))
                } else {
                    Button {
                        retrying = true
                        Task {
                            await retry()
                            retrying = false
                        }
                    } label: {
                        Label {
                            Text("Try Again", tableName: "Discover", comment: "A failed source's note: loads Discover again")
                        } icon: {
                            if retrying { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                        }
                    }
                    .actionButton(.secondary)
                    .disabled(retrying)
                }
            }
        } label: {
            Label { Text(verbatim: note.name) } icon: { Image(systemName: "exclamationmark.icloud") }
        }
        .groupBoxStyle(.card())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("discover.note.\(note.source.rawValue)")
    }
}
