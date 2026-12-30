// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// A saved printer's settings, as Home's accessory settings sheet lays them out: a header with
/// its badge, name and state; its name and look; how it's reached and a test; the machine and
/// what's on it now; and Forget Printer alone at the end. An editor in a task sheet (UI-16): the
/// check stays gray until something changed and the form is valid (UI-17), and closing with
/// changes asks first (UI-21). It edits a copy and saves on the check (SWIFTUI-61).
struct PrinterSettingsSheetView: View {
    let library: PrinterLibrary
    let record: PrinterRecord
    @Environment(PrinterStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PrinterDraft
    @State private var photo: Image?
    @State private var photoChanged = false
    @State private var confirmingForget = false
    private let original: PrinterDraft

    init(library: PrinterLibrary, record: PrinterRecord) {
        self.library = library
        self.record = record
        let draft = PrinterDraft(record: record, apiKey: library.apiKey(for: record.id))
        original = draft
        _draft = State(initialValue: draft)
        _photo = State(initialValue: PrinterPhotos.image(for: record.id).map(Image.init(uiImage:)))
    }

    var body: some View {
        TaskSheet(title: Text(draft.savedName), isValid: draft.isValid, hasChanges: draft.differs(from: original) || photoChanged,
                  discardWords: .init(question: Text("Discard your changes?"), discard: Text("Discard Changes"),
                                      keepEditing: Text("Keep Editing")),
                  onConfirm: save) {
            Form {
                Section {
                    PrinterSettingsHeaderView(touch: draft.touch, name: draft.savedName, detail: PrinterRowView.detail(record),
                                              status: status)
                }
                .listRowBackground(Color.clear)

                Section {
                    HStack(spacing: Tokens.Spacing.m) {
                        IdentityBadge(draft.touch)
                        TextField(text: $draft.name, prompt: Text(draft.host)) { Text("Name") }
                            .submitLabel(.done)
                            .accessibilityIdentifier("printer-settings.name")
                    }
                    NavigationLink(value: PrinterSettingsRoute.look) {
                        LabeledContent {
                            draft.followsName ? Text("From the Name") : Text(draft.touch.color.name)
                        } label: {
                            Label {
                                Text("Look")
                            } icon: {
                                IdentityDot(draft.touch.color)
                            }
                        }
                    }
                    .accessibilityIdentifier("printer-settings.look")
                } footer: {
                    Text("Its color tells it apart in the tab bar, widgets and the Live Activity.")
                }

                PrinterConnectionSectionView(draft: $draft)
                PrinterTestSectionView(draft: $draft, id: record.id)
                PrinterMachineSectionView(draft: $draft)
                PrinterHardwareSectionView(draft: $draft)

                Section {
                    Button("Forget Printer", role: .destructive) { confirmingForget = true }
                        .frame(maxWidth: .infinity)
                        .confirmationDialog(Text("Forget \(record.name)?"), isPresented: $confirmingForget,
                                            titleVisibility: .visible) {
                            Button("Forget Printer", role: .destructive, action: forget)
                        } message: {
                            Text("Thingforge removes its settings and API key. Nothing changes on the printer.")
                        }
                        .accessibilityIdentifier("printer-settings.forget")
                } footer: {
                    Text("Thingforge removes its settings and API key. Nothing changes on the printer.")
                }
            }
            .navigationDestination(for: PrinterSettingsRoute.self) { route in
                switch route {
                case .look: lookEditor
                }
            }
        }
    }

    /// The kit's identity editor, pushed inside the sheet. What it changes is saved with the rest.
    private var lookEditor: some View {
        PersonalTouchEditor(name: $draft.name,
                            touch: Binding { draft.touch } set: { draft.pick($0) },
                            photo: Binding { photo } set: { photo = $0; photoChanged = true },
                            followsName: $draft.followsName,
                            namePrompt: Text(draft.host))
            .navigationTitle("Look")
            .navigationBarTitleDisplayMode(.inline)
    }

    /// The state when the Printer tab is connected to this printer.
    private var status: PrinterDashboardStatus? {
        guard store.currentTarget?.id == record.id else { return nil }
        return PrinterDashboardStatus(store: store, printerName: record.name)
    }

    private func save() {
        let machine = library.records.first { $0.id == record.id }?.machine
        let saved = draft.record(id: record.id, profile: machine?.profile, otherProfiles: machine?.otherProfiles)
        if saved.look?.hero == "photo", let photo {
            // The editor hands over a SwiftUI image; drawing it gives the bitmap PrinterPhotos keeps.
            if photoChanged, let image = ImageRenderer(content: photo).uiImage {
                try? PrinterPhotos.save(image, for: record.id)
            }
        } else {
            PrinterPhotos.delete(for: record.id)
        }
        library.save(saved, apiKey: draft.savedAPIKey)
        dismiss()
    }

    private func forget() {
        library.remove(record.id)
        dismiss()
    }
}
