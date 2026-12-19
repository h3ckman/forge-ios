// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// One thing the Gallery shows: a native control, a kit component or pattern, or a scene.
/// Every entry is declared once, in the `Registry`; Browse, Search, the entry page, the snapshot
/// matrix and the accessibility identifiers all come from this declaration (`docs/ui/gallery.md`).
struct GalleryEntry: Identifiable, Sendable {
    /// Stable, lowercase and dotted: `native.tab-bar`, `kit.horizontal-menu`. Tests, pins and
    /// accessibility identifiers use it, so it never changes once an entry ships.
    let id: String
    let name: LocalizedStringResource
    /// One line on when to use it, shown on its card.
    let summary: LocalizedStringResource
    let group: EntryGroup
    let layer: Layer
    var status: Status
    var platforms: Set<Platform>
    /// At least one; the first is the default, shown on the card.
    var variants: [Variant]
    /// At least one; the first is the default.
    var states: [EntryState]
    var controls: [EntryControl]
    /// Rule numbers in `docs/conventions/ui.md`.
    var rules: [Int]
    /// The native parts it's built from, as code: `List`, `.swipeActions`.
    var builtFrom: [String]
    /// The app screens that use it.
    var usedIn: [LocalizedStringResource]
    var whenToUse: LocalizedStringResource
    var whenNotToUse: LocalizedStringResource
    /// How it appears and leaves, and its Reduce Motion version.
    var motion: LocalizedStringResource
    /// The call that uses it, shown with a Copy button.
    var snippet: String
    var stage: StageKind
    var backdrop: BackdropKind
    /// Whether its layout changes at the regular width: a size-class or `workspaceLayout` branch,
    /// a split view, sidebar or inspector, or a presentation that adapts (a sheet that's a form
    /// sheet on iPad, a popover that's a sheet on iPhone). Only then does the snapshot matrix draw
    /// its default look on iPad as well (`docs/ui/gallery.md`, "The matrix").
    var branchesAtRegularWidth: Bool
    /// ISO dates (yyyy-mm-dd).
    var added: String
    var changed: String
    /// Open issue numbers in forge-ios that concern it.
    var openIssues: [Int]
    /// Draws the entry for a variant, state, its controls and the Gallery's environment.
    let view: @MainActor @Sendable (EntryContext) -> AnyView

    init(id: String, name: LocalizedStringResource, summary: LocalizedStringResource,
         group: EntryGroup, layer: Layer, status: Status = .settled,
         platforms: Set<Platform> = [.iPhone, .iPad],
         variants: [Variant] = [.standard], states: [EntryState] = [.full],
         controls: [EntryControl] = [], rules: [Int], builtFrom: [String],
         usedIn: [LocalizedStringResource] = [],
         whenToUse: LocalizedStringResource, whenNotToUse: LocalizedStringResource,
         motion: LocalizedStringResource, snippet: String,
         stage: StageKind = .inline(), backdrop: BackdropKind = .grouped, branchesAtRegularWidth: Bool = false,
         added: String = "2026-12-14", changed: String = "2026-12-14", openIssues: [Int] = [],
         @ViewBuilder view: @escaping @MainActor @Sendable (EntryContext) -> some View) {
        self.id = id
        self.name = name
        self.summary = summary
        self.group = group
        self.layer = layer
        self.status = status
        self.platforms = platforms
        self.variants = variants
        self.states = states
        self.controls = controls
        self.rules = rules
        self.builtFrom = builtFrom
        self.usedIn = usedIn
        self.whenToUse = whenToUse
        self.whenNotToUse = whenNotToUse
        self.motion = motion
        self.snippet = snippet
        self.stage = stage
        self.backdrop = backdrop
        self.branchesAtRegularWidth = branchesAtRegularWidth
        self.added = added
        self.changed = changed
        self.openIssues = openIssues
        self.view = { AnyView(view($0)) }
    }

    var defaultVariant: Variant { variants[0] }
    var defaultState: EntryState { states[0] }

    /// The variant with `id`, or the default.
    func variant(_ id: String) -> Variant { variants.first { $0.id == id } ?? defaultVariant }

    /// The states `variant` shows: its own list where it narrows the entry's, else the entry's.
    /// Every reader (the entry page, the snapshot matrix, the listing) asks here.
    func states(for variant: Variant) -> [EntryState] { variant.states ?? states }

    /// The context for the default variant and state with every control at its default.
    var defaultContext: EntryContext { context(variant: defaultVariant, state: defaultState) }

    func context(variant: Variant, state: EntryState, values: ControlValues = ControlValues(),
                 sample: SampleLanguage = .english, conditions: SampleConditions = SampleConditions()) -> EntryContext {
        EntryContext(entry: id, variant: variant.id, state: state, controls: controls, values: values, sample: sample,
                     conditions: conditions)
    }
}

