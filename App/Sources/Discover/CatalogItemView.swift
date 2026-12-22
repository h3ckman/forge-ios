// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import ModelViewer
import Sampo3DGeometry
import SwiftUI

/// A model's page (forge D-33): pictures, who made it and where it's from, the licence in plain
/// words, whether it fits the printer, printing notes, files; Open on the Plate, Add to
/// Library, Save. Originals can be resized here before they're built.
struct CatalogItemView: View {
    let model: DiscoverModel
    /// The listing as search or a shelf had it; another site's model is then read in full
    /// (its files and licence often aren't in the listing).
    @State private var item: CatalogItem

    init(item: CatalogItem, model: DiscoverModel) {
        self.model = model
        _item = State(initialValue: item)
    }
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.displayUnits) private var units
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.workspaceLayout) private var layout
    @Environment(\.dynamicTypeSize) private var typeSize
    /// A built Original's sizes, millimeters by its generator's setting id.
    @State private var values: [String: Double] = [:]
    /// A built Original's size at `values`, from its last build.
    @State private var builtSize: Dimensions?
    @State private var working: Work?
    @State private var problem: String?
    @State private var added: String?
    @State private var addedProject: URL?

    enum Work: Equatable { case opening(URL?), adding }

    private var size: Dimensions? { builtSize ?? item.printSize }

    private var original: BuiltOriginal? { BuiltOriginal(item) }

    private var shapeProblems: [GeneratorFinding] { original?.findings(values).filter(\.isError) ?? [] }
    private var source: CatalogSource? { model.source(item.source) }

    /// Another site's model (forge `docs/content-policy.md`): reports go to the site, where its
    /// own Report button is; hiding is on this device.
    private func siteMenu(_ source: CatalogSource) -> some View {
        Menu("More", systemImage: "ellipsis.circle") {
            if let page = item.pageURL {
                Button("Report on \(source.name)…", systemImage: "flag") { openURL(page) }
            }
            Button("Hide This Model", systemImage: "eye.slash") {
                DiscoverSites.shared.hide(item)
                dismiss()
            }
            if let creator = item.creator {
                Button("Hide Models by \(creator.name)", systemImage: "person.crop.circle.badge.xmark") {
                    DiscoverSites.shared.hideCreator(of: item, sourceName: source.name)
                    dismiss()
                }
            }
        }
    }

    var body: some View {
        List {
            Section { header }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            if let original { sizeSection(original) }
            fitSection
            licenseSection
            if let instructions = item.instructions { instructionsSection(instructions) }
            if !item.notes.isEmpty || item.testPrinted { notesSection }
            if item.files.count > 1 || item.files.contains(where: \.isArchive) { filesSection }
            linksSection
        }
        .listStyle(.insetGrouped)
        .contentMargins(.horizontal, layout == .compact ? 0 : Tokens.Spacing.xl, for: .scrollContent)
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if let page = item.pageURL, !page.isFileURL { ShareLink(item: page) }
                Button(model.isSaved(item) ? "Saved" : "Save", systemImage: model.isSaved(item) ? "bookmark.fill" : "bookmark") {
                    Task { await model.toggleSaved(item) }
                }
                if let source, source.kind == .site { siteMenu(source) }
            }
        }
        .alert("Couldn't open the model", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(problem ?? "") }
        .alert("Added to Library", isPresented: Binding(get: { added != nil }, set: { if !$0 { added = nil } })) {
            Button("Show in Library") {
                AppRouter.shared.project = addedProject
                AppRouter.shared.tab = .projects
            }
            Button("OK", role: .cancel) {}
        } message: { Text(added ?? "") }
        .onAppear { if values.isEmpty, let original { values = original.presetSizes } }
        .task(id: values) {
            guard let original, let size = try? await original.build(values).size else { return }
            builtSize = Dimensions(x: Double(size.x), y: Double(size.y), z: Double(size.z))
        }
        .task(id: item.id) {
            guard source?.kind == .site, let full = try? await model.catalog.item(item.id) else { return }
            item = full
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            media
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(item.title).font(.title.bold())
                if let creator = item.creator {
                    Text("by \(creator.name)").font(.headline).foregroundStyle(.secondary)
                }
                if let source { Text("From \(source.name)").font(.subheadline).foregroundStyle(.secondary) }
                if let source, item.flags.contains(.staffPick) {
                    Label("Picked by \(source.name)", systemImage: "star").font(.subheadline).foregroundStyle(.secondary)
                }
                if item.flags.contains(.aiGenerated) {
                    Label(source.map { String(localized: "Made with AI, says \($0.name)") } ?? String(localized: "Made with AI"), systemImage: "sparkles")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if let summary = item.summary { Text(summary).font(.body).padding(.top, Tokens.Spacing.xs) }
            }
            .padding(.horizontal, Tokens.Spacing.l)
            actions.padding(.horizontal, Tokens.Spacing.l)
        }
        .padding(.bottom, Tokens.Spacing.s)
    }

    @ViewBuilder private var media: some View {
        if item.images.count > 1 && model.loadsImages {
            TabView {
                ForEach(item.images, id: \.url) { image in
                    AsyncImage(url: image.url) { $0.resizable().scaledToFit() } placeholder: { ProgressView() }
                }
            }
            .tabViewStyle(.page)
            .frame(height: 300)
        } else {
            CatalogArtwork(item: item, model: model, sizes: original == nil ? nil : values, aspect: layout == .compact ? 4 / 3 : 16 / 9)
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                .frame(maxHeight: layout == .compact ? nil : 400)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Tokens.Spacing.l)
        }
    }

    /// Open and Add one above the other, each across the column: on a phone, or at large text.
    private var stacksActions: Bool { layout == .compact || typeSize.isAccessibilitySize }

    @ViewBuilder private var actions: some View {
        switch item.access {
        case .build, .download:
            let stack = stacksActions
                ? AnyLayout(VStackLayout(spacing: Tokens.Spacing.m)) : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
            stack { openButton; addButton }
            .disabled(working != nil || !shapeProblems.isEmpty)
        case .link:
            if let page = item.pageURL {
                Button("Open \(source?.name ?? String(localized: "the Page"))", systemImage: "safari") { openURL(page) }
                    .actionButton(.primary, fillsWidth: stacksActions)
            }
        }
    }

    private var openButton: some View {
        Button {
            Task { await open(item.files.first) }
        } label: {
            Group {
                if case .opening = working {
                    HStack(spacing: Tokens.Spacing.s) { ProgressView().tint(.white); Text("Downloading…") }
                } else {
                    Label("Open on the Plate", systemImage: "cube")
                }
            }
        }
        .actionButton(.primary, fillsWidth: stacksActions)
    }

    private var addButton: some View {
        Button {
            Task { await addToProjects() }
        } label: {
            Group {
                if working == .adding {
                    HStack(spacing: Tokens.Spacing.s) { ProgressView(); Text("Adding…") }
                } else {
                    Label("Add to Library", systemImage: "folder.badge.plus")
                }
            }
        }
        .actionButton(.secondary, fillsWidth: stacksActions)
    }

    // MARK: Sections

    private func sizeSection(_ original: BuiltOriginal) -> some View {
        let fields = original.fields
        let preset = original.presetSizes
        return Section {
            ForEach(fields) { field in
                if case .number(let minimum?, let maximum?, let step, _, _) = field.kind {
                    let fallback = preset[field.id] ?? minimum
                    let step = step ?? ModelSizesView.step(fallback)
                    NumberEntry(Text(verbatim: field.title), value: Binding(get: { values[field.id] ?? fallback }, set: { values[field.id] = $0 }),
                                in: minimum...maximum, step: step, unit: "mm", fractionDigits: ModelSizesView.fractionDigits(step))
                        .accessibilityHint(Text(verbatim: field.summary ?? ""))
                }
            }
            Button("Reset Sizes", systemImage: "arrow.counterclockwise") { values = preset }
                .disabled(values == preset)
        } header: {
            Text("Sizes")
        } footer: {
            VStack(alignment: .leading) {
                ForEach(shapeProblems, id: \.self) { finding in
                    Text(verbatim: GeneratorFindingMessage.text(for: finding, field: fields.first { finding.settings.contains($0.id) }, units: units))
                        .foregroundStyle(.red)
                }
                ForEach(fields.filter { $0.summary != nil }) { field in
                    Text(verbatim: field.summary ?? "").accessibilityHidden(true)
                }
            }
        }
    }

    private var fitSection: some View {
        Section {
            if let size { LabeledContent("Size", value: size.formatted) }
            if let bed = model.bed {
                switch model.fit(size) {
                case .fits?: Label("Fits \(bed.name) (\(bed.volume.formatted))", systemImage: "checkmark.circle").foregroundStyle(.green)
                case .fitsTurned?: Label("Fits \(bed.name) turned 90° on the bed", systemImage: "rotate.right")
                case .tooBig?: Label("Bigger than \(bed.name) (\(bed.volume.formatted)): scale it down on the plate", systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                case nil: EmptyView()
                }
            }
        } header: {
            Text("Fit")
        } footer: {
            if model.bed == nil { Text("Add a printer with its build volume to see whether models fit.") }
            else if size == nil { Text("The source doesn't give a size; the plate shows it once the model is on it.") }
        }
    }

    private var licenseSection: some View {
        let license = item.license
        return Section {
            LabeledContent("Licence") { LicenseLabel(license: license) }
            permission("Sell prints", allowed: license.allowsCommercialUse)
            permission("Remix and change it", allowed: license.allowsDerivatives)
            LabeledContent("Credit the creator", value: license.requiresAttribution ? String(localized: "Required") : String(localized: "Not required"))
            if license.isShareAlike { Text("Remixes must use the same licence.").font(.footnote) }
            if let url = license.url { Link("Read the Licence", destination: url) }
        } header: {
            Text("Licence")
        } footer: {
            if let terms = license.terms { Text(terms) }
        }
    }

    private func permission(_ title: LocalizedStringKey, allowed: Bool) -> some View {
        LabeledContent(title) {
            Text("\(Image(systemName: allowed ? "checkmark" : "xmark")) \(allowed ? String(localized: "Yes") : String(localized: "No"))")
                .foregroundStyle(allowed ? .green : .secondary)
        }
    }

    private var notesSection: some View {
        Section {
            ForEach(item.notes, id: \.self) { Text($0) }
        } header: {
            Text("Printing notes")
        } footer: {
            Text(item.testPrinted ? "Thingforge printed this and wrote these notes from that print." : "Not test-printed by Thingforge yet: these notes describe the file.")
        }
    }

    private func instructionsSection(_ text: String) -> some View {
        Section("Instructions") {
            Text(text)
        }
    }

    private var filesSection: some View {
        Section {
            ForEach(item.files) { file in
                Button {
                    Task { await open(file) }
                } label: {
                    HStack(spacing: Tokens.Spacing.m) {
                        if let thumbnail = file.thumbnail, model.loadsImages {
                            AsyncImage(url: thumbnail) { $0.resizable().scaledToFit() } placeholder: { Color.secondary.opacity(0.1) }
                                .frame(width: 44, height: 44)
                                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                                .accessibilityHidden(true)
                        }
                        VStack(alignment: .leading) {
                            Text(file.name).lineLimit(2).truncationMode(.middle)
                            if let detail = fileDetail(file) { Text(detail).font(.footnote).foregroundStyle(.secondary) }
                        }
                        Spacer(minLength: Tokens.Spacing.s)
                        if working == .opening(file.url) { ProgressView() } else {
                            Image(systemName: file.isArchive ? "doc.zipper" : "cube").foregroundStyle(.secondary).accessibilityHidden(true)
                        }
                    }
                }
                .disabled(working != nil)
            }
        } header: {
            Text("Files")
        } footer: {
            if item.files.contains(where: \.isArchive) {
                Text("Zip archives are unpacked: Open puts their models on the plate, and Add to Library keeps their models and guides.")
            }
        }
    }

    private func fileDetail(_ file: CatalogFile) -> String? {
        let updated = file.modified.flatMap { modified in
            item.published.map { modified > $0.addingTimeInterval(86_400) } == true
                ? String(localized: "updated \(modified.formatted(date: .abbreviated, time: .omitted))") : nil
        }
        let parts = [file.format.uppercased(), file.bytes.map { Int64($0).formatted(.byteCount(style: .file)) }, file.dimensions?.formatted,
                     file.downloads.map { String(localized: "\($0.formatted(.number.notation(.compactName))) downloads") }, updated].compactMap { $0 }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder private var linksSection: some View {
        if (item.pageURL.map { !$0.isFileURL } ?? false) || !item.links.isEmpty || item.creator?.url != nil {
            Section("Links") {
                if let page = item.pageURL, !page.isFileURL { Link("Source Page", destination: page) }
                ForEach(item.links, id: \.url) { Link($0.title, destination: $0.url) }
                if let creator = item.creator, let url = creator.url { Link("More from \(creator.name)", destination: url) }
            }
        }
    }

    // MARK: Actions

    private func open(_ file: CatalogFile?) async {
        if let original {
            working = .opening(nil)
            defer { working = nil }
            do {
                openWorkspace.with(try await original.objects(values, name: item.title), title: item.title)
            } catch {
                problem = error.localizedDescription
            }
            return
        }
        guard let file else { problem = CatalogActions.ActionError.nothingToOpen.localizedDescription; return }
        working = .opening(file.url)
        defer { working = nil }
        do {
            let local = try await CatalogActions.download(file, of: item, catalog: model.catalog)
            let contents = try CatalogActions.contents(of: local, file: file)
            guard !contents.models.isEmpty else { throw CatalogActions.ActionError.nothingToOpen }
            var objects: [ImportedObject] = []
            for model in contents.models { objects += try await CatalogActions.objects(from: model, units: file.units) }
            openWorkspace.with(objects, title: item.title)
        } catch {
            problem = error.localizedDescription
        }
    }

    private func addToProjects() async {
        working = .adding
        defer { working = nil }
        do {
            var files: [(name: String, data: URL, source: URL?)] = []
            if let original {
                let temp = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).stl")
                try await original.build(values).mesh.stlData(header: "Thingforge Originals").write(to: temp)
                files.append(("\(item.title).stl", temp, nil))
            } else {
                for file in item.files {
                    let local = try await CatalogActions.download(file, of: item, catalog: model.catalog)
                    for unpacked in try CatalogActions.contents(of: local, file: file).all {
                        files.append((unpacked.lastPathComponent, unpacked, file.url))
                    }
                }
            }
            let result = try await CatalogActions.addToProjects(item, files: files)
            addedProject = result.project
            added = String(localized: "It's in the project “\(result.projectName)”, with its source, creator and licence.")
        } catch {
            problem = error.localizedDescription
        }
    }
}

#Preview("Original") {
    let model = DiscoverModel(savedFile: nil, projects: { [] })
    return NavigationStack { CatalogItemView(item: model.content!.originals[3], model: model) }
}
