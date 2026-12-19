// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension NavigationEntries {
    static let navigationBar = GalleryEntry(
        id: "native.navigation-bar", name: "Navigation bar",
        summary: "The page's title, its live state, and the way back.",
        group: .navigation, layer: .native,
        variants: [Variant("large-title", "Large Title"), Variant("inline-title", "Inline Title"),
                   Variant("subtitle", "Subtitle"), Variant("title-menu", "Title Menu"),
                   Variant("search", "Search in the Bar"), Variant("scroll-edge", "Scroll Edge Effects")],
        states: [.full],
        controls: [.textLength, .choice("edge", "Edge effect", ["Soft", "Hard"], initial: "Soft")],
        rules: [9, 11, 16, 18],
        builtFrom: ["NavigationStack(path:)", ".navigationTitle", ".navigationBarTitleDisplayMode", ".navigationSubtitle",
                    ".toolbarTitleMenu", ".searchable(placement: .navigationBarDrawer)", ".scrollEdgeEffectStyle"],
        usedIn: ["Library", "Printer", "Discover", "Settings"],
        whenToUse: "On every page in a navigation stack: a large title at the top of a tab, an inline title on pushed pages, the live state in the subtitle, and a title menu when the page can switch between things of one kind, such as printers.",
        whenNotToUse: "Not on detail pages and editors that float their controls over the content (rule 7). Don't put actions in the title menu that belong in the toolbar.",
        motion: "The large title shrinks into the bar as the page scrolls, and the edge effect fades the content under the bar. Pushing a page slides it in; with Reduce Motion it cross-fades.",
        snippet: """
        PrinterPage(printer)
            .navigationTitle(printer.name)
            .navigationSubtitle("Printing · 42%")
            .toolbarTitleMenu {
                Picker("Printer", selection: $printerID) { … }
            }
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        NavigationBarStage(context: context)
            .id(context.variant)
    }
}

private struct NavigationBarStage: View {
    let context: EntryContext

    var body: some View {
        switch context.variant {
        case "inline-title": InlineTitle(context: context)
        case "subtitle": Subtitle(context: context)
        case "title-menu": TitleMenu(context: context)
        case "search": SearchInBar(context: context)
        case "scroll-edge": ScrollEdge(context: context)
        default: LargeTitle(context: context)
        }
    }
}

private struct LargeTitle: View {
    let context: EntryContext

    var body: some View {
        NavigationStack {
            NavigationEntries.PrinterList(context: context)
                .navigationTitle(Text(context.text("Printers", long: "Printers in the workshop")))
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Add Printer", systemImage: "plus") {}
                            .accessibilityIdentifier(context.id("add"))
                    }
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Settings", systemImage: "gearshape") {}
                    }
                }
        }
    }
}

/// A pushed page: an inline title, and Back as a circle (rule 18).
private struct InlineTitle: View {
    let context: EntryContext
    @State private var path = [Samples.models[1]]

    var body: some View {
        NavigationStack(path: $path) {
            List(Samples.models) { model in
                NavigationLink(value: model) {
                    NavigationEntries.ModelRow(model: model, context: context)
                }
            }
            .navigationTitle(Text(context.text("Library")))
            .navigationDestination(for: Samples.Model.self) { model in
                NavigationEntries.ModelDetail(model: model, context: context,
                                              title: context.text(model.name, long: "\(model.name), printed in \(model.material)"))
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Share", systemImage: "square.and.arrow.up") {}
                        }
                    }
            }
        }
        .accessibilityIdentifier(context.id("stack"))
    }
}

/// The live state under the large title (rule 9).
private struct Subtitle: View {
    let context: EntryContext

    var body: some View {
        NavigationStack {
            NavigationEntries.PrinterDetail(printer: Samples.printers[0], context: context)
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("Pause", systemImage: "pause.fill") {}
                        Button("Camera", systemImage: "video") {}
                    }
                }
        }
    }
}

/// Switches printers from the title.
private struct TitleMenu: View {
    let context: EntryContext
    @State private var printerID = Samples.printers[0].id

    var body: some View {
        NavigationStack {
            NavigationEntries.PrinterDetail(printer: printer, context: context)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarTitleMenu {
                    Picker(context.text("Printer"), selection: $printerID) {
                        ForEach(Samples.printers) { printer in
                            Label(context.text(printer.name), systemImage: printer.systemImage).tag(printer.id)
                        }
                    }
                    Divider()
                    Button(context.text("Rename…"), systemImage: "pencil") {}
                    Button(context.text("Add Printer…"), systemImage: "plus") {}
                }
                .accessibilityIdentifier(context.id("page"))
        }
    }

    private var printer: Samples.Printer {
        Samples.printers.first { $0.id == printerID } ?? Samples.printers[0]
    }
}

/// A printer's files, with the search field always showing under the title.
private struct SearchInBar: View {
    let context: EntryContext
    @State private var query = ""

    private var files: [String] {
        Samples.models.map { $0.name.lowercased().replacing(" ", with: "-") + ".gcode" }
    }

    private var results: [String] {
        query.isEmpty ? files : files.filter { $0.localizedStandardContains(query) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    List(results, id: \.self) { file in
                        Label {
                            Text(verbatim: context.text(file))
                        } icon: {
                            Image(systemName: "doc.text")
                        }
                    }
                }
            }
            .navigationTitle(Text(context.text("Files")))
            .navigationSubtitle(Text(context.text("Ender 3 Pro")))
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: Text(context.text("File name")))
            .accessibilityIdentifier(context.id("search"))
        }
    }
}

/// Colorful content under the bars, so the edge effect shows.
private struct ScrollEdge: View {
    let context: EntryContext

    private var style: ScrollEdgeEffectStyle { context.choice("edge") == "Hard" ? .hard : .soft }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                    ForEach(0..<36, id: \.self) { index in
                        swatch(index)
                    }
                }
                .padding(Tokens.Spacing.l)
            }
            .defaultScrollAnchor(.center, for: .initialOffset)
            .scrollEdgeEffectStyle(style, for: [.top, .bottom])
            .navigationTitle(Text(context.text("Models")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Sort", systemImage: "arrow.up.arrow.down") {}
                }
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button(context.text("Import"), systemImage: "plus") {}
                        .buttonStyle(.glassProminent).tint(.accentFill)
                }
            }
            .accessibilityIdentifier(context.id("scroll"))
        }
    }

    /// The tile colors light enough that white text on them fails contrast (rule 41); their
    /// labels are black.
    private static let lightTiles: [Color] = [.orange, .yellow, .teal, .cyan, .mint, .green]

    private func swatch(_ index: Int) -> some View {
        let model = Samples.models[index % Samples.models.count]
        return VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Image(systemName: model.systemImage).font(.title2)
            Spacer(minLength: Tokens.Spacing.xxl)
            Text(context.text(model.name)).font(.subheadline.weight(.semibold))
            Text(context.text(model.material)).font(.caption)
        }
        .foregroundStyle(Self.lightTiles.contains(model.color) ? Color.black : Color.white)
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(model.color.gradient, in: .rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}
