// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// An entry's workbench: the live stage on its backdrop, variants in the horizontal menu,
/// states as tabs, the entry's controls in an inspector (a sheet on iPhone), Compare, Replay
/// and Share in the toolbar, and About below.
struct EntryPage: View {
    let entry: GalleryEntry

    enum Compare: String, CaseIterable, Identifiable {
        case off, theme, appearance
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .off: "Off"
            case .theme: "System and Thingforge"
            case .appearance: "Light and Dark"
            }
        }
    }

    @Environment(GalleryLibrary.self) private var library
    @Environment(\.sampleLanguage) private var sample
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var variant: String
    @State private var state: EntryState
    @State private var values = ControlValues()
    @State private var sizing = StageSizing()
    @State private var backdrop: BackdropKind
    @State private var compare = Compare.off
    @State private var replay = 0
    @State private var showsControls = false
    @State private var showsFullScreen = false
    @State private var capture = StageCapture()

    init(entry: GalleryEntry) {
        self.entry = entry
        _variant = State(initialValue: entry.defaultVariant.id)
        _state = State(initialValue: entry.defaultState)
        _backdrop = State(initialValue: entry.backdrop)
    }

    private var context: EntryContext {
        EntryContext(entry: entry.id, variant: variant, state: state, controls: entry.controls, values: values, sample: sample)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                StageView(entry: entry, context: context, sizing: sizing, backdrop: $backdrop, compare: compare, replay: replay,
                          capture: capture) {
                    showsFullScreen = true
                }
                    .padding(.horizontal, Tokens.Spacing.l)
                if entry.variants.count > 1 {
                    HorizontalMenu(entry.variants.map { variant in
                        HorizontalMenu.Item(variant.id, title: Text(variant.name),
                                            accessibilityIdentifier: GalleryID.variant(entry.id, variant.id))
                    }, selection: $variant)
                }
                if entry.states.count > 1 {
                    Picker("State", selection: $state) {
                        ForEach(entry.states) { state in
                            Text(state.name).tag(state).accessibilityIdentifier(GalleryID.state(entry.id, state))
                        }
                    }
                    .tabsPickerStyle()
                    .padding(.horizontal, Tokens.Spacing.l)
                }
                AboutEntry(entry: entry)
                    .padding(.horizontal, Tokens.Spacing.l)
            }
            .padding(.vertical, Tokens.Spacing.m)
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(Text(entry.name))
        .navigationSubtitle(Text(entry.group.name))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .adaptivePanel(isPresented: $showsControls) {
            ControlsPanel(entry: entry, values: $values, sizing: $sizing, backdrop: $backdrop) { showsControls = false }
        }
        .fullScreenCover(isPresented: $showsFullScreen) {
            FullScreenStage(entry: entry, context: context) { showsFullScreen = false }
        }
        .onAppear { showsControls = sizeClass == .regular && !entry.controls.isEmpty }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                library.togglePin(entry.id)
            } label: {
                Label(library.isPinned(entry.id) ? "Unpin" : "Pin", systemImage: library.isPinned(entry.id) ? "pin.fill" : "pin")
            }
            .sensoryFeedback(.selection, trigger: library.isPinned(entry.id))
            .accessibilityIdentifier("entry.pin")
            Menu {
                Picker(selection: $compare) {
                    ForEach(Compare.allCases) { Text($0.name).tag($0) }
                } label: {
                    Text("Compare")
                }
                .pickerStyle(.inline)
            } label: {
                Label("Compare", systemImage: compare == .off ? "square.split.2x1" : "square.split.2x1.fill")
            }
            .accessibilityIdentifier("entry.compare")
            Button {
                replay += 1
            } label: {
                Label("Replay", systemImage: "play.circle")
            }
            .accessibilityIdentifier("entry.replay")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItemGroup(placement: .primaryAction) {
            if let image = capture.image {
                ShareLink(item: Image(uiImage: image),
                          preview: SharePreview(Text(entry.name), image: Image(uiImage: image))) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("entry.share")
            }
            if entry.stage.isScreen {
                Button {
                    showsFullScreen = true
                } label: {
                    Label("Full Screen", systemImage: "arrow.up.left.and.arrow.down.right")
                }
                .accessibilityIdentifier("entry.fullScreen")
            }
            Button {
                showsControls.toggle()
            } label: {
                Label("Controls", systemImage: "slider.horizontal.3")
            }
            .accessibilityIdentifier("entry.controls")
        }
    }
}

/// The entry full screen, at real size, with a small floating glass Close button.
private struct FullScreenStage: View {
    let entry: GalleryEntry
    let context: EntryContext
    let close: () -> Void

    var body: some View {
        entry.view(context)
            .environment(\.presentsOnAppear, true)
            .overlay(alignment: .topTrailing) {
                Button(action: close) {
                    Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel(Text("Close"))
                .padding(.trailing, Tokens.Spacing.l)
                .padding(.top, Tokens.Spacing.xs)
            }
    }
}
