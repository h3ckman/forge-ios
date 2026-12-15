// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Entries as cards in a grid, or as rows with thumbnails, as the View menu says: two columns
/// on iPhone, three to five on iPad.
struct EntryCollection: View {
    let entries: [GalleryEntry]
    @Environment(GalleryLibrary.self) private var library
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        if library.arrangement == .grid {
            LazyVGrid(columns: columns, alignment: .leading, spacing: Tokens.Spacing.l) {
                ForEach(entries) { entry in
                    NavigationLink(value: EntryRoute(id: entry.id)) { EntryCard(entry: entry) }
                        .buttonStyle(.plain)
                        .entryContextMenu(entry)
                        .accessibilityIdentifier(GalleryID.card(entry.id))
                }
            }
        } else {
            LazyVStack(spacing: 0) {
                ForEach(entries) { entry in
                    NavigationLink(value: EntryRoute(id: entry.id)) { EntryRow(entry: entry) }
                        .buttonStyle(.plain)
                        .entryContextMenu(entry)
                        .accessibilityIdentifier(GalleryID.card(entry.id))
                    if entry.id != entries.last?.id { Divider().padding(.leading, 112) }
                }
            }
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        }
    }

    private var columns: [GridItem] {
        sizeClass == .regular
            ? [GridItem(.adaptive(minimum: 200, maximum: 320), spacing: Tokens.Spacing.l, alignment: .top)]
            : Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.m, alignment: .top), count: 2)
    }
}

/// An entry's card: a live, scaled-down render of its default variant on its stage.
struct EntryCard: View {
    let entry: GalleryEntry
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

    private var card: some View {
        PreviewCard(title: Text(entry.name), summary: Text(entry.summary), marks: entry.marks,
                    canvas: entry.stage.isScreen ? CGSize(width: 390, height: 520) : CGSize(width: 390, height: 292)) {
            EntryThumbnail(entry: entry)
        }
    }
}

/// An entry as a list row with a thumbnail.
struct EntryRow: View {
    let entry: GalleryEntry

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            ScaledPreview(canvas: CGSize(width: 390, height: 292)) { EntryThumbnail(entry: entry) }
                .frame(width: 88)
                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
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

/// The entry's default variant and state on its backdrop, for cards and rows.
struct EntryThumbnail: View {
    let entry: GalleryEntry
    @Environment(\.sampleLanguage) private var sample
    @Environment(\.sampleConditions) private var conditions
    @Environment(GallerySettings.self) private var settings: GallerySettings?

    var body: some View {
        // A picture of the entry, drawn in a window of its own: live entries carry their own
        // navigation stacks, which inside Browse's would take over its navigation.
        ScreenPicture(entry: entry, context: entry.context(variant: entry.defaultVariant, state: entry.defaultState, sample: sample,
                                                                 conditions: conditions),
                      tint: settings?.theme.tint,
                      size: entry.stage.isScreen ? CGSize(width: 393, height: 852) : CGSize(width: 390, height: 292), scale: 1.5)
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
