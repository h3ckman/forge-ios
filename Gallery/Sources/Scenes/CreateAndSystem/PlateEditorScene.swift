// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension CreateAndSystemScenes {
    static let plateEditor = GalleryEntry(
        id: "scene.plate-editor", name: "Plate Editor",
        summary: "The plate full screen: a glass tool palette, handles on the part, undo and redo in the bottom strip, and the inspector.",
        group: .glassAndOverlays, layer: .scene, status: .needsReview,
        rules: [7, 3, 15, 23, 33, 38, 39, 43],
        builtFrom: ["Canvas Editor", "Floating Glass Controls", "BuildPlate", "TransformHandles", "GlassToolPalette", "GlassButtonGroup",
                    "NumberEntry", "TabView", ".fullScreenCover(isPresented:)", ".zoomSource(id:in:)", ".zoomTransition(from:in:)",
                    "Button(role: .close)", "ToolbarItemGroup(placement: .bottomBar)",
                    "ToolbarSpacer", ".buttonStyle(.glassProminent)", ".inspector(isPresented:)", ".presentationDetents",
                    ".presentationBackgroundInteraction"],
        usedIn: ["Create: the plate"],
        whenToUse: "To try the plate as an editor: it opens from Create as a full-screen cover that zooms out of its row, its bottom strip where the tab bar was, and closes with an X; the tools float in glass; drag the part's handles, then undo and redo; numbers in the inspector follow the handles and move them.",
        whenNotToUse: "Not a page to read (a model's page floats its controls with no bar), and never a second sheet over the inspector's sheet (rule 15).",
        motion: "The editor zooms out of its row over the tab bar, and the X shrinks it back; the palette's prominent glass flows to the chosen tool; the inspector slides in on iPad and rises as a sheet on iPhone. With Reduce Motion they're the system's (the zoom becomes a cross-fade), and our own changes land at once.",
        snippet: """
        .fullScreenCover(isPresented: $editsPlate) {
            NavigationStack { PlateEditor() }.zoomTransition(from: "plate", in: zoom)
        }

        ZStack {
            BuildPlate(parts: parts, selection: selection)
            TransformHandles(part: $parts[selected], tools: tools) { part, tool in readout(part, tool) }
        }
        .overlay(alignment: .leading) { GlassToolPalette(selection: $tool, dock: $dock) { toolLabels } }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
            ToolbarItemGroup(placement: .bottomBar) { undoButton; redoButton }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) { Button("Slice", systemImage: "square.stack.3d.down.right") {}.buttonStyle(.glassProminent) }
        }
        .inspector(isPresented: $showsInspector) { PartInspector(part: $parts[selected]) }
        """,
        stage: .screen, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        PlateEditorScene(context: context)
    }
}

/// Thingforge's shell on Create, with the plate open: the editor covers the tab bar, zooming out of
/// its row, and its X shrinks it back to Create.
private struct PlateEditorScene: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @State private var tab = "create"
    @State private var editsPlate = false
    @Namespace private var zoom

    var body: some View {
        TabView(selection: $tab) {
            Tab(context.text("Discover"), systemImage: "sparkles", value: "discover") { placeholder("Discover", "sparkles") }
            Tab(context.text("Create"), systemImage: "plus.square.on.square", value: "create") {
                NavigationStack {
                    // A cover can't open in a thumbnail, so the card shows the editor in place.
                    if isThumbnail { ScenePlateEditor(context: context) } else { createPage }
                }
            }
            Tab(context.text("Library"), systemImage: "books.vertical", value: "library") { placeholder("Library", "books.vertical") }
            Tab(context.text("Printer"), systemImage: "printer", value: "printer") { placeholder("Printer", "printer") }
        }
        .tabViewStyle(.sidebarAdaptable)
        .fullScreenCover(isPresented: $editsPlate) {
            NavigationStack { ScenePlateEditor(context: context) }
                .zoomTransition(from: "plate", in: zoom)
        }
        .onAppear { if presentsOnAppear { editsPlate = true } }
    }

    private func placeholder(_ title: String, _ systemImage: String) -> some View {
        NavigationStack {
            ContentUnavailableView(context.text(title), systemImage: systemImage,
                                   description: Text(context.text("Go back to Create to open the plate.")))
                .navigationTitle(Text(context.text(title)))
        }
    }

    private var createPage: some View {
        List {
            Section(context.text("Plates")) {
                Button { editsPlate = true } label: {
                    Label {
                        Text(context.text("Plate 1")).foregroundStyle(.primary)
                        Text(context.text("Calibration cube and temperature tower")).foregroundStyle(.secondary)
                    } icon: {
                        IconTile(systemImage: "square.on.square.dashed", color: .orange, size: .small)
                    }
                }
                .zoomSource(id: "plate", in: zoom)
                .accessibilityIdentifier(context.id("open-plate"))
            }
        }
        .navigationTitle(Text(context.text("Create")))
    }
}

