// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

/// A guides entry as a TipKit tip. Every guides tip shares one TipKit parameter, the
/// list of tips whose rules hold (`AppGuides` keeps it current), so content can add tips
/// without code; TipKit still handles showing each once, dismissal, and frequency.
public struct GuideTip: Tip {
    /// The ids of the tips that may show now. Built with TipKit's non-macro initializer
    /// because the `@Parameter` macro needs a stored static property per tip type.
    static let eligible = Tips.Parameter<[String]>(GuideTip.self, "eligible", [])

    public let entry: GuideEntry

    public init(_ entry: GuideEntry) { self.entry = entry }

    public var id: String { entry.id }
    public var title: Text { Text(entry.title.resolved()) }
    public var message: Text? { entry.message.map { Text($0.resolved()) } }
    public var image: Image? { entry.symbol.map { Image(systemName: $0) } }

    public var actions: [Action] {
        entry.actions.map { action in Action(id: action.id, title: action.title.resolved()) }
    }

    public var rules: [Rule] {
        let id = entry.id
        return [Tips.Rule(Self.eligible) { ids in
            PredicateExpressions.build_contains(ids, PredicateExpressions.build_Arg(id))
        }]
    }

    public var options: [any TipOption] { [Tips.MaxDisplayCount(entry.maxDisplayCount ?? 1)] }
}

/// A guides tip shown inline, in the flow of a screen. Its buttons open help pages and
/// walkthroughs here, or ask the app to act. Shows nothing when the content has no such tip.
public struct GuideTipView: View {
    private let id: String
    private let arrowEdge: Edge?
    private let spacingBelow: CGFloat
    @Environment(\.appGuides) private var guides
    @State private var presented: GuidePresentation?

    /// - `spacingBelow`: space under the tip while it shows, for a tip at the top of a stack
    ///   with no spacing of its own, so a closed tip leaves no gap.
    public init(_ id: String, arrowEdge: Edge? = nil, spacingBelow: CGFloat = 0) {
        self.id = id
        self.arrowEdge = arrowEdge
        self.spacingBelow = spacingBelow
    }

    public var body: some View {
        if let guides, let tip = guides.tip(id) {
            TipView(tip, arrowEdge: arrowEdge) { action in
                presented = GuidePresentation.for(action.id, in: tip, guides: guides)
            }
            .environment(\.tipSpacingBelow, spacingBelow)
            .guidePresentation($presented)
        }
    }
}

extension EnvironmentValues {
    /// Space the tip style leaves under a tip while it shows (`GuideTipView`'s `spacingBelow`).
    @Entry var tipSpacingBelow: CGFloat = 0
}

public extension View {
    /// A guides tip as a popover on this view, with its buttons handled like
    /// `GuideTipView`'s.
    func guidePopoverTip(_ id: String, arrowEdge: Edge? = nil) -> some View {
        modifier(GuidePopoverTip(id: id, arrowEdge: arrowEdge))
    }
}

private struct GuidePopoverTip: ViewModifier {
    let id: String
    let arrowEdge: Edge?
    @Environment(\.appGuides) private var guides
    @State private var presented: GuidePresentation?

    func body(content: Content) -> some View {
        let tip = guides?.tip(id)
        content
            .popoverTip(tip, arrowEdge: arrowEdge) { action in
                if let tip, let guides { presented = GuidePresentation.for(action.id, in: tip, guides: guides) }
            }
            .guidePresentation($presented)
    }
}

/// What a guides button opens.
enum GuidePresentation: Identifiable {
    case help(HelpPage)
    case walkthrough(GuideEntry)

    var id: String {
        switch self {
        case .help(let page): "help." + page.id
        case .walkthrough(let entry): "walkthrough." + entry.id
        }
    }

    /// Handles a tip's button: a help page or a walkthrough to open, or an app action to run
    /// (then nothing opens). The tip is done once someone acts on it.
    @MainActor static func `for`(_ actionID: String, in tip: GuideTip, guides: AppGuides) -> GuidePresentation? {
        guard let action = tip.entry.actions.first(where: { $0.id == actionID }) else { return nil }
        tip.invalidate(reason: .actionPerformed)
        if let topic = action.help, let page = guides.helpPage(topic) { return .help(page) }
        if let id = action.walkthrough, let walkthrough = guides.walkthrough(id) { return .walkthrough(walkthrough) }
        if let name = action.perform { Task { _ = await guides.perform(name) } }
        return nil
    }
}

extension View {
    func guidePresentation(_ presented: Binding<GuidePresentation?>) -> some View {
        sheet(item: presented) { item in
            switch item {
            case .help(let page): NavigationStack { HelpView(page) }
            case .walkthrough(let entry): WalkthroughSheet(entry)
            }
        }
    }
}
