// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

/// A guidance entry as a TipKit tip. Every guidance tip shares one TipKit parameter, the
/// list of tips whose rules hold (`Guidance` keeps it current), so content can add tips
/// without code; TipKit still handles showing each once, dismissal, and frequency.
public struct GuidanceTip: Tip {
    /// The ids of the tips that may show now. Built with TipKit's non-macro initializer
    /// because the `@Parameter` macro needs a stored static property per tip type.
    static let eligible = Tips.Parameter<[String]>(GuidanceTip.self, "eligible", [])

    public let entry: GuidanceEntry

    public init(_ entry: GuidanceEntry) { self.entry = entry }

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

/// A guidance tip shown inline, in the flow of a screen. Its buttons open help pages and
/// assistants here, or ask the app to act. Shows nothing when the content has no such tip.
public struct GuidanceTipView: View {
    private let id: String
    private let arrowEdge: Edge?
    @Environment(\.guidance) private var guidance
    @State private var presented: GuidancePresentation?

    public init(_ id: String, arrowEdge: Edge? = nil) {
        self.id = id
        self.arrowEdge = arrowEdge
    }

    public var body: some View {
        if let guidance, let tip = guidance.tip(id) {
            TipView(tip, arrowEdge: arrowEdge) { action in
                presented = GuidancePresentation.for(action.id, in: tip, guidance: guidance)
            }
            .guidancePresentation($presented)
        }
    }
}

public extension View {
    /// A guidance tip as a popover on this view, with its buttons handled like
    /// `GuidanceTipView`'s.
    func guidancePopoverTip(_ id: String, arrowEdge: Edge? = nil) -> some View {
        modifier(GuidancePopoverTip(id: id, arrowEdge: arrowEdge))
    }
}

private struct GuidancePopoverTip: ViewModifier {
    let id: String
    let arrowEdge: Edge?
    @Environment(\.guidance) private var guidance
    @State private var presented: GuidancePresentation?

    func body(content: Content) -> some View {
        let tip = guidance?.tip(id)
        content
            .popoverTip(tip, arrowEdge: arrowEdge) { action in
                if let tip, let guidance { presented = GuidancePresentation.for(action.id, in: tip, guidance: guidance) }
            }
            .guidancePresentation($presented)
    }
}

/// What a guidance button opens.
enum GuidancePresentation: Identifiable {
    case help(HelpPage)
    case assistant(GuidanceEntry)

    var id: String {
        switch self {
        case .help(let page): "help." + page.id
        case .assistant(let entry): "assistant." + entry.id
        }
    }

    /// Handles a tip's button: a help page or an assistant to open, or an app action to run
    /// (then nothing opens). The tip is done once someone acts on it.
    @MainActor static func `for`(_ actionID: String, in tip: GuidanceTip, guidance: Guidance) -> GuidancePresentation? {
        guard let action = tip.entry.actions.first(where: { $0.id == actionID }) else { return nil }
        tip.invalidate(reason: .actionPerformed)
        if let topic = action.help, let page = guidance.helpPage(topic) { return .help(page) }
        if let id = action.assistant, let assistant = guidance.assistant(id) { return .assistant(assistant) }
        if let name = action.perform { Task { _ = await guidance.performAction(name) } }
        return nil
    }
}

extension View {
    func guidancePresentation(_ presented: Binding<GuidancePresentation?>) -> some View {
        sheet(item: presented) { item in
            switch item {
            case .help(let page): NavigationStack { HelpView(page) }
            case .assistant(let entry): AssistantSheet(entry)
            }
        }
    }
}
