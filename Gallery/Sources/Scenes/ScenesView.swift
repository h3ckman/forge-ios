// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Scenes: demo screens built only from kit pieces. They arrive in Phase 0b; until then the
/// tab says so, with the nine that are planned.
struct ScenesView: View {
    private let planned: [(LocalizedStringResource, String, Color)] = [
        ("Printer dashboard", "printer.fill", .orange),
        ("Library", "books.vertical.fill", .indigo),
        ("Discover", "sparkles", .purple),
        ("Model page", "cube.fill", .teal),
        ("Add a printer", "plus.circle.fill", .blue),
        ("Settings", "gearshape.fill", .gray),
        ("Plate editor", "square.3.layers.3d", .green),
        ("Capture", "camera.viewfinder", .pink),
        ("First launch and What's New", "hand.wave.fill", .yellow),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Tokens.Spacing.xxl) {
                    ContentUnavailableView {
                        Label("Scenes Come Next", systemImage: "theatermasks")
                    } description: {
                        Text("Scenes combine kit pieces into live Thingforge screens with sample data. The nine below arrive in Phase 0b.")
                    }
                    FlowLayout(spacing: Tokens.Spacing.s, lineSpacing: Tokens.Spacing.s) {
                        ForEach(Array(planned.enumerated()), id: \.offset) { _, scene in
                            Label { Text(scene.0) } icon: { IconTile(systemImage: scene.1, color: scene.2, size: .small) }
                                .font(.subheadline)
                                .padding(.trailing, Tokens.Spacing.m)
                                .padding(Tokens.Spacing.xs)
                                .background(Backdrop.groupedSurface, in: .capsule)
                        }
                    }
                    .padding(.horizontal, Tokens.Spacing.l)
                }
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Tokens.Spacing.xxl)
            }
            .background(Backdrop.groupedBackground)
            .navigationTitle("Scenes")
        }
    }
}
