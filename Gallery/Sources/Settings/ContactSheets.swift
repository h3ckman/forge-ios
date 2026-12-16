// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// Settings › Developer › Contact Sheets: one picture per group, every entry's default variant
/// as a labeled tile, drawn the way its card is, offered as PNG files to share; or one picture
/// per complexion, with every kit pattern and component drawn in it, to choose between them.
struct ContactSheetSection: View {
    @Environment(GallerySettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.layoutDirection) private var direction
    @Environment(\.forgeMotion) private var motion
    @Environment(\.sampleLanguage) private var sample
    @State private var progress: (done: Int, total: Int)?
    @State private var files: [URL] = []
    @State private var failed = false

    var body: some View {
        Section {
            if let progress {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1))) {
                        Text("Drawing Contact Sheets…")
                    } currentValueLabel: {
                        Text("\(progress.done) of \(progress.total) entries")
                    }
                }
                .accessibilityIdentifier("settings.developer.contactSheets.progress")
            } else {
                Button("Export Contact Sheets", systemImage: "photo.on.rectangle.angled") {
                    Task { await export() }
                }
                .accessibilityIdentifier("settings.developer.contactSheets")
                Button("Export a Sheet per Complexion", systemImage: "swatchpalette") {
                    Task { await exportComplexions() }
                }
                .accessibilityIdentifier("settings.developer.contactSheets.complexions")
            }
            if !files.isEmpty, progress == nil {
                ShareLink(items: files) {
                    Label("Share \(files.count) Contact Sheets", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("settings.developer.contactSheets.share")
            }
        } header: {
            Text("Contact Sheets")
        } footer: {
            if failed {
                Text("Some sheets couldn't be drawn; the others are ready to share.")
            } else {
                Text("One PNG per group, every entry's default variant and state as its card draws it, in the current appearance, theme, complexion, text size and language. Or one PNG per complexion, with every kit pattern and component in the Thingforge theme. Takes a few seconds per group the first time.")
            }
        }
    }

    private func export() async {
        let groups = EntryGroup.allCases.map { group in
            (group, Registry.entries(in: group).filter { $0.layer != .scene })
        }.filter { !$0.1.isEmpty }
        let total = groups.reduce(0) { $0 + $1.1.count }
        progress = (0, total)
        files = []
        failed = false
        let folder = FileManager.default.temporaryDirectory.appending(path: "Contact Sheets", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stamp = Date.now.formatted(.iso8601.year().month().day())

        var written: [URL] = []
        for (group, entries) in groups {
            var tiles: [ContactTile] = []
            for entry in entries {
                if let image = await picture(of: entry) {
                    tiles.append(ContactTile(id: entry.id, name: String(localized: entry.name), image: image))
                }
                progress?.done += 1
            }
            let sheet = ContactSheet(title: String(localized: group.name), date: stamp, summary: settings.summary, tiles: tiles)
                .environment(\.colorScheme, colorScheme)
            let renderer = ImageRenderer(content: sheet)
            renderer.scale = 2
            let url = folder.appending(path: "\(stamp) \(group.rawValue).png")
            if let data = renderer.uiImage?.pngData(), (try? data.write(to: url)) != nil {
                written.append(url)
            } else {
                failed = true
            }
        }
        files = written
        progress = nil
    }

    /// One sheet per complexion: every kit pattern and component, in the Thingforge theme with
    /// that complexion, in the current appearance and text size.
    /// Five rows of four: a page stays well under the renderer's largest picture, even with a
    /// tall tile in it.
    private static let tilesPerPage = 20

    private func exportComplexions() async {
        let entries = Registry.all.filter { $0.layer == .pattern || $0.layer == .component }
        progress = (0, entries.count * Complexion.all.count)
        files = []
        failed = false
        let folder = FileManager.default.temporaryDirectory.appending(path: "Complexion Sheets", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stamp = Date.now.formatted(.iso8601.year().month().day())

        var written: [URL] = []
        for complexion in Complexion.all {
            let look = GalleryLook(theme: .thingforge, complexion: complexion)
            var tiles: [ContactTile] = []
            for entry in entries {
                if let image = await picture(of: entry, in: look) {
                    tiles.append(ContactTile(id: entry.id, name: String(localized: entry.name), image: image))
                }
                progress?.done += 1
            }
            let title = "\(String(localized: complexion.name)): \(String(localized: complexion.summary))"
            // Every kit entry is too big for one picture: past about 16 million pixels the
            // renderer draws nothing, so each complexion comes in pages.
            let pages = stride(from: 0, to: tiles.count, by: Self.tilesPerPage).map { Array(tiles[$0..<min($0 + Self.tilesPerPage, tiles.count)]) }
            for (index, page) in pages.enumerated() {
                let pageTitle = pages.count > 1 ? "\(title) (\(index + 1) of \(pages.count))" : title
                let sheet = ContactSheet(title: pageTitle, date: stamp, summary: String(localized: settings.appearance.name), tiles: page)
                    .environment(\.colorScheme, colorScheme)
                let renderer = ImageRenderer(content: sheet)
                renderer.scale = 2
                let url = folder.appending(path: "\(stamp) complexion-\(complexion.id)-\(index + 1).png")
                if let data = renderer.uiImage?.pngData(), (try? data.write(to: url)) != nil {
                    written.append(url)
                } else {
                    failed = true
                }
            }
        }
        files = written
        progress = nil
    }

    /// The entry's card picture, with the same key as its card's, so cards already drawn come
    /// straight from the renderer's cache.
    private func picture(of entry: GalleryEntry, in look: GalleryLook? = nil) async -> UIImage? {
        let look = look ?? settings.look
        let context = entry.context(variant: entry.defaultVariant, state: entry.defaultState, sample: sample)
        let size = entry.stage.isScreen ? CGSize(width: 393, height: 852) : CGSize(width: 390, height: 292)
        let key = [entry.id, context.variant, context.state.rawValue, "\(context.values)", context.sample.rawValue, "false",
                   "\(colorScheme)", "\(typeSize)", "\(motion.reduced)", "\(direction)",
                   look.key,
                   "\(Int(size.width))x\(Int(size.height))@2"].joined(separator: "|")
        return await ScreenRenderer.shared.image(key: key, size: size, scale: 2, dark: colorScheme == .dark, presents: false) {
            AnyView(ZStack {
                Backdrop(entry.backdrop)
                entry.view(context).onStage(entry.stage, padding: entry.stage.isScreen ? 0 : Tokens.Spacing.l)
            }
                .environment(\.presentsOnAppear, false)
                .environment(\.dynamicTypeSize, typeSize)
                .environment(\.layoutDirection, direction)
                .environment(\.forgeMotion, motion)
                .environment(\.isGalleryThumbnail, true)
                .galleryLook(look))
        }
    }
}

private struct ContactTile: Identifiable {
    let id: String
    let name: String
    let image: UIImage
}

/// A group's sheet: a title line, then the tiles four to a row.
private struct ContactSheet: View {
    let title: String
    let date: String
    let summary: String
    let tiles: [ContactTile]

    private static let columns = 4
    private static let tileWidth: CGFloat = 240

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(verbatim: title).font(.largeTitle.bold())
                Text(verbatim: "\(date) · \(tiles.count) · \(summary)").font(.subheadline).foregroundStyle(.secondary)
            }
            Grid(alignment: .topLeading, horizontalSpacing: Tokens.Spacing.l, verticalSpacing: Tokens.Spacing.xl) {
                ForEach(Array(stride(from: 0, to: tiles.count, by: Self.columns)), id: \.self) { start in
                    GridRow(alignment: .top) {
                        ForEach(tiles[start..<min(start + Self.columns, tiles.count)]) { tile in
                            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                                Image(uiImage: tile.image)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: Self.tileWidth)
                                    .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: Tokens.Radius.m).strokeBorder(.separator, lineWidth: 0.5)
                                    }
                                Text(verbatim: tile.name).font(.headline)
                                Text(verbatim: tile.id).font(.caption.monospaced()).foregroundStyle(.secondary)
                            }
                            .frame(width: Self.tileWidth, alignment: .leading)
                        }
                    }
                }
            }
        }
        .padding(Tokens.Spacing.xl)
        .background(Color(uiColor: .systemGroupedBackground))
        .environment(\.layoutDirection, .leftToRight)
    }
}
