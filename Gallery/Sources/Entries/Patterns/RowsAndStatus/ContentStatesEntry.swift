// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension RowsAndStatusPatternEntries {
    static let contentStates = GalleryEntry(
        id: "kit.content-states", name: "Empty, Loading & Error",
        summary: "Every content view's other states: empty with its one action, loading in place, an error with Retry and details, offline, and permission denied.",
        group: .feedbackAndTeaching, layer: .pattern, status: .needsReview,
        variants: [Variant("library", "Tab Root"), Variant("sheet", "In a Sheet"),
                   Variant("printer", "Live Page", note: "Offline keeps the page and shows its values as “—” in place."),
                   Variant("files", "Loading in Place"), Variant("discovery", "Discovery"),
                   Variant("loading", "Loading Patterns",
                           note: "Apple's defaults first: redacted shapes, a spinner in place, and a message when there's nothing to show. Printing in is our own, for collections."),
                   Variant("tour", "Every Phase", note: "Moves through every phase, cross-fading between them.")],
        states: [.full, .empty, .loading, .error],
        controls: [.textLength,
                   .choice("problem", "Error kind", ContentProblem.allCases.map(\.rawValue)),
                   .choice("loading", "Loading style", ["As Designed", "Printing", "Redacted", "Spinner"])],
        rules: [22, 23, 26, 38, 39, 42, 47],
        builtFrom: ["ContentStateView", "ContentPhase", "ContentMessage", "ContentUnavailableView", ".redacted(reason: .placeholder)",
                    ".printingPlaceholder(isLoading:) (custom: the content's redacted shapes printing in, layer by layer, under its outline)",
                    "PrintingPlaceholder", "ProgressView", "StatusHero", "CameraTile",
                    "UIApplication.openSettingsURLString", "Picker", ".pickerStyle(.inline)", ".sensoryFeedback(trigger:)"],
        usedIn: ["Every page", "Library", "Printer", "Choose Filament", "Add Printer (discovery)"],
        whenToUse: "Every content view has all of these (rule 22). Centered on a tab's root, at the top in a sheet. Loading keeps the layout, with Apple's defaults first: the content's shapes redacted, a spinner in place for one thing, and ContentUnavailableView when there's nothing to show. Printing in is our custom loading look for collections and tables, where many items load at once: it's built on the redacted shapes, printed in layer by layer under the item's outline, so the wait reads as Thingforge making something (rule 47). Errors say what happened and offer Retry, with details on request; offline offers Retry; a permission that's off says why it's needed and opens Settings.",
        whenNotToUse: "A page that still has something useful to show: keep it and mark what's missing in place (the Live Page variant's offline). A blocking alert for a failure the page can show. A spinner over a layout that has a shape: print or redact the shape instead.",
        motion: "Phases cross-fade at the standard duration; placeholders print in layer by layer and the content fades in where the print was; Show Details opens in place. An error arriving plays the error haptic, content arriving after Retry a success. With Reduce Motion phases swap at once and placeholders are still.",
        snippet: """
        ContentStateView(phase, placement: .centered) {
            ModelGrid(models)
        } placeholder: {
            ModelGrid(Model.placeholders)
        }
        // phase: .loading(.printing), .empty(message),
        //        .failed(message, details: Text(error.localizedDescription)),
        //        .offline(.offline(retry: reload)), .denied(message)
        """,
        stage: .fill(minHeight: 520),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        ContentStatesStage(context: context)
    }
}

/// The kind of failure the Error state shows.
enum ContentProblem: String, CaseIterable {
    case failed = "Failed", offline = "Offline", denied = "Permission Denied"
}

// MARK: - Stage

private struct ContentStatesStage: View {
    let context: EntryContext
    /// A phase the stage moved to by itself: Retry loading then succeeding, the tour's stop.
    @State private var moved: ContentPhase.Kind?
    @State private var tourStop = 0
    @State private var loads = 0

    private static let tour: [ContentPhase.Kind] = [.loading, .content, .empty, .failed, .offline, .denied]