// MARK: - The editor

/// The plate as an editor: present it as a full-screen cover in its own stack, zooming out of what
/// opened it (rule 7). Its X dismisses the cover.
struct ScenePlateEditor: View {
    let context: EntryContext
    private let title: String
    /// The name each part goes by, by its id.
    private let names: [String: String]
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.dismiss) private var dismiss
    @State private var parts: [PlatePart]
    @State private var selection: String?
    @State private var tool = "move"
    @State private var dock = HorizontalEdge.leading
    @State private var zoom = 1.0
    @State private var showsInspector = false
    @State private var history = PlateHistory()

    /// A plate of `parts`, the first selected; by default the calibration cube and the
    /// temperature tower.
    init(context: EntryContext, title: String = "Plate 1", parts: [PlatePart] = PlatePart.samples,
         names: [String: String] = ["cube": "Calibration cube", "tower": "Temperature tower"]) {
        self.context = context
        self.title = title
        self.names = names
        _parts = State(initialValue: parts)
        _selection = State(initialValue: parts.first?.id)
    }

    private var selected: Int? { parts.firstIndex { $0.id == selection } }

    private var handleTools: Set<TransformTool> {
        switch tool {
        case "move": [.move]
        case "rotate": [.rotate]
        case "scale": [.scale]
        case "select": Set(TransformTool.allCases)
        default: []
        }
    }

    var body: some View {
        canvas
            .overlay(alignment: dock == .leading ? .leading : .trailing) {
                GlassToolPalette(selection: $tool, dock: $dock) { context.glassMediaPlateToolLabels() }
                    .padding(Tokens.Spacing.m)
            }
            .overlay(alignment: dock == .leading ? .topTrailing : .topLeading) {
                viewControls.padding(Tokens.Spacing.m)
            }
            .paced(.forge(duration: Tokens.Motion.Duration.slow), value: dock)
            .navigationTitle(Text(context.text(title)))
            .navigationSubtitle(Text(context.text("\(parts.count) parts · fits Ender 3 Pro")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .inspector(isPresented: $showsInspector) { inspector }
            .onChange(of: parts) { old, _ in history.changed(from: old) }
            .onAppear {
                // A regular width has room for the inspector beside the plate; a compact one
                // keeps the plate whole until the inspector is asked for.
                if sizeClass == .regular, !isThumbnail { showsInspector = true }
            }
            .accessibilityIdentifier(context.id("editor"))
    }

    // MARK: Canvas

    private var canvas: some View {
        GeometryReader { proxy in
            ZStack {
                BuildPlate(parts: parts, selection: selection)
                if let selected, !handleTools.isEmpty {
                    TransformHandles(part: $parts[selected], tools: handleTools) { part, tool in readout(part, tool) }
                }
            }
            .scaleEffect(zoom)
            .contentShape(.rect)
            .onTapGesture { location in select(at: location, in: proxy.size) }
        }
        .paced(.forge(), value: zoom)
        // Under the bars, but beside the inspector rather than under it.
        .ignoresSafeArea(edges: .vertical)
        .accessibilityElement(children: .contain)
        .accessibilityActions {
            ForEach(parts) { part in
                Button { selection = part.id } label: { Text(context.text("Select \(name(of: part))")) }
            }
        }
    }

    /// The part under a tap, by its footprint on the plate; a tap on the empty plate deselects.
    private func select(at location: CGPoint, in size: CGSize) {
        let projection = PlateProjection(size: size)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let point = CGPoint(x: center.x + (location.x - center.x) / zoom, y: center.y + (location.y - center.y) / zoom)
        let millimeters = projection.millimeters(at: point)
        let hit = parts.min { distance($0.center, millimeters) < distance($1.center, millimeters) }
        if let hit, distance(hit.center, millimeters) < reach(of: hit) {
            selection = hit.id
        } else {
            selection = nil
        }
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> Double { hypot(a.x - b.x, a.y - b.y) }

    /// How far from its center a tap still lands on a part: half its footprint's diagonal, and
    /// its height, which stands up from the plate on the screen.
    private func reach(of part: PlatePart) -> Double {
        let corners = part.footprint
        let diagonal = corners.count > 2 ? distance(corners[0], corners[2]) : 0
        return max(diagonal / 2, part.height / 2) + Tokens.Spacing.s
    }

    private func name(of part: PlatePart) -> String {
        context.text(names[part.id] ?? part.id)
    }

    private func readout(_ part: PlatePart, _ tool: TransformTool) -> Text {
        switch tool {
        case .move: Text(verbatim: "X \(context.length(part.center.x, fractionDigits: 0)) · Y \(context.length(part.center.y, fractionDigits: 0))")
        case .rotate: Text(Measurement(value: part.rotation, unit: UnitAngle.degrees), format: .measurement(width: .narrow))
        case .scale: Text(part.scale, format: .percent.precision(.fractionLength(0)))
        }
    }

    private var viewControls: some View {
        GlassButtonGroup(axis: .vertical) {
            Button { zoom = 1 } label: { Label(context.text("Fit the Plate"), systemImage: "viewfinder") }
                .disabled(zoom == 1)
            Button { zoom = min(2, zoom + 0.25) } label: { Label(context.text("Zoom In"), systemImage: "plus.magnifyingglass") }
                .disabled(zoom >= 2)
            Button { zoom = max(0.75, zoom - 0.25) } label: { Label(context.text("Zoom Out"), systemImage: "minus.magnifyingglass") }
                .disabled(zoom <= 0.75)
        }
    }

    // MARK: The bottom strip

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(role: .close) { dismiss() }
                .accessibilityIdentifier(context.id("close"))
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { showsInspector.toggle() } label: { Label(context.text("Inspector"), systemImage: "sidebar.trailing") }
                .accessibilityIdentifier(context.id("inspector"))
        }
        ToolbarItemGroup(placement: .bottomBar) {
            Button { undo() } label: { Label(context.text("Undo"), systemImage: "arrow.uturn.backward") }
                .disabled(!history.canUndo)
                .accessibilityIdentifier(context.id("undo"))
            Button { redo() } label: { Label(context.text("Redo"), systemImage: "arrow.uturn.forward") }
                .disabled(!history.canRedo)
                .accessibilityIdentifier(context.id("redo"))
        }
        ToolbarSpacer(.flexible, placement: .bottomBar)
        // The tool's own options, in one item that changes with the tool.
        ToolbarItem(placement: .bottomBar) {
            HStack(spacing: Tokens.Spacing.m) {
                ForEach(context.glassMediaToolOptions(tool), id: \.id) { option in
                    Button { apply(option.id) } label: { Label(option.title, systemImage: option.systemImage) }
                        .labelStyle(.iconOnly)
                        .disabled(selected == nil && option.id != "all")
                }
            }
            .id(tool)
        }
        ToolbarSpacer(.flexible, placement: .bottomBar)
        ToolbarItem(placement: .bottomBar) {
            Button {} label: { Label(context.text("Slice"), systemImage: "square.stack.3d.down.right") }
                .buttonStyle(.glassProminent)
        }
    }

    private func apply(_ option: String) {
        guard option != "all" else {
            selection = parts.first?.id
            return
        }
        guard let selected else { return }
        switch option {
        case "center": parts[selected].center = CGPoint(x: 110, y: 110)
        case "flat": parts[selected].rotation = 0
        case "quarter": parts[selected].rotation = (parts[selected].rotation + 90).truncatingRemainder(dividingBy: 360)
        case "fit": parts[selected].scale = min(2, parts[selected].scale * 1.25)
        case "reset": parts[selected].scale = 1
        default: break
        }
    }

    private func undo() {
        if let previous = history.undo(current: parts) { replay(previous) }
    }

    private func redo() {
        if let next = history.redo(current: parts) { replay(next) }
    }

    /// Puts back a step from the history. A step equal to the plate as it is changes nothing,
    /// so no change arrives to end the replay; the history is told directly.
    private func replay(_ step: [PlatePart]) {
        if step == parts { history.replayed() } else { parts = step }
    }

    // MARK: Inspector

    // No navigation stack of its own: one inside an inspector takes over the editor's stack.
    private var inspector: some View {
        Group {
            if let selected {
                PartInspector(context: context, name: name(of: parts[selected]), part: $parts[selected])
            } else {
                ContentUnavailableView(context.text("Nothing Selected"), systemImage: "cursorarrow.rays",
                                       description: Text(context.text("Tap a part on the plate to change it here.")))
            }
        }
        .inspectorColumnWidth(ideal: Tokens.Size.inspectorWidth)
        .presentationDetents([.medium, .large])
        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
    }
}

