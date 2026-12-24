// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

extension FormsAndInputEntries {
    static let photoFilePickers = GalleryEntry(
        id: "native.photo-file-pickers", name: "Photo and file pickers",
        summary: "Brings in models from Files and photos from the library, with no permission prompt.",
        group: .formsAndInput, layer: .native,
        variants: [
            Variant("files", "Files"),
            Variant("photos-sheet", "Photos, as a sheet"),
            // iOS's Photos process draws the inline and compact pickers into the page on its own
            // schedule ("Loading…", then the library and its privacy banner), so no two pictures match.
            Variant("photos-inline", "Photos, inline", snapshotted: false),
            Variant("photos-compact", "Photos, compact row", snapshotted: false),
        ],
        states: [.full, .empty, .disabled],
        controls: [.textLength, .toggle("multiple", "Several at once", true)],
        rules: [22, 26, 43],
        builtFrom: [".fileImporter(isPresented:allowedContentTypes:allowsMultipleSelection:)",
                    "UTType(filenameExtension:)", "PhotosPicker", ".photosPicker(isPresented:selection:)",
                    ".photosPickerStyle(.inline)", ".photosPickerStyle(.compact)", "loadTransferable(type:)"],
        usedIn: ["Projects (import)", "Create (photos for a capture)", "Discover (import a download)"],
        whenToUse: """
            Bringing the person's own things in: STL, 3MF and G-code from Files or another app's folder, \
            photos for a capture or a print's record. Both run outside the app, so neither asks for \
            permission and the app sees only what's picked. Inline and compact styles keep the library on \
            the page when choosing photos is the page's whole job.
            """,
        whenNotToUse: """
            Saving or exporting (a share sheet or `.fileExporter`), taking a new photo (the camera), or the \
            projects folder the app keeps watching, which is chosen once and kept as a bookmark.
            """,
        motion: """
            Both pickers slide up as sheets (a popover-sized sheet on iPad) and slide away after the choice; \
            picked items appear in the list at once. With Reduce Motion the sheet fades in and out.
            """,
        snippet: """
            .fileImporter(isPresented: $importing,
                          allowedContentTypes: ["stl", "3mf", "gcode"].compactMap { UTType(filenameExtension: $0) },
                          allowsMultipleSelection: true) { result in
                files = (try? result.get()) ?? []
            }
            """,
        stage: .screen
    ) { context in
        PhotoFilePickersStage(context: context)
    }
}

private struct PhotoFilePickersStage: View {
    let context: EntryContext

    var body: some View {
        Group {
            switch context.variant {
            case "photos-sheet", "photos-inline", "photos-compact": PhotosVariant(context: context)
            default: FilesVariant(context: context)
            }
        }
        .disabled(context.state == .disabled)
        .id("\(context.variant).\(context.state.rawValue)")
    }
}

private struct FilesVariant: View {
    struct File: Identifiable, Hashable {
        let name: String
        var id: String { name }

        var kind: String {
            switch (name as NSString).pathExtension.lowercased() {
            case "stl": "STL model"
            case "3mf": "3MF project"
            case "gcode": "G-code"
            default: "File"
            }
        }

        var systemImage: String {
            switch (name as NSString).pathExtension.lowercased() {
            case "gcode": "doc.text"
            case "3mf": "shippingbox"
            default: "cube"
            }
        }
    }

    static let types: [UTType] = ["stl", "3mf", "gcode"].compactMap { UTType(filenameExtension: $0) }

