// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Continue, at the top of Library (Books' Continue): the newest plate in progress as one card
/// that opens it as it was left, See All when there are more, and Discard in its menu, which
/// asks first (UI-21). Nothing when no plate is kept.
struct LibraryContinueCardView: View {
    let store: KeptPlates
    @State private var seeingAll = false
    @State private var discarding: KeptPlate?
    @State private var confirmsDiscard = false
    @State private var openError: String?
    @State private var showsOpenError = false
    @ScaledMetric(relativeTo: .body) private var side = 56
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let newest = store.plates.first {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Continue", tableName: "Library", comment: "Library: the heading over the newest plate in progress")
                        .font(.title3.bold())
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if store.plates.count > 1 {
                        Button {
                            seeingAll = true
                        } label: {
                            Text("See All", tableName: "Library", comment: "Library: shows every plate in progress")
                        }
                        // In List's rows too, where a default button takes the whole row's tap
                        // and loses the tint.
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("library.continue.see-all")
                    }
                }
                Button { open(newest) } label: { card(newest) }
                    .buttonStyle(.card)
                    .contextMenu {
                        Button(role: .destructive) {
                            discarding = newest
                        } label: {
                            Label { Text("Discard", tableName: "Library", comment: "Library: deletes a plate in progress") } icon: { Image(systemName: "trash") }
                        }
                    }
                    .accessibilityHint(Text("Opens the plate as you left it.", tableName: "Library", comment: "Library: the Continue card's hint"))
                    .accessibilityIdentifier("library.continue")
            }
            .sheet(isPresented: $seeingAll) {
                LibraryPlatesInProgressView(store: store)
            }
            .onChange(of: discarding) { _, plate in confirmsDiscard = plate != nil }
            .onChange(of: confirmsDiscard) { _, shown in if !shown { discarding = nil } }
            .confirmationDialog(Text("Discard \(discarding?.title ?? "")?", tableName: "Library", comment: "Library: asks before discarding a plate in progress"),
                                isPresented: $confirmsDiscard, titleVisibility: .visible, presenting: discarding) { plate in
                Button(role: .destructive) {
                    store.discard(plate)
                } label: {
                    Text("Discard", tableName: "Library", comment: "Library: confirms discarding a plate")
                }
            } message: { _ in
                Text("Its objects and settings are deleted. Files in Library aren't touched.", tableName: "Library",
                     comment: "Library: what discarding a plate in progress does")
            }
            .alert(Text("This Plate Couldn't Be Opened", tableName: "Library", comment: "Library: a plate in progress failed to open"),
                   isPresented: $showsOpenError, presenting: openError) { _ in
                Button {} label: { Text("OK", tableName: "Library", comment: "Library: closes the alert") }
            } message: { error in
                Text(error)
            }
        }
    }

    private func card(_ plate: KeptPlate) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
        return layout {
            picture(plate)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text("\(plate.title) · ^[\(plate.objectCount) object](inflect: true)", tableName: "Library",
                     comment: "Library: the plate in progress's title, then its object count")
                    .font(.headline)
                Text("Unsaved · \(plate.kept, format: .relative(presentation: .named, unitsStyle: .abbreviated))", tableName: "Library",
                     comment: "Library: when the plate in progress was kept")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
        }
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func picture(_ plate: KeptPlate) -> some View {
        ConcentricRectangle()
            .fill(.fill.tertiary)
            .frame(width: side, height: side)
            .overlay {
                if let image = UIImage(contentsOfFile: store.thumbnail(for: plate).path) {
                    Image(uiImage: image).resizable().scaledToFit().padding(Tokens.Spacing.xxs)
                } else {
                    Image(systemName: "square.stack.3d.up").foregroundStyle(.secondary)
                }
            }
            .accessibilityHidden(true)
    }

    private func open(_ plate: KeptPlate) {
        Task {
            do {
                try await openWorkspace.kept(plate, from: store)
            } catch {
                openError = error.localizedDescription
                showsOpenError = true
            }
        }
    }
}
