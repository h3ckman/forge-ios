// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectStore
import SwiftUI

/// Said once, after the first project saved on this device (forge D-12 rev 6): where it went,
/// and Use iCloud Drive to keep projects there instead. A sheet at a detent with no X: it waits
/// for an answer, and a swipe down counts as Keep on This Device. Existing projects stay where
/// they are (D-12).
struct FirstSaveNoteSheetView: View {
    let store: ProjectsStore
    @State private var choosing = false
    @State private var switching = false

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Label {
                    savedHere
                } icon: {
                    Image(systemName: Self.deviceSymbol)
                }
                .font(.headline)
                Text("Keep projects in iCloud Drive instead, to see them on your other devices?", tableName: "Library",
                     comment: "First-save note: the question under where the project saved")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            VStack(spacing: Tokens.Spacing.s) {
                Button(action: useICloud) {
                    Label {
                        Text("Use iCloud Drive", tableName: "Library", comment: "First-save note: saves new projects to iCloud Drive")
                    } icon: {
                        if switching { ProgressView() } else { Image(systemName: "icloud") }
                    }
                }
                .actionButton(.primary, fillsWidth: true)
                .disabled(switching)
                .accessibilityIdentifier("first-save.icloud")
                Button {
                    store.dismissFirstSaveNote()
                } label: {
                    Text("Keep on This Device", tableName: "Library", comment: "First-save note: keeps saving on this device")
                }
                .actionButton(.secondary, fillsWidth: true)
                .accessibilityIdentifier("first-save.keep")
            }
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .libraryFolderPicker(isPresented: $choosing, store: store) { url in
            await store.addFolder(url, saveHere: true)
            store.dismissFirstSaveNote()
        }
    }

    /// The symbol for this device, beside a folder that's on it.
    static var deviceSymbol: String {
        #if canImport(UIKit)
        UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        #else
        "internaldrive"
        #endif
    }

    private var savedHere: Text {
        #if canImport(UIKit)
        UIDevice.current.userInterfaceIdiom == .pad
            ? Text("Saved on This iPad.", tableName: "Library", comment: "First-save note: where the first project went")
            : Text("Saved on This iPhone.", tableName: "Library", comment: "First-save note: where the first project went")
        #else
        Text("Saved on This Device.", tableName: "Library", comment: "First-save note: where the first project went")
        #endif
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
}