    let context: EntryContext
    @State private var files: [File]
    @State private var importing = false
    @State private var failed = false
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGallerySnapshot) private var isSnapshot

    init(context: EntryContext) {
        self.context = context
        _files = State(initialValue: context.state == .empty ? [] : [
            File(name: "benchy.stl"), File(name: "temperature-tower.3mf"), File(name: "cable-clip.gcode"),
        ])
    }

    var body: some View {
        NavigationStack {
            Group {
                if files.isEmpty {
                    ContentUnavailableView {
                        Label(context.text("No Files Yet"), systemImage: "doc")
                    } description: {
                        Text(context.text("Import STL, 3MF or G-code from Files or another app."))
                    } actions: {
                        Button(context.text("Choose Files")) { importing = true }
                            .buttonStyle(.borderedProminent).tint(.accentFill)
                            .accessibilityIdentifier(context.id("choose-empty"))
                    }
                } else {
                    List {
                        Section {
                            ForEach(files) { file in
                                Label {
                                    Text(verbatim: file.name)
                                    Text(file.kind)
                                } icon: {
                                    Image(systemName: file.systemImage)
                                }
                            }
                        } header: {
                            Text(context.text("Ready to Import"))
                        } footer: {
                            if failed {
                                Text(context.text("Those files couldn't be opened. Try again from Files."))
                            }
                        }
                    }
                }
            }
            .navigationTitle(context.text("Import"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(context.text("Choose Files"), systemImage: "doc.badge.plus") { importing = true }
                        .accessibilityIdentifier(context.id("choose"))
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: Self.types,
                      allowsMultipleSelection: context.flag("multiple")) { result in
            switch result {
            case .success(let urls):
                failed = false
                files = urls.map { File(name: $0.lastPathComponent) }
            case .failure:
                failed = true
            }
        }
        // Snapshots draw the page: iOS's Files process fills the importer in on its own schedule,
        // so no two pictures of it match.
        .onAppear { if presentsOnAppear && !isSnapshot && context.state != .disabled { importing = true } }
    }
}

private struct PhotosVariant: View {
    let context: EntryContext
    @State private var items: [PhotosPickerItem] = []
    @State private var images: [Int: Image] = [:]
    @State private var presented = false
    @State private var standInShown = false
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGallerySnapshot) private var isSnapshot

    private var limit: Int { context.flag("multiple") ? 12 : 1 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                switch context.variant {
                case "photos-inline":
                    embeddedPicker(.inline)
                        .frame(maxHeight: .infinity)
                    Divider()
                    picked
                        .frame(maxHeight: 220)
                case "photos-compact":
                    picked
                        .frame(maxHeight: .infinity)
                    embeddedPicker(.compact)
                        .frame(height: 140)
                default:
                    picked
                        .frame(maxHeight: .infinity)
                }
            }
            .navigationTitle(context.text("Capture Photos"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if context.variant == "photos-sheet" {
                    ToolbarItem(placement: .primaryAction) {
                        PhotosPicker(selection: $items, maxSelectionCount: limit, matching: .images) {
                            Label(context.text("Add Photos"), systemImage: "photo.badge.plus")
                        }
                        .accessibilityIdentifier(context.id("add"))
                    }
                }
            }
        }
        .photosPicker(isPresented: $presented, selection: $items, maxSelectionCount: limit, matching: .images)
        .sheet(isPresented: $standInShown) { PhotosPickerStandIn(context: context) }
        .onAppear {
            guard context.variant == "photos-sheet" && presentsOnAppear && context.state != .disabled else { return }
            // A snapshot draws the stand-in: iOS's picker runs out of process and shows a
            // first-run banner on a new simulator, so it can't decide a picture (forge-ios#381).
            if isSnapshot { standInShown = true } else { presented = true }
        }
        .task(id: items) { await load() }
    }

    private func embeddedPicker(_ style: PhotosPickerStyle) -> some View {
        PhotosPicker(selection: $items, maxSelectionCount: limit, selectionBehavior: .continuousAndOrdered,
                     matching: .images) {
            Text(context.text("Photos"))
        }
        .photosPickerStyle(style)
        .photosPickerDisabledCapabilities(.selectionActions)
        .photosPickerAccessoryVisibility(.hidden, edges: .all)
        .accessibilityIdentifier(context.id("library"))
    }

    @ViewBuilder private var picked: some View {
        if !items.isEmpty {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: Tokens.Spacing.s)], spacing: Tokens.Spacing.s) {
                    ForEach(items.indices, id: \.self) { index in
                        Color.secondary.opacity(0.15)
                            .aspectRatio(1, contentMode: .fit)
                            .overlay {
                                if let image = images[index] {
                                    image.resizable().scaledToFill()
                                } else {
                                    ProgressView()
                                }
                            }
                            .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                            .accessibilityLabel(Text(context.text("Photo \(index + 1)")))
                    }
                }
                .padding(Tokens.Spacing.l)
            }
        } else if context.state == .empty {
            ContentUnavailableView {
                Label(context.text("No Photos Yet"), systemImage: "photo.on.rectangle.angled")
            } description: {
                Text(context.text("Pick photos of the object from all sides. Thingforge sees only the ones you pick."))
            } actions: {
                if context.variant == "photos-sheet" {
                    Button(context.text("Add Photos")) { presented = true }
                        .buttonStyle(.borderedProminent).tint(.accentFill)
                        .accessibilityIdentifier(context.id("add-empty"))
                }
            }
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: Tokens.Spacing.s)], spacing: Tokens.Spacing.s) {
                    ForEach(Samples.models.prefix(6)) { model in
                        Rectangle().fill(model.color.gradient)
                            .aspectRatio(1, contentMode: .fit)
                            .overlay {
                                Image(systemName: model.systemImage)
                                    .font(.title)
                                    .foregroundStyle(.white)
                            }
                            .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                            .accessibilityElement()
                            .accessibilityLabel(Text(context.text(model.name)))
                    }
                }
                .padding(Tokens.Spacing.l)
            }
        }
    }

    private func load() async {
        var loaded: [Int: Image] = [:]
        for (index, item) in items.enumerated() {
            if let image = try? await item.loadTransferable(type: Image.self) { loaded[index] = image }
        }
        images = loaded
    }
}

/// What a snapshot draws where iOS's Photos picker would be, so a picture of the Photos sheet
/// doesn't depend on iOS's own UI (h3ckman/forge-ios#381). The Gallery itself shows the real one.
private struct PhotosPickerStandIn: View {
    let context: EntryContext

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: Tokens.Spacing.xxs)], spacing: Tokens.Spacing.xxs) {
                    ForEach(0..<24, id: \.self) { _ in
                        Color.secondary.opacity(0.15).aspectRatio(1, contentMode: .fit)
                    }
                }
            }
            .navigationTitle(context.text("Photos"))
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Text(context.text("Stand-in for iOS's Photos picker"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding()
            }
        }
    }
}
