// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// Cards side by side are one size, and the rows in a card sit evenly
/// (h3ckman/forge-ios#412).
@Suite("Cards and their rows line up", .serialized) @MainActor
struct CardLayoutTests {
    static let width: CGFloat = 175

    @Test("A model card is as tall with a short title as with a long one", arguments: [CardSize.compact, .regular, .large])
    func modelCardsAreOneHeight(size: CardSize) {
        func card(_ title: String) -> some View {
            ModelCard(title: Text(verbatim: title), source: Text(verbatim: "Thingforge")) { Color.gray }.cardSize(size)
        }
        #expect(height(card("Hook")) == height(card("A rather long title that needs a second line")))
    }

    /// Its words lie over the picture, so room kept under a short title would lift them off its edge.
    @Test("A full-bleed card keeps no room under a short title")
    func fullBleedCardKeepsNoRoom() {
        func card(_ title: String) -> some View {
            ModelCard(title: Text(verbatim: title), source: Text(verbatim: "Thingforge")) { Color.gray }.cardSize(.fullBleed)
        }
        // Narrow enough that the words are taller than the picture's shape.
        #expect(height(card("Hook"), width: 120) < height(card("A rather long title"), width: 120))
    }

    @Test("A generator's tile is as tall with a short line as with a long one")
    func generatorTilesAreOneHeight() {
        func tile(_ title: String, _ line: String) -> some View {
            GeneratorShelfView.Tile(title: Text(verbatim: title), line: Text(verbatim: line)) { Color.gray }
        }
        #expect(height(tile("Box", "A box")) == height(tile("Box", "A spacer, round holder, box with a lid or block, to your sizes")))
    }

    /// The space over a row's words is the space under them, in the first row, between rows and
    /// in the last, whether or not a row opens something.
    @Test(arguments: [true, false])
    func rowsSitEvenly(opens: Bool) async throws {
        let frames = RowFrames()
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: RowsHost(opens: opens, frames: frames))
        window.isHidden = false
        defer { window.isHidden = true }
        try await Snapshot.frames(3)
        let card = try #require(frames.card), first = try #require(frames.rows[0]), last = try #require(frames.rows[1])
        let above = first.minY - card.minY, below = card.maxY - last.maxY, between = (last.minY - first.maxY) / 2
        #expect(abs(above - below) <= 1, "above \(above), below \(below)")
        #expect(abs(above - between) <= 1, "above \(above), half the space between rows \(between)")
    }

    @Test("A row that opens something is as tall as one that doesn't")
    func openingRowsAreAsTall() {
        let value = LabeledContent { Text(verbatim: "60%") } label: { Text(verbatim: "Part fan") }
        #expect(height(RowsCard { value }) == height(RowsCard { Button {} label: { value }.buttonStyle(.linkRow) }))
    }

    private func height(_ view: some View, width: CGFloat = width) -> CGFloat {
        UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }
}

@Observable @MainActor private final class RowFrames {
    var card: CGRect?
    var rows: [Int: CGRect] = [:]
}

private struct RowsHost: View {
    let opens: Bool
    let frames: RowFrames

    var body: some View {
        RowsCard {
            row(0)
            row(1)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.card = $0 }
        .padding()
    }

    @ViewBuilder private func row(_ index: Int) -> some View {
        if opens {
            Button {} label: { content(index) }.buttonStyle(.linkRow)
        } else {
            content(index)
        }
    }

    private func content(_ index: Int) -> some View {
        LabeledContent {
            EmptyView()
        } label: {
            VStack(alignment: .leading) {
                Text(verbatim: "New Plate")
                Text(verbatim: "An empty plate to add models to").font(.footnote)
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.rows[index] = $0 }
        }
    }
}