    private var problem: ContentProblem {
        if context.isOffline { return .offline }
        return ContentProblem(rawValue: context.choice("problem")) ?? .failed
    }

    private var kind: ContentPhase.Kind {
        if context.variant == "tour" { return Self.tour[tourStop] }
        if let moved { return moved }
        switch context.state {
        case .empty: return .empty
        case .loading: return .loading
        case .error:
            switch problem {
            case .failed: return .failed
            case .offline: return .offline
            case .denied: return .denied
            }
        case .full, .disabled: return context.isOffline ? .offline : .content
        }
    }

    var body: some View {
        Group {
            switch context.variant {
            case "sheet": FilamentSheet(context: context, phase: phase(for: .sheet))
            case "printer": PrinterPage(context: context, kind: kind, phase: phase(for: .printer))
            case "files": PrinterFiles(context: context, kind: kind, phase: phase(for: .files))
            case "discovery": Discovery(context: context, kind: kind, retry: retry)
            case "loading": LoadingPatterns(context: context)
            default: LibraryRoot(context: context, phase: phase(for: .library), caption: context.variant == "tour" ? kind : nil)
            }
        }
        .sensoryFeedback(trigger: kind) { old, new in
            switch new {
            case .failed: .error
            case .content where old == .loading && loads > 0: .success
            default: nil
            }
        }
        .onChange(of: context.state) { moved = nil }
        .onChange(of: context.variant) { moved = nil; tourStop = 0 }
        .onChange(of: problem) { moved = nil }
        .rowsAndStatusTicker(context.variant == "tour", id: "tour") {
            tourStop = (tourStop + 1) % Self.tour.count
        }
        .formsStageHeight(700)
        .accessibilityIdentifier(context.id("content"))
    }

    // MARK: Phases

    private enum Place { case library, sheet, printer, files }

    private var loadingStyle: ContentPhase.Loading? {
        switch context.choice("loading") {
        case "Printing": .printing
        case "Redacted": .redacted
        case "Spinner": .spinner
        default: nil
        }
    }

    private func phase(for place: Place) -> ContentPhase {
        let messages = Messages(context: context, place: place)
        switch kind {
        case .content: return .content
        case .loading:
            let designed: ContentPhase.Loading = switch place {
            case .library: .printing
            case .sheet, .printer: .redacted
            case .files: .spinner
            }
            return .loading(loadingStyle ?? designed)
        case .empty: return .empty(messages.empty(action: retry))
        case .failed: return .failed(messages.failed(retry: retry), details: messages.details)
        case .offline: return .offline(.offline(Text(context.text(messages.offlineLine)), retry: retry))
        case .denied: return .denied(messages.denied(action: retry))
        }
    }