/// The Gallery's groups, in Browse's order.
enum EntryGroup: String, CaseIterable, Identifiable, Sendable {
    case navigation, listsAndRows, collectionsAndCards, statusAndData, formsAndInput, menusAndPickers,
         presentations, feedbackAndTeaching, glassAndOverlays, mediaAndCapture, glance

    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .navigation: "Navigation"
        case .listsAndRows: "Lists & rows"
        case .collectionsAndCards: "Collections & cards"
        case .statusAndData: "Status & data"
        case .formsAndInput: "Forms & input"
        case .menusAndPickers: "Menus & pickers"
        case .presentations: "Presentations"
        case .feedbackAndTeaching: "Feedback & teaching"
        case .glassAndOverlays: "Glass & overlays"
        case .mediaAndCapture: "Media & capture"
        case .glance: "Glance"
        }
    }

    var systemImage: String {
        switch self {
        case .navigation: "sidebar.squares.left"
        case .listsAndRows: "list.bullet.rectangle"
        case .collectionsAndCards: "square.grid.2x2"
        case .statusAndData: "chart.xyaxis.line"
        case .formsAndInput: "character.cursor.ibeam"
        case .menusAndPickers: "filemenu.and.selection"
        case .presentations: "rectangle.portrait.on.rectangle.portrait"
        case .feedbackAndTeaching: "lightbulb"
        case .glassAndOverlays: "drop"
        case .mediaAndCapture: "camera"
        case .glance: "widget.small"
        }
    }

    /// The full-color tile color for the group (rule 36: color for what a thing is).
    var color: Color {
        switch self {
        case .navigation: .blue
        case .listsAndRows: .indigo
        case .collectionsAndCards: .purple
        case .statusAndData: .green
        case .formsAndInput: .orange
        case .menusAndPickers: .teal
        case .presentations: .cyan
        case .feedbackAndTeaching: .yellow
        case .glassAndOverlays: .mint
        case .mediaAndCapture: .pink
        case .glance: .red
        }
    }
}

/// What an entry is: iOS's own control, a kit component, a kit pattern, or a scene.
enum Layer: String, CaseIterable, Identifiable, Sendable {
    case native, component, pattern, scene
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .native: "Native"
        case .component: "Component"
        case .pattern: "Pattern"
        case .scene: "Scene"
        }
    }

    var systemImage: String {
        switch self {
        case .native: "apple.logo"
        case .component: "square.on.square"
        case .pattern: "square.grid.3x3.square"
        case .scene: "theatermasks"
        }
    }
}

enum Status: String, CaseIterable, Identifiable, Sendable {
    case settled, draft, needsReview
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .settled: "Settled"
        case .draft: "Draft"
        case .needsReview: "Needs review"
        }
    }

    var systemImage: String {
        switch self {
        case .settled: "checkmark.seal"
        case .draft: "pencil.and.scribble"
        case .needsReview: "eye.trianglebadge.exclamationmark"
        }
    }
}

enum Platform: String, CaseIterable, Identifiable, Sendable {
    case iPhone, iPad
    var id: String { rawValue }
    var name: LocalizedStringResource { self == .iPhone ? "iPhone" : "iPad" }
}

/// A named way to use an entry, shown in the horizontal menu under the stage.
struct Variant: Identifiable, Hashable, Sendable {
    let id: String
    let name: LocalizedStringResource
    /// Where the variant means something. One for a single platform is drawn in that
    /// platform's window on either device, and its snapshots use that platform's environment.
    var platforms: Set<Platform>
    /// A line shown under the stage, for what the variant can't show by itself.
    var note: LocalizedStringResource?
    /// Whether the snapshot matrix draws it. Off only for a variant whose first frame UIKit
    /// animates on its own, so no two pictures of it match; say why where it's turned off.
    var snapshotted: Bool
    /// The entry's states this variant shows, in the entry's order, when some mean nothing for
    /// it (a Loading state where nothing loads); nil for all of them. Read through
    /// `GalleryEntry.states(for:)`.
    var states: [EntryState]?

    init(_ id: String, _ name: LocalizedStringResource, platforms: Set<Platform> = [.iPhone, .iPad],
         note: LocalizedStringResource? = nil, snapshotted: Bool = true, states: [EntryState]? = nil) {
        self.id = id
        self.name = name
        self.platforms = platforms
        self.note = note
        self.snapshotted = snapshotted
        self.states = states
    }

    static let standard = Variant("standard", "Standard")

    /// The only platform the variant is for, if it's for one.
    var onlyPlatform: Platform? { platforms.count == 1 ? platforms.first : nil }

    static func == (a: Variant, b: Variant) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// The content states an entry can show, as tabs under the stage.
enum EntryState: String, CaseIterable, Identifiable, Sendable {
    case full, empty, loading, error, disabled
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .full: "Full"
        case .empty: "Empty"
        case .loading: "Loading"
        case .error: "Error"
        case .disabled: "Disabled"
        }
    }
}

/// How much room an entry's stage gives it.
enum StageKind: Sendable, Equatable {
    /// Sits centered on the backdrop at its own size, padded, with at least `minHeight` of stage.
    case inline(minHeight: CGFloat = 220)
    /// Fills the stage edge to edge, unpadded: a `Form` or `List`, which brings its own insets
    /// and rounded sections. The stage runs to the window's edges on iPhone, and the scroll
    /// view's background is hidden, so the sections sit on the stage's grouped backdrop the
    /// way they sit on a settings page.
    case fill(minHeight: CGFloat = 300)
    /// A whole screen: tab bars, navigation, split views, full-page presentations. The stage
    /// shows a picture of it at a phone's proportions and offers Try It, which runs it live in
    /// Try It; snapshots draw it at the window's size.
    case screen

    var isScreen: Bool { self == .screen }

    var isFill: Bool {
        if case .fill = self { return true }
        return false
    }

    /// The least height the stage gives it; a whole screen's stage is sized by the window.
    var minHeight: CGFloat? {
        switch self {
        case .inline(let height), .fill(let height): height
        case .screen: nil
        }
    }

    /// The room around the entry on its stage, card and snapshot.
    var padding: CGFloat {
        switch self {
        case .inline: Tokens.Spacing.xl
        case .fill, .screen: 0
        }
    }
}

extension View {
    /// Draws an entry the way its stage kind shows it: padded when inline; with a form's or
    /// list's own background hidden when it fills the stage, so the backdrop shows around
    /// iOS's rounded sections. The stage, cards and snapshots all use it.
    func onStage(_ kind: StageKind, padding: CGFloat? = nil) -> some View {
        self.padding(padding ?? kind.padding)
            .scrollContentBackground(kind.isFill ? .hidden : .automatic)
    }
}