/// The selected part in numbers: where it stands, how it's turned and its size, two-way with
/// the handles on the plate.
private struct PartInspector: View {
    let context: EntryContext
    let name: String
    @Binding var part: PlatePart

    private var inches: Bool { context.conditions.length == .inches }
    private var unit: String { inches ? "in" : "mm" }

    var body: some View {
        Form {
            Section {
                NumberEntry(Text(verbatim: "X"), value: length($part.center.x), in: range(0...220), step: step, unit: unit,
                            fractionDigits: inches ? 2 : 0)
                NumberEntry(Text(verbatim: "Y"), value: length($part.center.y), in: range(0...220), step: step, unit: unit,
                            fractionDigits: inches ? 2 : 0)
                NumberEntry(Text(context.text("Angle")), value: $part.rotation, in: 0...345, step: 15, unit: "°")
                NumberEntry(Text(context.text("Scale")), value: percent($part.scale), in: 25...200, step: 5, unit: "%")
            } header: {
                Label {
                    Text(name)
                } icon: {
                    Image(systemName: "circle.fill").foregroundStyle(part.color)
                }
            }
            Section {
                Button(context.text("Lay Flat"), systemImage: "square.bottomhalf.filled") { part.rotation = 0 }
                Button(context.text("Center on Plate"), systemImage: "align.horizontal.center") { part.center = CGPoint(x: 110, y: 110) }
            }
        }
    }

