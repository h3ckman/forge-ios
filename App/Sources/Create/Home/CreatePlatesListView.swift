// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Continue's See All, pushed in Create's stack: every kept plate, newest first, with Library's
/// rows. A tap opens one as it was left; a swipe discards it, after asking (UI-21). Thingforge's
/// own plates only, never the person's files (forge D-12).
struct CreatePlatesListView: View {
    let keptPlates: KeptPlates
    @State private var discarding: KeptPlate?
    @State private var confirmsDiscard = false
    @State private var openError: String?
    @State private var showsOpenError = false
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.plateZoom) private var plateZoom

    var body: some View {
        List {
            ForEach(keptPlates.plates) { plate in
                Button { open(plate) } label: {
                    LibraryPlateRowView(plate: plate, thumbnail: keptPlates.thumbnail(for: plate))
                }
                .tint(.primary)
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        discarding = plate
                    } label: {
                        Label { Text("Discard", tableName: "Create", comment: "Create's plates: deletes a kept plate") } icon: {
                            Image(systemName: "trash")
                        }
                    }
                }
                .plateZoomSource(id: CreateContinueView.zoomID(plate), in: plateZoom)
                .accessibilityIdentifier("create.plates.plate")
            }
        }
        .overlay {
            if keptPlates.plates.isEmpty {
                ContentUnavailableView {
                    Label { Text("No Plates in Progress", tableName: "Create", comment: "Create's plates: none kept") } icon: {
                        Image(systemName: "square.dashed")
                    }
                } description: {
                    Text("A plate you save when closing it waits here.", tableName: "Create", comment: "Create's plates: what fills the list")
                }
            }
        }
        .navigationTitle(Text("Plates in Progress", tableName: "Create", comment: "Create's plates: the page's title"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: discarding) { _, plate in confirmsDiscard = plate != nil }
        .onChange(of: confirmsDiscard) { _, shown in if !shown { discarding = nil } }
        .confirmationDialog(Text("Discard \(discarding?.title ?? "")?", tableName: "Create", comment: "Create's plates: asks before discarding a plate"),
                            isPresented: $confirmsDiscard, titleVisibility: .visible, presenting: discarding) { plate in
            Button(role: .destructive) {
                keptPlates.discard(plate)
            } label: {
                Text("Discard", tableName: "Create", comment: "Create's plates: confirms discarding a plate")
            }
        } message: { _ in
            Text("Its objects and settings are deleted. Files in Library aren't touched.", tableName: "Create",
                 comment: "Create's plates: what discarding a plate does")
        }
        .alert(Text("This Plate Couldn't Be Opened", tableName: "Create", comment: "Create's plates: a plate failed to open"),
               isPresented: $showsOpenError, presenting: openError) { _ in
            Button {} label: { Text("OK", tableName: "Create", comment: "Create's plates: closes the alert") }
        } message: { error in
            Text(verbatim: error)
        }
    }

    private func open(_ plate: KeptPlate) {
        Task {
            do {
                try await openWorkspace.kept(plate, from: keptPlates, zoomSource: CreateContinueView.zoomID(plate))
            } catch {
                openError = error.localizedDescription
                showsOpenError = true
            }
        }
    }
}
