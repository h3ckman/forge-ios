// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Plates in Progress (Continue's See All): every kept plate, newest first. A tap opens one and
/// closes the sheet; a swipe, or Edit and a selection, discards, after asking (UI-21). The only
/// thing Library removes: Thingforge's own plates, never the person's files (forge D-12).
struct LibraryPlatesInProgressView: View {
    let store: KeptPlates
    @State private var selection: Set<KeptPlate.ID> = []
    @State private var editMode = EditMode.inactive
    @State private var discarding: [KeptPlate] = []
    @State private var confirmsDiscard = false
    @State private var openError: String?
    @State private var showsOpenError = false
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(selection: $selection) {
                ForEach(store.plates) { plate in
                    Button {
                        open(plate)
                    } label: {
                        LibraryPlateRowView(plate: plate, thumbnail: store.thumbnail(for: plate))
                    }
                    .tint(.primary)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            discarding = [plate]
                        } label: {
                            Label { Text("Discard", tableName: "Library", comment: "Plates in Progress: deletes a plate") } icon: { Image(systemName: "trash") }
                        }
                    }
                }
            }
            .overlay {
                if store.plates.isEmpty {
                    ContentUnavailableView {
                        Label { Text("No Plates in Progress", tableName: "Library", comment: "Plates in Progress: none kept") } icon: {
                            Image(systemName: "square.dashed")
                        }
                    } description: {
                        Text("A plate you keep when closing it waits here.", tableName: "Library", comment: "Plates in Progress: what fills the list")
                    }
                }
            }
            .environment(\.editMode, $editMode)
            .navigationTitle(Text("Plates in Progress", tableName: "Library", comment: "Plates in Progress: the sheet's title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
                if !store.plates.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        EditButton().environment(\.editMode, $editMode)
                    }
                }
                if editMode.isEditing {
                    ToolbarItem(placement: .bottomBar) {
                        Button(role: .destructive) {
                            discarding = store.plates.filter { selection.contains($0.id) }
                        } label: {
                            Text("Discard", tableName: "Library", comment: "Plates in Progress: deletes the selected plates")
                        }
                        .disabled(selection.isEmpty)
                        .accessibilityIdentifier("library.plates.discard")
                    }
                }
            }
            .onChange(of: discarding) { _, plates in confirmsDiscard = !plates.isEmpty }
            .onChange(of: confirmsDiscard) { _, shown in if !shown { discarding = [] } }
            .onChange(of: editMode.isEditing) { _, editing in if !editing { selection = [] } }
            .confirmationDialog(dialogTitle, isPresented: $confirmsDiscard, titleVisibility: .visible, presenting: discarding) { plates in
                Button(role: .destructive) {
                    for plate in plates { store.discard(plate) }
                    selection = []
                    if store.plates.isEmpty { editMode = .inactive }
                } label: {
                    Text("Discard", tableName: "Library", comment: "Plates in Progress: confirms discarding")
                }
            } message: { _ in
                Text("Its objects and settings are deleted. Files in Library aren't touched.", tableName: "Library",
                     comment: "Plates in Progress: what discarding does")
            }
            .alert(Text("This Plate Couldn't Be Opened", tableName: "Library", comment: "Plates in Progress: a plate failed to open"),
                   isPresented: $showsOpenError, presenting: openError) { _ in
                Button {} label: { Text("OK", tableName: "Library", comment: "Plates in Progress: closes the alert") }
            } message: { error in
                Text(error)
            }
        }
        .accessibilityIdentifier("library.plates")
    }

    private var dialogTitle: Text {
        discarding.count == 1
            ? Text("Discard \(discarding[0].title)?", tableName: "Library", comment: "Plates in Progress: asks before discarding one plate")
            : Text("Discard \(discarding.count) Plates?", tableName: "Library", comment: "Plates in Progress: asks before discarding several plates")
    }

    private func open(_ plate: KeptPlate) {
        guard !editMode.isEditing else { return }
        Task {
            do {
                try await openWorkspace.kept(plate, from: store)
                dismiss()
            } catch {
                openError = error.localizedDescription
                showsOpenError = true
            }
        }
    }
}
