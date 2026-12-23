// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit

/// The app's snapshot check (`Snapshot.Comparison.strict`) fails on the changes a person sees:
/// a changed accent, two rows swapped, a missing line of text (h3ckman/forge-ios#407). Each test
/// draws a small settings screen twice, once with the change, and compares them in memory; no
/// reference is written. It runs in the `Unit` plan too.
@Suite("Snapshot check", .serialized) @MainActor struct SnapshotCheckTests {
    @Test("The same picture drawn twice matches")
    func samePicture() async throws {
        let a = try await draw(SampleScreen())
        let b = try await draw(SampleScreen())
        #expect(Snapshot.mismatch(a, b, comparison: .strict) == nil)
    }

    @Test("A changed accent fails")
    func changedAccent() async throws {
        let a = try await draw(SampleScreen(accent: .orange))
        let b = try await draw(SampleScreen(accent: .blue))
        #expect(Snapshot.mismatch(a, b, comparison: .strict) != nil)
    }

    @Test("Two rows swapped fail")
    func swappedRows() async throws {
        let a = try await draw(SampleScreen())
        let b = try await draw(SampleScreen(rows: [SampleScreen.rows[1], SampleScreen.rows[0], SampleScreen.rows[2]]))
        #expect(Snapshot.mismatch(a, b, comparison: .strict) != nil)
    }

    @Test("A missing line of text fails")
    func missingLine() async throws {
        let a = try await draw(SampleScreen())
        let b = try await draw(SampleScreen(notes: Array(SampleScreen.notes.prefix(2))))
        #expect(Snapshot.mismatch(a, b, comparison: .strict) != nil)
    }

    private func draw(_ view: SampleScreen) async throws -> UIImage {
        try await AppSnapshot.render(view, in: .compact)
    }
}

/// A plate's settings, the size of a real screen: an action in the accent, three rows and a
/// footnote of three lines.
private struct SampleScreen: View {
    static let rows = [("Nozzle", "0.4 mm"), ("Layer height", "0.20 mm"), ("Infill", "15 %")]
    static let notes = ["Prints in about 2 hours.", "Uses about 14 g of filament.", "Supports aren't needed."]
    var accent: Color = .orange
    var rows = Self.rows
    var notes = Self.notes

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Slice") {}
                }
                Section {
                    ForEach(rows, id: \.0) { LabeledContent($0.0, value: $0.1) }
                } footer: {
                    // Last on the screen, so a missing line moves nothing below it.
                    VStack(alignment: .leading) {
                        ForEach(notes, id: \.self) { Text(verbatim: $0) }
                    }
                }
            }
            .navigationTitle("Plate")
        }
        .tint(accent)
    }
}