    /// Retry, or the empty state's action: loads for a moment, then shows the content.
    private func retry() {
        loads += 1
        moved = .loading
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            moved = .content
        }
    }

    /// What each place says in each phase.
    private struct Messages {
        let context: EntryContext
        let place: Place

        func empty(action: @escaping @MainActor () -> Void) -> ContentMessage {
            switch place {
            case .library:
                ContentMessage(Text(context.text("No Models Yet")), systemImage: "cube",
                               description: Text(context.text("Models you add from Files, Discover or Create show here.")),
                               action: .init(Text(context.text("Add Models")), systemImage: "plus", perform: action))
            case .sheet:
                ContentMessage(Text(context.text("No Spools")), systemImage: "circle.dashed",
                               description: Text(context.text("Add a spool to pick its color and temperatures.")),
                               action: .init(Text(context.text("Add Spool")), systemImage: "plus", perform: action))
            case .printer:
                ContentMessage(Text(context.text("No Printer Yet")), systemImage: "printer",
                               description: Text(context.text("Add a printer to heat, print and watch from here. Or export G-code and print it yourself.")),
                               action: .init(Text(context.text("Add Printer")), systemImage: "plus", perform: action))
            case .files:
                ContentMessage(Text(context.text("No Files on the Printer")), systemImage: "doc",
                               description: Text(context.text("G-code you send to this printer shows here.")),
                               action: .init(Text(context.text("Choose G-code…")), systemImage: "doc.badge.plus", perform: action))
            }
        }

        func failed(retry: @escaping @MainActor () -> Void) -> ContentMessage {
            let title: String = switch place {
            case .library: "Couldn't Read the Library"
            case .sheet: "Couldn't Load Spools"
            case .printer: "Klipper Isn't Ready"
            case .files: "Couldn't List Files"
            }
            let line: String = switch place {
            case .library: "One project's file couldn't be read. The rest of your library is safe."
            case .sheet: "Spoolman answered with an error."
            case .printer: "The printer's controller shut down. Restart the firmware from here once it's safe."
            case .files: "The printer answered, but its file list was cut short."
            }
            return ContentMessage(Text(context.text(title)), systemImage: "exclamationmark.triangle",
                                  description: Text(context.text(line)), action: .retry(retry))
        }

        var details: Text {
            switch place {
            case .library: Text(verbatim: "NSFileReadCorruptFileError (259)\niCloud Drive › Thingforge › Gridfinity bin › forge.json\nline 14: unexpected end of data")
            case .sheet: Text(verbatim: "GET /api/v1/spool → 500 Internal Server Error\nspoolman 0.21.1")
            case .printer: Text(verbatim: "MCU 'mcu' shutdown: Timer too close\nOnce the underlying issue is corrected, use FIRMWARE_RESTART.")
            case .files: Text(verbatim: "GET /server/files/list → timed out after 10 s\nender.local")
            }
        }

        var offlineLine: String {
            switch place {
            case .library: "Projects in iCloud Drive show when this iPhone is online. Downloaded ones are still here."
            case .sheet: "Spoolman can't be reached. Check that the Pi is on."
            case .printer, .files: "Last seen 12 min ago. Check that it's on and on the same network."
            }
        }

        func denied(action: @escaping @MainActor () -> Void) -> ContentMessage {
            switch place {
            case .library:
                ContentMessage(Text(context.text("Can't Open Your Folder")), systemImage: "folder.badge.questionmark",
                               description: Text(context.text("Choose the projects folder again so Thingforge can read it. Your files haven't changed.")),
                               action: .init(Text(context.text("Choose Folder…")), systemImage: "folder", perform: action))
            case .sheet:
                ContentMessage(Text(context.text("Camera Access Is Off")), systemImage: "camera",
                               description: Text(context.text("Allow the camera in Settings to scan a spool's label. Photos stay on this iPhone.")))
            case .printer:
                ContentMessage(Text(context.text("Local Network Is Off")), systemImage: "network.slash",
                               description: Text(context.text("Thingforge needs Local Network to reach printers on your Wi-Fi. Nothing leaves your network.")))
            case .files:
                ContentMessage(Text(context.text("The Printer Refused the Key")), systemImage: "key",
                               description: Text(context.text("The API key saved for this printer was rejected. Enter it again to see its files.")),
                               action: .init(Text(context.text("Enter Key…")), systemImage: "key", perform: action))
            }
        }
    }
}

// MARK: - Tab root: the Library

private struct LibraryRoot: View {
    let context: EntryContext
    let phase: ContentPhase
    let caption: ContentPhase.Kind?
    @ScaledMetric(relativeTo: .body) private var tile = Tokens.Size.thumbnail * 3

    private var printsShapes: Bool {
        if case .loading(.printing) = phase { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            ContentStateView(phase, placement: .centered) {
                ScrollView { grid(context.models.isEmpty ? Samples.models : context.models, placeholder: false) }
            } placeholder: {
                // Printing prints the tiles' own shapes; redacted keeps the words' shapes, and the
                // pictures, which redaction leaves in color, print themselves (rule 47).
                ScrollView { grid(Samples.models, placeholder: !printsShapes) }.scrollDisabled(true)
            }
            .navigationTitle(context.text("Library"))
            .toolbar {
                if let caption {
                    ToolbarItem(placement: .status) {
                        Text(context.text(Self.name(caption))).font(.caption).foregroundStyle(.secondary)
                            .contentTransition(.interpolate)
                    }
                }
            }
        }
    }