    private var step: Double { inches ? 0.05 : 1 }

    private func length(_ millimeters: Binding<CGFloat>) -> Binding<Double> {
        Binding(get: { inches ? millimeters.wrappedValue / 25.4 : millimeters.wrappedValue },
                set: { millimeters.wrappedValue = inches ? $0 * 25.4 : $0 })
    }

    private func range(_ millimeters: ClosedRange<Double>) -> ClosedRange<Double> {
        inches ? (millimeters.lowerBound / 25.4)...(millimeters.upperBound / 25.4) : millimeters
    }

    private func percent(_ scale: Binding<Double>) -> Binding<Double> {
        Binding(get: { (scale.wrappedValue * 100).rounded() }, set: { scale.wrappedValue = $0 / 100 })
    }
}

/// Undo and redo for the plate: each pause in editing starts a new step, so one drag of a handle
/// undoes as one, however many small moves it made.
private struct PlateHistory {
    private var undos: [[PlatePart]] = []
    private var redos: [[PlatePart]] = []
    private var lastChange = Date.distantPast
    private var replaying = false

    /// How long editing has to pause before the next change is a new step.
    private static let pause: TimeInterval = 0.5

    var canUndo: Bool { !undos.isEmpty }
    var canRedo: Bool { !redos.isEmpty }

    mutating func replayed() { replaying = false }

    mutating func changed(from old: [PlatePart]) {
        if replaying {
            replaying = false
            return
        }
        if Date.now.timeIntervalSince(lastChange) > Self.pause {
            undos.append(old)
            redos.removeAll()
        }
        lastChange = .now
    }

    mutating func undo(current: [PlatePart]) -> [PlatePart]? {
        guard let previous = undos.popLast() else { return nil }
        redos.append(current)
        replaying = true
        return previous
    }

    mutating func redo(current: [PlatePart]) -> [PlatePart]? {
        guard let next = redos.popLast() else { return nil }
        undos.append(current)
        replaying = true
        return next
    }
}
