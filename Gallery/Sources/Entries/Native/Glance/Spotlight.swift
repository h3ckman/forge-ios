// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlanceEntries {
    static let spotlight = GalleryEntry(
        id: "native.spotlight", name: "Spotlight and Siri Suggestions",
        summary: "Models, printers and the running print found from the Home Screen.",
        group: .glance, layer: .native,
        variants: [
            Variant("results", "Search results"),
            Variant("model", "A model"),
            Variant("printer", "A printer"),
            Variant("siri", "Siri Suggestions"),
        ],
        states: [.full, .empty],
        controls: [.textLength, .toggle("thumbnail", "Model thumbnails", true)],
        rules: [34, 36, 42],
        builtFrom: ["CSSearchableItem", "CSSearchableItemAttributeSet", "CSSearchableIndex", "IndexedEntity",
                    "AppEntity", "AppShortcutsProvider", "NSUserActivity", "RelevantContext"],
        usedIn: ["Spotlight", "Siri Suggestions", "Shortcuts"],
        whenToUse: """
            Things people come back for by name: their models (name, material, time, thumbnail), their \
            printers (with state), recent prints. Index them as App Intents entities so Spotlight, Siri and \
            Shortcuts all see the same thing, and tapping a result opens it in place. Suggestions come from \
            what people do: the running print, the model they keep opening.
            """,
        whenNotToUse: """
            Settings, help pages, or catalog models people haven't imported: index only what's on this \
            device and theirs. Nothing from a printer's camera.
            """,
        motion: """
            Results update as people type; a tap zooms Thingforge open at the item. With Reduce Motion the \
            launch fades.
            """,
        snippet: """
            struct ModelEntity: IndexedEntity {
                static let typeDisplayRepresentation: TypeDisplayRepresentation = "Model"
                var displayRepresentation: DisplayRepresentation {
                    DisplayRepresentation(title: "\\(name)", subtitle: "\\(material) · \\(minutes) min",
                                          image: .init(data: thumbnail))
                }
            }
            try await CSSearchableIndex.default().indexAppEntities(models)
            """,
        stage: .inline(minHeight: 380), backdrop: .photo
    ) { context in
        SpotlightStage(context: context)
    }
}

private struct SpotlightStage: View {
    let context: EntryContext

    private var query: String {
        switch context.variant {
        case "printer": "ender"
        case "model": "benchy"
        case "siri": ""
        default: "tower"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            if context.variant == "siri" {
                SiriSuggestions(context: context)
            } else {
                searchBar
                if context.state == .empty {
                    noResults
                } else {
                    switch context.variant {
                    case "model":
                        panel { ModelResult(context: context, model: Samples.models[0], thumbnail: context.flag("thumbnail")) }
                    case "printer":
                        panel {
                            PrinterResult(context: context, printer: Samples.printers[0])
                            Divider()
                            PrinterResult(context: context, printer: Samples.printers[4])
                        }
                    default: results
                    }
                }
            }
        }
        .frame(maxWidth: 440)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// A picture of the search field, with the query typed.
    private var searchBar: some View {
        HStack(spacing: Tokens.Spacing.s) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            Text(context.text(query))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Tokens.Spacing.m)
        .frame(minHeight: Tokens.Size.hitTarget)
        .background(.regularMaterial, in: .capsule)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(context.text("Search: \(query)")))
    }

    private var noResults: some View {
        panel {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(context.text("No results in Thingforge"))
                    .font(.headline)
                Text(context.text("Only models, printers and prints on this iPhone are indexed."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(Tokens.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            Divider()
            HStack(spacing: Tokens.Spacing.m) {
                GlanceAppTile(size: .small)
                Text(context.text("Search in App"))
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .foregroundStyle(.tertiary)
            }
            .padding(Tokens.Spacing.m)
        }
    }

    private var results: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            header("Top Hit")
            panel { ModelResult(context: context, model: Samples.models[1], thumbnail: context.flag("thumbnail"), large: true) }
            header("Thingforge")
            panel {
                PrinterResult(context: context, printer: Samples.printers[0])
                Divider()
                PrintResult(context: context, print: Samples.prints[2])
                Divider()
                HStack(spacing: Tokens.Spacing.m) {
                    Image(systemName: "magnifyingglass")
                        .frame(width: Tokens.Size.thumbnail)
                    Text(context.text("Search in App"))
                    Spacer(minLength: 0)
                }
                .padding(Tokens.Spacing.m)
                .accessibilityIdentifier(context.id("search-in-app"))
            }
        }
    }

    private func header(_ title: String) -> some View {
        Text(context.text(title))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.4), radius: Tokens.Spacing.xs)
            .padding(.horizontal, Tokens.Spacing.s)
    }

    private func panel(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 0) { content() }
            .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
    }
}

