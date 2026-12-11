// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

/// The app's guides: its content, the signals its rules read, and the Show tips switch.
/// One per app, in the environment (`\.appGuides`). The app donates events and sets facts as
/// things happen; tips whose rules hold become eligible, and TipKit decides when to show
/// them (frequency, once only, dismissal). Rules are evaluated here, on the device (D-24).
@Observable @MainActor
public final class AppGuides {
    public let content: GuideContent
    public private(set) var signals: GuideSignals
    /// Settings › Show tips. Off hides every tip; walkthroughs and help stay available.
    public var showsTips: Bool {
        didSet {
            defaults.set(showsTips, forKey: Self.showsTipsKey)
            refresh()
        }
    }
    /// Performs an app action named by guides content (a tip button, a walkthrough's
    /// "Do it for me" or choice) and says whether it worked. The app sets it; unknown names
    /// fail. `perform(_:)` handles the guides' own actions first.
    public var performAction: @MainActor (String) async -> Bool = { _ in false }
    /// The app's screen for a walkthrough choice's `opens` (a printer form, a folder picker),
    /// shown inside the walkthrough. The screen calls `done(true)` once the choice is
    /// complete, `done(false)` to go back without it.
    public var destination: @MainActor (_ name: String, _ done: @escaping @MainActor (Bool) -> Void) -> AnyView? = { _, _ in nil }

    private let defaults: UserDefaults
    private static let signalsKey = "forge.appGuides.signals"
    private static let showsTipsKey = "forge.appGuides.showsTips"

    public init(content: GuideContent, defaults: UserDefaults = .standard) {
        self.content = content
        self.defaults = defaults
        signals = defaults.data(forKey: Self.signalsKey)
            .flatMap { try? JSONDecoder().decode(GuideSignals.self, from: $0) } ?? GuideSignals()
        showsTips = defaults.object(forKey: Self.showsTipsKey) as? Bool ?? true
        refresh()
    }

    /// Sets TipKit up once, at launch: tips are stored on the device and shown as soon as
    /// their rules hold; each tip's own options limit how often.
    public static func configureTips() {
        guard !configured else { return }
        configured = true
        try? Tips.configure([.displayFrequency(.immediate), .datastoreLocation(.applicationDefault)])
    }
    private static var configured = false

    // MARK: Signals

    /// Records that something happened ("slice.finished").
    public func donate(_ event: String) {
        signals.donate(event)
        save()
    }

    /// Records what the app knows ("printer.configured" is true).
    public func set(_ fact: String, to value: GuideValue) {
        guard signals.facts[fact] != value else { return }
        signals.facts[fact] = value
        save()
    }

    public func set(_ fact: String, to value: Bool) { set(fact, to: .bool(value)) }

    public func fact(_ name: String) -> GuideValue? { signals.facts[name] }

    /// Whether a rule holds now.
    public func holds(_ rule: GuideRule?) -> Bool { signals.satisfies(rule) }

    // MARK: Spotlights

    /// Spotlighted tips closed or used in this run; TipKit remembers them across runs.
    public private(set) var endedSpotlights: Set<String> = []

    /// Takes a spotlighted tip off the screen at once, before TipKit's own update arrives.
    public func spotlightEnded(_ id: String) { endedSpotlights.insert(id) }

    // MARK: Actions

    /// The guides' own actions, the same in every app: `guides.showTips`, `guides.hideTips`.
    public static let showTipsAction = "guides.showTips"
    public static let hideTipsAction = "guides.hideTips"

    /// Performs an action named by content: the guides' own, else the app's.
    public func perform(_ action: String) async -> Bool {
        switch action {
        case Self.showTipsAction: showsTips = true; return true
        case Self.hideTipsAction: showsTips = false; return true
        default: return await performAction(action)
        }
    }

    // MARK: Content

    /// The ids of tips whose rules hold now, whether or not tips are switched on.
    public var eligibleTips: [String] {
        content.entries.values.filter { $0.kind == .tip && signals.satisfies($0.when) }.map(\.id).sorted()
    }

    /// A tip for TipKit, if the content has it.
    public func tip(_ id: String) -> GuideTip? {
        content.entries[id].flatMap { $0.kind == .tip ? GuideTip($0) : nil }
    }

    public func walkthrough(_ id: String) -> GuideEntry? {
        content.entries[id].flatMap { $0.kind == .walkthrough ? $0 : nil }
    }

    public func helpPage(_ id: String) -> HelpPage? { content.helpPages[id] }

    /// Closes a tip for good because the person did what it describes (orbited the plate,
    /// opened the preview): a tip that has been acted on never comes back.
    public func acted(on id: String) {
        tip(id)?.invalidate(reason: .actionPerformed)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(signals) { defaults.set(data, forKey: Self.signalsKey) }
        refresh()
    }

    private func refresh() {
        var eligible = GuideTip.eligible
        eligible.wrappedValue = showsTips ? eligibleTips : []
    }
}

public extension EnvironmentValues {
    /// The app's guides; nil where none was set (previews of single components).
    @Entry var appGuides: AppGuides? = nil
}

public extension View {
    /// Forge's look for TipKit's tips: compact rows on the surface color, the card radius,
    /// accent symbols and buttons. Apply once at the root.
    func forgeTipStyle() -> some View {
        tipViewStyle(CompactTipViewStyle())
            .tipBackground(Tokens.Color.surface)
            .tipCornerRadius(Tokens.Radius.l)
            .tipImageStyle(Tokens.Color.accent)
    }
}
