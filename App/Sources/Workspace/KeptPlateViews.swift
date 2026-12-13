// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// MARK: Keep this plate?

/// *Keep this plate?* (Keep · Discard · Cancel) for a plate closed with unsaved changes, and
/// what to do when keeping fails. Attached to whichever view is on top (the inspector sheet
/// on a phone), as the Workspace's other alerts are.
struct KeepPlatePrompt: ViewModifier {
    @Binding var isPresented: Bool
    let objectCount: Int
    @Binding var error: String?
    let keep: () -> Void
    let discard: () -> Void

    func body(content: Content) -> some View {
        content
            .alert("Keep this plate?", isPresented: $isPresented) {
                Button("Keep", action: keep)
                    .keyboardShortcut(.defaultAction)
                Button("Discard", role: .destructive, action: discard)
                Button("Cancel", role: .cancel) {}
            } message: {
                objectCount == 1
                    ? Text("It has 1 object that isn't saved. A kept plate waits under Continue in Library.")
                    : Text("It has \(objectCount) objects that aren't saved. A kept plate waits under Continue in Library.")
            }
            .alert("This plate couldn't be kept", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("Close Without Keeping", role: .destructive, action: discard)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(error ?? "")
            }
    }
}

// MARK: Continue

/// *Continue* for the top of Library (round 3, 2.1 and 7.6): the newest kept plate, one tap
/// back onto the plate, with *See All* when there are more. Nothing when no plate is kept.
/// Swipe (in a list) or hold to discard.
struct ContinueSection: View {
    var store: KeptPlates = .shared
    @Environment(\.openWorkspace) private var openWorkspace
    @State private var openError: String?
    @State private var seeingAll = false

    var body: some View {
        if let newest = store.plates.first {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Continue")
                        .font(.title3.bold())
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if store.plates.count > 1 {
                        Button("See All") { seeingAll = true }
                            .accessibilityHint("Shows every kept plate.")
                    }
                }
                KeptPlateRow(plate: newest, thumbnail: store.thumbnail(for: newest)) { open(newest) }
                    .padding(Tokens.Spacing.m)
                    .background(.background.secondary, in: .rect(cornerRadius: Tokens.Radius.l))
                    .contextMenu { discardButton(newest) }
                    .swipeActions(edge: .trailing) { discardButton(newest) }
            }
            .sheet(isPresented: $seeingAll) {
                NavigationStack { KeptPlatesList(store: store) }
            }
            .alert("This plate couldn't be opened", isPresented: Binding(
                get: { openError != nil }, set: { if !$0 { openError = nil } })) {
                Button("OK") { openError = nil }
            } message: {
                Text(openError ?? "")
            }
        }
    }

    private func discardButton(_ plate: KeptPlate) -> some View {
        Button("Discard", systemImage: "trash", role: .destructive) { store.discard(plate) }
    }

    private func open(_ plate: KeptPlate) {
        Task {
            do { try await openWorkspace.kept(plate, from: store) } catch { openError = error.localizedDescription }
        }
    }
}

/// Every kept plate, newest first (*See All*): open one, or swipe to discard it.
struct KeptPlatesList: View {
    var store: KeptPlates = .shared
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.dismiss) private var dismiss
    @State private var openError: String?

    var body: some View {
        List {
            ForEach(store.plates) { plate in
                KeptPlateRow(plate: plate, thumbnail: store.thumbnail(for: plate)) {
                    Task {
                        do {
                            try await openWorkspace.kept(plate, from: store)
                            dismiss()
                        } catch {
                            openError = error.localizedDescription
                        }
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button("Discard", systemImage: "trash", role: .destructive) { store.discard(plate) }
                }
            }
        }
        .overlay {
            if store.plates.isEmpty {
                ContentUnavailableView("No Kept Plates", systemImage: "square.dashed",
                                       description: Text("A plate you keep when closing it waits here."))
            }
        }
        .navigationTitle("Kept Plates")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
        .alert("This plate couldn't be opened", isPresented: Binding(
            get: { openError != nil }, set: { if !$0 { openError = nil } })) {
            Button("OK") { openError = nil }
        } message: {
            Text(openError ?? "")
        }
    }
}

/// One kept plate: its picture, "Plate · 2 objects", "Unsaved · 5 min ago", and *Open*.
struct KeptPlateRow: View {
    let plate: KeptPlate
    let thumbnail: URL
    let open: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
        layout {
            HStack(spacing: Tokens.Spacing.m) {
                picture
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(plate.title) · ^[\(plate.objectCount) object](inflect: true)")
                        .font(.headline)
                    Text("Unsaved · \(plate.kept, format: .relative(presentation: .named, unitsStyle: .abbreviated))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            Button("Open", action: open)
                .buttonStyle(.borderedProminent)
                .accessibilityLabel("Open \(plate.title)")
                .accessibilityHint("Opens the plate as you left it.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var picture: some View {
        RoundedRectangle(cornerRadius: Tokens.Radius.m)
            .fill(Color(white: 0.12))
            .frame(width: 56, height: 56)
            .overlay {
                if let image = UIImage(contentsOfFile: thumbnail.path) {
                    Image(uiImage: image).resizable().scaledToFit().padding(4)
                } else {
                    Image(systemName: "square.stack.3d.up").foregroundStyle(.secondary)
                }
            }
            .accessibilityHidden(true)
    }
}

#Preview("Continue") {
    @Previewable @State var store = KeptPlates.preview()
    ScrollView {
        ContinueSection(store: store).padding()
    }
}

#Preview("Kept plates") {
    @Previewable @State var store = KeptPlates.preview()
    NavigationStack { KeptPlatesList(store: store) }
}

extension KeptPlates {
    /// A store in a temporary folder with two kept plates (previews).
    static func preview() -> KeptPlates {
        let folder = URL.temporaryDirectory.appending(path: "KeptPlatesPreview-\(UUID().uuidString)")
        for (title, minutes, count) in [("Plate", 5.0, 2), ("Bracket test", 26 * 60.0, 1)] {
            let record = KeptPlate(id: UUID(), title: title, kept: .now.addingTimeInterval(-minutes * 60), objectCount: count,
                                   machine: .ender3Pro, settings: CommonSettings(), objects: [])
            let dir = folder.appending(path: record.id.uuidString)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? encoder.encode(record).write(to: dir.appending(path: recordFile))
        }
        return KeptPlates(folder: folder)
    }
}