/// A model as a search result: its thumbnail, name, what it takes, and the app it opens in.
private struct ModelResult: View {
    let context: EntryContext
    let model: Samples.Model
    let thumbnail: Bool
    var large = false

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            if thumbnail {
                RoundedRectangle(cornerRadius: Tokens.Radius.m)
                    .fill(model.color.gradient)
                    .overlay {
                        Image(systemName: model.systemImage)
                            .font(large ? .title2 : .title3)
                            .foregroundStyle(.white)
                    }
                    .frame(width: Tokens.Size.thumbnail * (large ? 1.4 : 1), height: Tokens.Size.thumbnail * (large ? 1.4 : 1))
                    .accessibilityHidden(true)
            } else {
                GlanceAppTile()
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(model.name))
                    .font(.headline)
                Text(context.text("Model · \(model.material) · \(model.minutes) min"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(context.text("\(model.author) · \(model.license)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: Tokens.Spacing.s)
            if thumbnail { GlanceAppTile(size: .small) }
        }
        .padding(Tokens.Spacing.m)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(context.id("model-\(model.id)"))
    }
}

/// A printer as a search result, with its state in words and a symbol, not color alone.
private struct PrinterResult: View {
    let context: EntryContext
    let printer: Samples.Printer

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            IconTile(systemImage: printer.systemImage, color: printer.color)
                .frame(width: Tokens.Size.thumbnail)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(printer.name))
                    .font(.headline)
                Label(context.text(GlanceStatus.word(printer.state, printer: printer)),
                      systemImage: GlanceStatus.symbol(printer.state))
                    .font(.subheadline)
                    .foregroundStyle(Color(GlanceStatus.color(printer.state)))
            }
            Spacer(minLength: Tokens.Spacing.s)
            GlanceAppTile(size: .small)
        }
        .padding(Tokens.Spacing.m)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(context.id("printer-\(printer.id)"))
    }
}

private struct PrintResult: View {
    let context: EntryContext
    let print: Samples.Print

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            Image(systemName: print.outcome == .done ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(print.outcome == .done ? Color(Tokens.Color.Printer.done) : Color(Tokens.Color.Printer.error))
                .frame(width: Tokens.Size.thumbnail)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(print.model))
                    .font(.headline)
                Text(context.text("Print · \(print.outcome.rawValue.capitalized) · \(print.printer) · \(print.date)"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Tokens.Spacing.m)
        .accessibilityElement(children: .combine)
    }
}

/// Siri Suggestions: apps people may want next, and the running print as a suggested action.
private struct SiriSuggestions: View {
    let context: EntryContext

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(context.text("Siri Suggestions"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.4), radius: Tokens.Spacing.xs)
                .padding(.horizontal, Tokens.Spacing.s)
            HStack(alignment: .top, spacing: Tokens.Spacing.l) {
                suggestedApp(GlanceAppTile(size: .large), name: "Thingforge")
                suggestedApp(IconTile(systemImage: "camera.fill", color: .gray, size: .large), name: "Camera")
                suggestedApp(IconTile(systemImage: "note.text", color: .yellow, size: .large), name: "Notes")
                suggestedApp(IconTile(systemImage: "folder.fill", color: .blue, size: .large), name: "Files")
            }
            .padding(Tokens.Spacing.m)
            .frame(maxWidth: .infinity)
            .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
            if context.state == .empty {
                Text(context.text("No suggested actions yet: they come from what you do in Thingforge."))
                    .font(.footnote)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Tokens.Spacing.s)
            } else {
                VStack(spacing: 0) {
                    suggestion(title: "Check tower.3mf", detail: "Ender 3 Pro · 42 % · 1 h 12 min left",
                               systemImage: "printer.fill", color: Samples.printers[0].color)
                    Divider()
                    suggestion(title: "Open Benchy", detail: "You often open it in the morning",
                               systemImage: "sailboat.fill", color: Samples.models[0].color)
                }
                .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }
    }

    private func suggestedApp(_ tile: some View, name: String) -> some View {
        VStack(spacing: Tokens.Spacing.xs) {
            tile
            Text(context.text(name))
                .font(.caption)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    private func suggestion(title: String, detail: String, systemImage: String, color: Color) -> some View {
        HStack(spacing: Tokens.Spacing.m) {
            IconTile(systemImage: systemImage, color: color)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(title))
                    .font(.headline)
                Text(context.text(detail))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: Tokens.Spacing.s)
            GlanceAppTile(size: .small)
        }
        .padding(Tokens.Spacing.m)
        .accessibilityElement(children: .combine)
    }
}
