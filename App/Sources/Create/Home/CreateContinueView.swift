// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// Continue, on Create's home, only when there's something to continue: the draft in progress,
/// which opens the typing page, and the newest kept plates, each opening its plate as it was
/// left. A plate's menu offers Discard, which asks first (UI-21); the draft has none, as it goes
/// only by saving or making it. See All lists every kept plate.
struct CreateContinueView: View {
    let session: CaptureSession
    let keptPlates: KeptPlates
    let openDraft: () -> Void
    let seeAllPlates: () -> Void
    @State private var discarding: KeptPlate?
    @State private var confirmsDiscard = false
    @State private var openError: String?
    @State private var showsOpenError = false
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.plateZoom) private var plateZoom

    /// The kept plates Continue shows; See All has the rest.
    static let platesShown = 3

    /// Whether Continue has anything to show.
    static func isShown(session: CaptureSession, keptPlates: KeptPlates) -> Bool {
        !session.isEmpty || !keptPlates.plates.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            SectionHeader(Text("Continue", tableName: "Create", comment: "Create's home: the draft and kept plates")) {
                if !keptPlates.plates.isEmpty {
                    Button(action: seeAllPlates) { SeeAllLabel() }
                        .accessibilityIdentifier("create.continue.see-all")
                }
            }
            RowsCard {
                if !session.isEmpty {
                    Button(action: openDraft) { DraftRowView(session: session) }
                        .buttonStyle(.linkRow)
                        .accessibilityHint(Text("Opens the draft to finish it.", tableName: "Create", comment: "Create's home: the draft row's hint"))
                        .accessibilityIdentifier("create.continue.draft")
                }
                ForEach(keptPlates.plates.prefix(Self.platesShown)) { plate in
                    Button { open(plate) } label: {
                        LibraryPlateRowView(plate: plate, thumbnail: keptPlates.thumbnail(for: plate))
                    }
                    .buttonStyle(.linkRow)
                    .contextMenu {
                        Button(role: .destructive) {
                            discarding = plate
                        } label: {
                            Label { Text("Discard", tableName: "Create", comment: "Create's home: deletes a kept plate") } icon: {
                                Image(systemName: "trash")
                            }
                        }
                    }
                    .plateZoomSource(id: Self.zoomID(plate), in: plateZoom)
                    .accessibilityIdentifier("create.continue.plate")
                }
            }
        }
        .onChange(of: discarding) { _, plate in confirmsDiscard = plate != nil }
        .onChange(of: confirmsDiscard) { _, shown in if !shown { discarding = nil } }
        .confirmationDialog(Text("Discard \(discarding?.title ?? "")?", tableName: "Create", comment: "Create's home: asks before discarding a kept plate"),
                            isPresented: $confirmsDiscard, titleVisibility: .visible, presenting: discarding) { plate in
            Button(role: .destructive) {
                keptPlates.discard(plate)
            } label: {
                Text("Discard", tableName: "Create", comment: "Create's home: confirms discarding a kept plate")
            }
        } message: { _ in
            Text("Its objects and settings are deleted. Files in Library aren't touched.", tableName: "Create",
                 comment: "Create's home: what discarding a kept plate does")
        }
        .alert(Text("This Plate Couldn't Be Opened", tableName: "Create", comment: "Create's home: a kept plate failed to open"),
               isPresented: $showsOpenError, presenting: openError) { _ in
            Button {} label: { Text("OK", tableName: "Create", comment: "Create's home: closes the alert") }
        } message: { error in
            Text(verbatim: error)
        }
    }

    static func zoomID(_ plate: KeptPlate) -> String { "create.continue.plate.\(plate.id.uuidString)" }

    private func open(_ plate: KeptPlate) {
        Task {
            do {
                try await openWorkspace.kept(plate, from: keptPlates, zoomSource: Self.zoomID(plate))
            } catch {
                openError = error.localizedDescription
                showsOpenError = true
            }
        }
    }
}