    private func grid(_ models: [Samples.Model], placeholder: Bool) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: tile), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.l) {
            ForEach(models) { model in
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Group {
                        if placeholder {
                            // A picture with no shape yet prints itself (rule 47).
                            PrintingPlaceholder(in: .rect(cornerRadius: Tokens.Radius.l))
                        } else {
                            RowsAndStatusArt(systemImage: model.systemImage, color: model.color, font: .largeTitle)
                                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                        }
                    }
                    .aspectRatio(1, contentMode: .fit)
                    Text(context.text(model.name)).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(context.text("\(model.material) · \(model.grams) g")).font(.caption).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(Tokens.Spacing.l)
    }

    static func name(_ kind: ContentPhase.Kind) -> String {
        switch kind {
        case .content: "Content"
        case .loading: "Loading"
        case .empty: "Empty"
        case .failed: "Failed"
        case .offline: "Offline"
        case .denied: "Permission denied"
        }
    }
}

// MARK: - In a sheet: Choose Filament

private struct FilamentSheet: View {
    let context: EntryContext
    let phase: ContentPhase
    @State private var chosen = "pla-orange"

    var body: some View {
        NavigationStack {
            ContentStateView(phase, placement: .top) {
                list(context.filaments.isEmpty ? Samples.filaments : context.filaments)
            } placeholder: {
                list(Samples.filaments)
            }
            .navigationTitle(context.text("Choose Filament"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .close) {} }
                ToolbarItem(placement: .confirmationAction) { Button(role: .confirm) {}.disabled(phase.kind != .content) }
            }
        }
    }

    private func list(_ filaments: [Samples.Filament]) -> some View {
        List {
            Picker(selection: $chosen) {
                ForEach(filaments) { filament in
                    Label {
                        Text(context.text(filament.name))
                        Text(context.text("\(filament.material) · \(context.temperature(Double(filament.nozzle)))"))
                    } icon: {
                        Image(systemName: "circle.fill").foregroundStyle(filament.color)
                            .overlay { Circle().strokeBorder(.separator) }
                    }
                    .tag(filament.id)
                }
            } label: {
                Text(context.text("Filament"))
            }
            .pickerStyle(.inline)
            .labelsHidden()
        }
    }
}

// MARK: - A live page: the Printer

private struct PrinterPage: View {
    let context: EntryContext
    let kind: ContentPhase.Kind
    let phase: ContentPhase

    var body: some View {
        NavigationStack {
            Group {
                if kind == .offline {
                    // A live page keeps its layout offline and marks the values it can't read in place.
                    ScrollView { page(.sample(.offline), loading: false) }
                } else {
                    ContentStateView(phase) {
                        ScrollView { page(.sample(.printing), loading: false) }
                    } placeholder: {
                        ScrollView { page(.sample(.printing), loading: true) }.scrollDisabled(true)
                    }
                }
            }
            .navigationTitle(context.text(Samples.printers[0].name))
            .navigationSubtitle(context.text(subtitle))
            .background(Backdrop.groupedBackground)
        }
    }

    private var subtitle: String {
        switch kind {
        case .content: "Printing · 42%"
        case .offline: "Not connected"
        case .loading: "Connecting…"
        default: ""
        }
    }

    private func page(_ print: PrintSimulation, loading: Bool) -> some View {
        VStack(spacing: Tokens.Spacing.l) {
            StatusHeroSample(context: context, print: print, style: .ring, onChange: { _ in })
            camera(print, loading: loading)
        }
        .padding(Tokens.Spacing.l)
    }

