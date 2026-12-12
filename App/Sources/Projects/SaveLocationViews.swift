// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ProjectStore

/// Said once, after the first project ever saved on this device (forge D-12 rev 6): where it
/// went, and one tap to keep projects in iCloud Drive instead. Answering either way puts it away
/// for good. Existing projects stay where they are (D-12).
struct FirstSaveNote: View {
    var store = ProjectsStore.shared
    @State private var choosing = false
    @State private var switching = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(Self.savedHere, systemImage: Self.deviceSymbol)
                .font(.headline)
            Text("Keep projects in iCloud Drive instead, to see them on your other devices?")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack { buttons.fixedSize() }
                VStack(alignment: .leading) { buttons.frame(maxWidth: .infinity) }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .libraryFolderPicker(isPresented: $choosing) { url in
            await store.addFolder(url, saveHere: true)
            store.dismissFirstSaveNote()
        }
    }

    @ViewBuilder private var buttons: some View {
        Button("Use iCloud Drive", action: useICloud)
            .buttonStyle(.glassProminent)
            .disabled(switching)
        Button("Keep on This Device") { store.dismissFirstSaveNote() }
            .buttonStyle(.glass)
    }

    /// The app's own iCloud folder when the container is on; until then, the folder picker,
    /// where the person picks (or makes) a folder in iCloud Drive.
    private func useICloud() {
        switching = true
        Task {
            defer { switching = false }
            if let folder = await store.iCloudFolder() {
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                await store.addFolder(folder, saveHere: true)
                store.dismissFirstSaveNote()
            } else {
                choosing = true
            }
        }
    }

    static var savedHere: String {
        #if canImport(UIKit)
        UIDevice.current.userInterfaceIdiom == .pad ? String(localized: "Saved on this iPad.") : String(localized: "Saved on this iPhone.")
        #else
        String(localized: "Saved on this device.")
        #endif
    }

    static var deviceSymbol: String {
        #if canImport(UIKit)
        UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        #else
        "internaldrive"
        #endif
    }
}

extension View {
    /// Shows `FirstSaveNote` as a short sheet when a save makes it due. Put it once, high in
    /// the app (the root), so every saver gets it without asking.
    func firstSaveNote(store: ProjectsStore = .shared) -> some View {
        modifier(FirstSaveNotePresenter(store: store))
    }

    /// The system folder picker for adding a folder to the Library, opening in the save
    /// location rather than Recents (where a folder can't be picked).
    func libraryFolderPicker(isPresented: Binding<Bool>, store: ProjectsStore = .shared,
                             onPick: @escaping @MainActor (URL) async -> Void) -> some View {
        fileImporter(isPresented: isPresented, allowedContentTypes: [.folder]) { result in
            guard case .success(let url) = result else { return }
            Task { await onPick(url) }
        }
        .fileDialogDefaultDirectory(store.saveLocation.url)
    }
}

private struct FirstSaveNotePresenter: ViewModifier {
    let store: ProjectsStore

    func body(content: Content) -> some View {
        content.sheet(isPresented: Binding(get: { store.firstSaveNoteDue }, set: { if !$0 { store.dismissFirstSaveNote() } })) {
            FirstSaveNote(store: store)
                .presentationDetents([.height(220), .medium])
                .presentationDragIndicator(.visible)
        }
    }
}

/// *Save to: Thingforge ▾* (D-12 rev 6): where a save goes, shown before saving and choosable.
/// Lists the folders that can be reached and *Choose a Folder…*, which adds one and saves there.
struct SaveToRow: View {
    var store = ProjectsStore.shared
    @State private var choosing = false

    var body: some View {
        LabeledContent("Save to") {
            Menu {
                Picker("Save to", selection: Binding(get: { store.saveFolder.id }, set: { store.setSaveLocation($0) })) {
                    ForEach(store.folders.filter(\.isReachable)) { folder in
                        Label {
                            Text(folder.name)
                            Text(folder.place)
                        } icon: {
                            Image(systemName: folder.isAppFolder ? FirstSaveNote.deviceSymbol : "folder")
                        }
                        .tag(folder.id)
                    }
                }
                .pickerStyle(.inline)
                Button("Choose a Folder…", systemImage: "folder.badge.plus") { choosing = true }
            } label: {
                HStack(spacing: 4) {
                    Text(store.saveFolder.name)
                    Image(systemName: "chevron.up.chevron.down")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityValue(store.saveFolder.placeAndName)
        }
        .libraryFolderPicker(isPresented: $choosing, store: store) { url in
            await store.addFolder(url, saveHere: true)
        }
    }
}

#Preview("First-save note") {
    FirstSaveNote()
}

#Preview("Save to") {
    Form { SaveToRow() }
}
