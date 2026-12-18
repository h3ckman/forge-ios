// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

/// An entry's workbench: the live stage on its backdrop, variants in the horizontal menu,
/// states as tabs, the entry's controls in a side column (a sheet on iPhone), Replay and
/// Controls in the toolbar with Pin, Compare, Share, the backdrop and Try It in its More menu
/// (so the title keeps its room on iPhone, and nothing important overflows beside iPad's
/// floating tab bar), and About below.
struct EntryPage: View {
    let entry: GalleryEntry

    enum Compare: String, CaseIterable, Identifiable {
        case off, theme, appearance
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .off: "Off"
            case .theme: "System beside Thingforge"
            case .appearance: "Light beside Dark"
            }
        }
        var systemImage: String {
            switch self {
            case .off: "square"
            case .theme: "paintpalette"
            case .appearance: "circle.lefthalf.filled"
            }
        }
    }

    @Environment(GalleryLibrary.self) private var library
    @Environment(\.sampleLanguage) private var sample
    @Environment(\.sampleConditions) private var conditions
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(TryItPreference.self) private var tryIt: TryItPreference?
    @State private var variant: String
    @State private var state: EntryState
    @State private var values = ControlValues()
    @State private var sizing = StageSizing()
    @State private var backdrop: BackdropKind
    @State private var compare = Compare.off
    @State private var replay = 0
    @State private var showsControls = false
    @State private var showsFullScreen = false
    /// Whether Try It grows out of the stage; an entry opened directly slides up.
    @State private var fullScreenZooms = true
    @State private var openedDirectly = false
    @Namespace private var zoom
    private let toolbarTip = EntryToolbarTip()
    @State private var capture = StageCapture()

    private let opensTryIt: Bool

    /// The page for `entry`, on its default variant, state, backdrop and control values unless
    /// `opening` names others (launch flags, `GalleryLaunch`).
    init(entry: GalleryEntry, opening: EntryOpening = EntryOpening()) {
        self.entry = entry
        let variant = opening.variant.map(entry.variant) ?? entry.defaultVariant
        _variant = State(initialValue: variant.id)
        let shown = entry.states(for: variant)
        _state = State(initialValue: opening.state.flatMap { shown.contains($0) ? $0 : nil } ?? shown[0])
        _backdrop = State(initialValue: opening.backdrop ?? entry.backdrop)
        _values = State(initialValue: opening.values(for: entry.controls))
        opensTryIt = opening.tryIt && entry.stage.isScreen
    }

    /// The states the chosen variant shows (`GalleryEntry.states(for:)`).
    private var shownStates: [EntryState] { entry.states(for: entry.variant(variant)) }

    private var context: EntryContext {
        EntryContext(entry: entry.id, variant: variant, state: state, controls: entry.controls, values: values, sample: sample,
                     conditions: conditions)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    StageView(entry: entry, context: context, sizing: sizing, backdrop: backdrop, compare: compare,
                              replay: replay, capture: capture, zoom: zoom) {
                        openFullScreen(zooms: tryIt?.zooms ?? true)
                    }
                    .padding(.horizontal, StageView.isEdgeToEdge(entry.stage, in: sizeClass) ? 0 : nil)
                    if let note = entry.variant(variant).note {
                        Label { Text(note) } icon: { Image(systemName: "info.circle") }
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal)
                            .accessibilityIdentifier(GalleryID.variantNote(entry.id))
                    }
                }
                if entry.variants.count > 1 {
                    HorizontalMenu(selection: $variant) {
                        ForEach(entry.variants) { variant in
                            Group {
                                if let platform = variant.onlyPlatform {
                                    Label { Text(variant.name) } icon: { Image(systemName: platform == .iPad ? "ipad" : "iphone") }
                                } else {
                                    Text(variant.name)
                                }
                            }
                            .tag(variant.id)
                            .accessibilityIdentifier(GalleryID.variant(entry.id, variant.id))
                        }
                    }
                }
                if shownStates.count > 1 {
                    Picker("State", selection: $state) {
                        ForEach(shownStates) { state in
                            Text(state.name).tag(state).accessibilityIdentifier(GalleryID.state(entry.id, state))
                        }
                    }
                    .tabsPickerStyle()
                    .padding(.horizontal)
                }
                AboutEntry(entry: entry)
                    .padding(.horizontal)
            }
            .padding(.vertical)
            .toolbarTip(toolbarTip)
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(Text(entry.name))
        .pageControls(entry.name) {
            Picker("Backdrop", selection: $backdrop) {
                ForEach(BackdropKind.allCases) { Text($0.name).tag($0) }
            }
            if !entry.stage.isScreen {
                Picker("Control size", selection: $sizing.size) {
                    ForEach(StageSizing.Size.allCases) { Text($0.name).tag($0) }
                }
                Button("Stress", systemImage: "bolt") { sizing = .stress }
                Button("Reset Size", systemImage: "arrow.counterclockwise") { sizing = StageSizing() }
                    .disabled(sizing.isDesigned)
            }
        }
        .navigationSubtitle(Text(entry.group.name))
        // A variant that narrows the states keeps the one shown if it has it, else its first.
        .onChange(of: variant) { if !shownStates.contains(state) { state = shownStates[0] } }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .adaptivePanel(isPresented: $showsControls, title: Text("Controls")) {
            ControlsPanel(entry: entry, values: $values, sizing: $sizing, backdrop: $backdrop)
        }
        // A sheet at full height rather than a full-screen cover: it closes with a swipe or its
        // grabber, so no button of ours floats over the entry's own bars.
        .sheet(isPresented: $showsFullScreen) {
            if fullScreenZooms {
                FullScreenStage(entry: entry, context: context) { showsFullScreen = false }
                    .zoomTransition(from: entry.id, in: zoom)
            } else {
                FullScreenStage(entry: entry, context: context) { showsFullScreen = false }
            }
        }
        .onAppear {
            showsControls = sizeClass == .regular && !entry.controls.isEmpty
            // Open directly, or Try It from a launch flag: a whole-screen entry runs live at once, once.
            if tryIt?.style == .openDirectly || opensTryIt, entry.stage.isScreen, !openedDirectly {
                openedDirectly = true
                showsControls = false
                openFullScreen(zooms: false)
            }
        }
    }

    private func openFullScreen(zooms: Bool) {
        fullScreenZooms = zooms
        showsFullScreen = true
    }

    private var pinButton: some View {
        Button {
            library.togglePin(entry.id)
            toolbarTip.invalidate(reason: .actionPerformed)
        } label: {
            Label(library.isPinned(entry.id) ? "Unpin" : "Pin", systemImage: library.isPinned(entry.id) ? "pin.fill" : "pin")
        }
        .sensoryFeedback(.selection, trigger: library.isPinned(entry.id))
        .accessibilityIdentifier("entry.pin")
    }

    private var compareMenu: some View {
        Menu {
            Section("Compare Side by Side") {
                Picker(selection: $compare) {
                    ForEach(Compare.allCases) { compare in
                        Label { Text(compare.name) } icon: { Image(systemName: compare.systemImage) }.tag(compare)
                    }
                } label: {
                    Text("Compare Side by Side")
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
        } label: {
            Label("Compare", systemImage: compare == .off ? "square.and.line.vertical.and.square"
                                                          : "square.fill.and.line.vertical.and.square")
        }
        .accessibilityIdentifier("entry.compare")
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                replay += 1
            } label: {
                Label("Replay", systemImage: "play.circle")
            }
            .accessibilityIdentifier("entry.replay")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button {
                showsControls.toggle()
                toolbarTip.invalidate(reason: .actionPerformed)
            } label: {
                Label("Controls", systemImage: "slider.horizontal.3")
            }
            .accessibilityIdentifier("entry.controls")
        }
        ToolbarItemGroup(placement: .secondaryAction) {
            pinButton
            compareMenu
            if let image = capture.image {
                ShareLink(item: Image(uiImage: image),
                          preview: SharePreview(Text(entry.name), image: Image(uiImage: image))) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("entry.share")
            }
            Picker(selection: $backdrop) {
                ForEach(BackdropKind.allCases) { kind in
                    Label { Text(kind.name) } icon: { Image(systemName: kind.systemImage) }.tag(kind)
                }
            } label: {
                Label("Backdrop", systemImage: "photo.on.rectangle")
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("entry.backdrop")
            if entry.stage.isScreen {
                Button {
                    openFullScreen(zooms: tryIt?.zooms ?? true)
                } label: {
                    Label("Try It", systemImage: "play.rectangle")
                }
                .accessibilityIdentifier("entry.fullScreen")
            }
        }
    }
}

/// Once, on the first entry page: what the toolbar's buttons do.
struct EntryToolbarTip: Tip {
    var title: Text { Text("The entry's toolbar") }
    var message: Text? {
        Text("Replay draws it again. Controls opens its knobs. Pin, Compare and Share are under More.")
    }
    var image: Image? { Image(systemName: "hand.point.up.left") }
    var rules: [Rule] { #Rule(GalleryTips.$hiddenAtLaunch) { !$0 } }
}

/// The entry live at full height in a sheet, at real size; a swipe, the grabber or Escape closes it.
private struct FullScreenStage: View {
    let entry: GalleryEntry
    let context: EntryContext
    let close: () -> Void
    @Environment(GallerySettings.self) private var settings

    var body: some View {
        entry.view(context)
            .withoutGalleryAccessory()
            // A presentation isn't inside the root's filter, so it takes Color vision itself, as Tune does.
            .colorVision(settings.colorVision)
            .environment(\.presentsOnAppear, true)
            .presentationDetents([.large])
            .presentationSizing(.page)
            .presentationDragIndicator(.visible)
            .accessibilityAction(.escape, close)
    }
}