    /// The printer's camera: printing in while the page loads, then the kit's tile, its last still
    /// and its age, or the tile's offline state.
    @ViewBuilder private func camera(_ print: PrintSimulation, loading: Bool) -> some View {
        if loading {
            PrintingPlaceholder(in: .rect(cornerRadius: Tokens.Radius.xl))
                .aspectRatio(16 / 9, contentMode: .fit)
        } else {
            let state: CameraState = print.state == .offline ? .offline : .snapshots
            CameraTile(name: Text(context.text("Nozzle cam")), source: .thisPrinter, state: state,
                       age: context.glassMediaAge(2)) {
                SampleFeed(subject: .tower, lighting: .warm, refreshInterval: 3, label: context.text("Nozzle cam").uppercased())
            }
        }
    }
}

// MARK: - Loading in place: a printer's files

private struct PrinterFiles: View {
    let context: EntryContext
    let kind: ContentPhase.Kind
    let phase: ContentPhase

    private let files: [(name: String, size: String, minutes: Int)] = [
        ("tower.gcode", "2.4 MB", 118), ("benchy.gcode", "1.1 MB", 52), ("gridfinity-bin.gcode", "3.8 MB", 96),
        ("cable-clip.gcode", "0.2 MB", 11),
    ]

    var body: some View {
        NavigationStack {
            Group {
                if kind == .loading || kind == .content {
                    list
                } else {
                    ContentStateView(phase, placement: .centered) { list }
                }
            }
            .navigationTitle(context.text("Files"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var list: some View {
        List {
            Section {
                LabeledContent(context.text("Printer"), value: context.text(Samples.printers[0].name))
                LabeledContent(context.text("Free space")) {
                    if kind == .loading { ProgressView().controlSize(.small) } else { Text(verbatim: "11.2 GB") }
                }
            }
            Section {
                if kind == .loading {
                    // The group keeps its place with a spinner and a word, then the rows arrive in the same spot.
                    HStack(spacing: Tokens.Spacing.s) {
                        ProgressView()
                        Text(context.text("Loading files…")).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: Tokens.Size.hitTarget)
                } else {
                    ForEach(files, id: \.name) { file in
                        LabeledContent {
                            Text(RowsAndStatusFormat.duration(seconds: file.minutes * 60, context))
                        } label: {
                            Label {
                                Text(verbatim: file.name)
                                Text(verbatim: file.size)
                            } icon: {
                                Image(systemName: "doc.text").foregroundStyle(.tint)
                            }
                        }
                    }
                }
            } header: {
                Text(context.text("On the Printer"))
            }
        }
    }
}

// MARK: - Loading patterns: Apple's defaults, then printing in

/// Each way to show a load, on the same sample rows, with when to use it: Apple's three
/// defaults, then our printing in, which is built on the first.
private struct LoadingPatterns: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot

    /// Cards and snapshots show the print part-way, the same every time.
    private var progress: Double? { isThumbnail || isSnapshot ? 0.6 : nil }

    private let files: [(name: String, size: String)] = [("tower.gcode", "2.4 MB"), ("benchy.gcode", "1.1 MB")]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(files, id: \.name) { fileRow($0).redacted(reason: .placeholder) }
                } header: {
                    Text(context.text("Redacted"))
                } footer: {
                    Text(context.text("Apple's default while rows, a card or a widget load: the content's own shapes, still. The first choice."))
                }
                .accessibilityIdentifier(context.id("redacted"))

                Section {
                    LabeledContent(context.text("Free space")) { ProgressView().controlSize(.small) }
                    HStack(spacing: Tokens.Spacing.s) {
                        ProgressView()
                        Text(context.text("Loading files…")).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: Tokens.Size.hitTarget)
                } header: {
                    Text(context.text("Spinner"))
                } footer: {
                    Text(context.text("One value or one action loading in place, or a load with no shape to keep. With a known amount, ProgressView with its value."))
                }
                .accessibilityIdentifier(context.id("spinner"))

                Section {
                    ContentUnavailableView(context.text("No Files on the Printer"), systemImage: "doc",
                                           description: Text(context.text("G-code you send to this printer shows here.")))
                } header: {
                    Text(context.text("Nothing to Show"))
                } footer: {
                    Text(context.text("When the load ends with nothing, or can't run: say why, with the one action that helps. Never a spinner that doesn't end."))
                }
                .accessibilityIdentifier(context.id("unavailable"))

                Section {
                    ForEach(files, id: \.name) { fileRow($0).printingPlaceholder(isLoading: true, progress: progress) }
                } header: {
                    Text(context.text("Printing In"))
                } footer: {
                    Text(context.text("Our own look for collections and tables, where many items load at once: the redacted shapes print in, layer by layer, under each item's outline, so the wait reads as Thingforge making something. With Reduce Motion it's the redacted placeholder, still."))
                }
                .accessibilityIdentifier(context.id("printing"))
            }
            .navigationTitle(context.text("Loading"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func fileRow(_ file: (name: String, size: String)) -> some View {
        LabeledContent {
            Text(RowsAndStatusFormat.duration(seconds: 52 * 60, context))
        } label: {
            Label {
                Text(verbatim: file.name)
                Text(verbatim: file.size)
            } icon: {
                Image(systemName: "doc.text").foregroundStyle(.tint)
            }
        }
    }
}

// MARK: - Discovery: finding printers

private struct Discovery: View {
    let context: EntryContext
    let kind: ContentPhase.Kind
    let retry: @MainActor () -> Void
    @State private var found = 0
    @State private var searching = true
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion

    private var printers: [Samples.Printer] { Array(Samples.printers.prefix(3)) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    switch kind {
                    case .content:
                        ForEach(printers.prefix(found)) { printer in
                            Label {
                                Text(context.text(printer.name))
                                Text(context.text("\(printer.model) · \(printer.connector)"))
                            } icon: {
                                IconTile(systemImage: printer.systemImage, color: printer.color, size: .small)
                            }
                            .transition(.opacity)
                        }
                        if searching { searchingRow }
                    case .loading:
                        searchingRow
                    case .empty:
                        Text(context.text("No printers answered on this network.")).foregroundStyle(.secondary)
                    case .failed, .offline:
                        Label(context.text("This iPhone isn't on Wi-Fi."), systemImage: "wifi.slash").foregroundStyle(.secondary)
                    case .denied:
                        Label(context.text("Local Network is off for Thingforge."), systemImage: "network.slash").foregroundStyle(.secondary)
                    }
                } header: {
                    Text(context.text("On This Network"))
                } footer: {
                    if kind == .denied {
                        Text(context.text("Turn on Local Network in Settings › Privacy & Security to find printers. Nothing leaves your network."))
                    }
                }
                Section {
                    Button(context.text("Enter an Address…"), systemImage: "keyboard") {}
                    if kind == .failed || kind == .offline || kind == .empty {
                        Button(context.text("Search Again"), systemImage: "arrow.clockwise", action: retry)
                    }
                }
            }
            .animation(motion.resolve(.forge()), value: found)
            .animation(motion.resolve(.forge()), value: kind)
            .navigationTitle(context.text("Add Printer"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .task(id: kind) { await discover() }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: found)
    }

    private var searchingRow: some View {
        HStack(spacing: Tokens.Spacing.s) {
            ProgressView()
            Text(context.text("Looking for printers…")).foregroundStyle(.secondary)
        }
    }

    /// Finds the sample printers one at a time, as Bonjour answers arrive; all at once on cards
    /// and in snapshots.
    private func discover() async {
        guard kind == .content else { return }
        guard !isThumbnail, !isSnapshot else {
            found = printers.count
            searching = false
            return
        }
        found = 0
        searching = true
        for index in printers.indices {
            try? await Task.sleep(for: .seconds(motion.duration(0.9)))
            if Task.isCancelled { return }
            found = index + 1
        }
        try? await Task.sleep(for: .seconds(motion.duration(1.2)))
        searching = false
    }
}
