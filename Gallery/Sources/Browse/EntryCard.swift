// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Entries as cards in a grid, or as rows with thumbnails, as the View menu says. The grid's
/// cards per row come from `\.browseGrid`; every card in a row is the same size.
struct EntryCollection: View {
    let entries: [GalleryEntry]
    @Environment(GalleryLibrary.self) private var library
    @Environment(\.browseGrid) private var grid

    var body: some View {
        if library.arrangement == .grid {
            if let grid {
                LazyVGrid(columns: grid.gridItems, alignment: .leading, spacing: grid.spacing) {
                    ForEach(entries) { entry in
                        NavigationLink(value: EntryRoute(id: entry.id)) { EntryCard(entry: entry) }
                            .buttonStyle(.plain)
                            .entryContextMenu(entry)
                            .accessibilityIdentifier(GalleryID.card(entry.id))
                    }
                }
                .paced(.forge(duration: Tokens.Motion.Duration.standard), value: grid.columns)
            }
        } else {
            LazyVStack(spacing: 0) {
                ForEach(entries) { entry in
                    NavigationLink(value: EntryRoute(id: entry.id)) { EntryRow(entry: entry) }
                        .buttonStyle(.plain)
                        .entryContextMenu(entry)
                        .accessibilityIdentifier(GalleryID.card(entry.id))
                    if entry.id != entries.last?.id {
                        Divider().padding(.leading, library.thumbnails == .off ? Tokens.Spacing.m : 112)
                    }
                }
            }
            .inSurface(padding: 0)
        }
    }
}

/// An entry's card: a picture of its default variant on its stage, framed as the View menu's
/// Thumbnails says, or no picture at all.
struct EntryCard: View {
    let entry: GalleryEntry
    @Environment(GalleryLibrary.self) private var library
    @Environment(\.browseGrid) private var grid
    @Environment(DeveloperOptions.self) private var developer: DeveloperOptions?

    var body: some View {
        card.overlay(alignment: .topLeading) {
            if developer?.showsRegistryIDs == true {
                Text(verbatim: entry.id)
                    .font(.caption2.monospaced())
                    .padding(.horizontal, Tokens.Spacing.xs)
                    .background(.yellow.opacity(0.85), in: .capsule)
                    .foregroundStyle(.black)
                    .padding(Tokens.Spacing.s)
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder private var card: some View {
        if library.thumbnails == .off {
            PreviewCard(title: Text(entry.name), summary: Text(entry.summary), marks: entry.marks)
        } else {
            PreviewCard(title: Text(entry.name), summary: Text(entry.summary), marks: entry.marks,
                        canvas: BrowseGrid.pictureShape, edgeToEdge: library.edgeToEdge) {
                EntryThumbnail(entry: entry, thumbnails: library.thumbnails,
                               size: grid?.pictureSize(edgeToEdge: library.edgeToEdge) ?? BrowseGrid.pictureShape)
            }
        }
    }
}

/// An entry as a list row, with a thumbnail unless Thumbnails is None.
struct EntryRow: View {
    let entry: GalleryEntry
    @Environment(GalleryLibrary.self) private var library

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            if library.thumbnails != .off {
                ScaledPreview(canvas: BrowseGrid.pictureShape) {
                    EntryThumbnail(entry: entry, thumbnails: library.thumbnails, size: BrowseGrid.rowPicture)
                }
                .frame(width: BrowseGrid.rowPicture.width)
                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(entry.name).font(.headline)
                Text(entry.summary).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                CardMarks(entry.marks)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(Tokens.Spacing.m)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// The entry's default variant and state on its backdrop. On a card or row it's framed for the
/// picture's shape (`thumbnails`) and drawn at `size`, the points it shows at; without
/// `thumbnails` it's the whole picture, as the long-press preview shows it.
struct EntryThumbnail: View {
    let entry: GalleryEntry
    var thumbnails: GalleryLibrary.Thumbnails?
    var size = BrowseGrid.pictureShape
    @Environment(\.sampleLanguage) private var sample
    @Environment(\.sampleConditions) private var conditions
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        // A picture of the entry, drawn in a window of its own: live entries carry their own
        // navigation stacks, which inside Browse's would take over its navigation.
        let picture = ScreenPicture(entry: entry, context: entry.context(variant: entry.defaultVariant, state: entry.defaultState,
                                                                         sample: sample, conditions: conditions),
                                    size: window, scale: thumbnails == nil ? 1.5 : displayScale, framing: framing)
        if thumbnails == .fit {
            // A picture of another shape sits on the entry's own backdrop.
            ZStack { Backdrop(entry.backdrop); picture }
        } else {
            picture
        }
    }

    private var window: CGSize {
        entry.stage.isScreen ? CGSize(width: 393, height: 852) : BrowseGrid.pictureShape
    }

    private var framing: PictureFraming {
        switch thumbnails {
        case nil, .off: .whole
        case .fit: .fit(size)
        case .fill: .fill(size)
        case .smartCrop: .smartCrop(size)
        }
    }
}

extension EnvironmentValues {
    /// True inside a card's scaled-down render, so an entry can skip what doesn't belong there
    /// (presenting a sheet, playing a long animation).
    @Entry var isGalleryThumbnail = false
}

extension GalleryEntry {
    /// The marks on its card: layer, status and checks.
    var marks: [CardMark] {
        var marks = [CardMark(id: "layer", title: Text(layer.name), systemImage: layer.systemImage)]
        switch status {
        case .settled: break
        case .draft: marks.append(CardMark(id: "status", title: Text(status.name), systemImage: status.systemImage, tone: .caution))
        case .needsReview: marks.append(CardMark(id: "status", title: Text(status.name), systemImage: status.systemImage, tone: .caution))
        }
        if layer != .scene {
            marks.append(CardMark(id: "snapshots", title: Text("Snapshots"), systemImage: "camera.on.rectangle", tone: .positive))
        }
        return marks
    }
}

extension View {
    /// Long-press an entry for a larger live preview, with Pin, Copy Code, Open a Scene That Uses
    /// It, and Show Rules.
    func entryContextMenu(_ entry: GalleryEntry) -> some View {
        modifier(EntryContextMenu(entry: entry))
    }
}

private struct EntryContextMenu: ViewModifier {
    let entry: GalleryEntry
    @Environment(GalleryLibrary.self) private var library
    @State private var showsRules = false

    func body(content: Content) -> some View {
        content
            .contextMenu {
                Button(library.isPinned(entry.id) ? "Unpin" : "Pin",
                       systemImage: library.isPinned(entry.id) ? "pin.slash" : "pin") {
                    library.togglePin(entry.id)
                }
                Button("Copy Code", systemImage: "doc.on.doc") {
                    UIPasteboard.general.string = entry.snippet
                }
                Button("Open a Scene That Uses It", systemImage: "theatermasks") {}
                    .disabled(true)
                Button("Show Rules", systemImage: "list.number") { showsRules = true }
            } preview: {
                EntryThumbnail(entry: entry)
                    .frame(width: 360, height: entry.stage.isScreen ? 600 : 300)
            }
            .sheet(isPresented: $showsRules) {
                NavigationStack {
                    RulesList(numbers: entry.rules)
                        .navigationTitle(Text("Rules for \(String(localized: entry.name))"))
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done", systemImage: "checkmark") { showsRules = false }
                            }
                        }
                }
                .presentationDetents([.medium, .large])
            }
    }
}
