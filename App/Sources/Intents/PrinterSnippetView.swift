// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// What Siri shows under a printer intent's answer, with the overhaul switch on: the printer's
/// status card, or why the intent couldn't act and what helps. Siri draws the platter and speaks
/// the dialog, so the card adds what's seen at a glance, not the dialog's words (HIG: Snippets).
struct PrinterSnippetView: View {
    enum Content {
        case status(PrintStatus)
        case message(title: LocalizedStringResource, message: LocalizedStringResource, systemImage: String)
    }

    let content: Content

    var body: some View {
        Group {
            switch content {
            case .status(let status):
                PrintStatusSnippet(status)
            case .message(let title, let message, let systemImage):
                SnippetMessage(title: Text(title), message: Text(message), systemImage: systemImage)
            }
        }
        // A snippet stays under 400 points (HIG: Snippets); at the accessibility sizes the status
        // card stacks and grows past it, so its text stops at the largest standard size.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

#if DEBUG
private extension PrintStatus {
    static func sample(_ state: PrinterStateBadge.State) -> PrintStatus {
        PrintStatus(printer: Text(verbatim: "Ender 3 Pro"), color: .teal, symbol: "cube.fill", state: state,
                    job: Text(verbatim: "planetary-carrier_0.2mm_PLA"), progress: state == .done ? 1 : 0.42,
                    headline: Text(state == .paused ? "Paused at 63%" : state == .done ? "Finished" : "1 hr, 12 min left"),
                    detail: Text("Layer 57 of 140"), nozzle: Text(verbatim: "215 °C"), bed: Text(verbatim: "60 °C"),
                    nozzleHeat: 1, bedHeat: 1, message: state == .paused ? Text(verbatim: "Filament runout") : nil)
    }
}

private struct PrinterSnippetSamples: View {
    var body: some View {
        ScrollView {
            VStack(spacing: Tokens.Spacing.l) {
                ForEach([PrinterStateBadge.State.printing, .paused, .done], id: \.self) { state in
                    PrinterSnippetView(content: .status(.sample(state)))
                        .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
                }
                PrinterSnippetView(content: .message(title: "Already Paused",
                                                     message: "Ask Siri to resume it when you're ready.",
                                                     systemImage: "pause.circle.fill"))
                    .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
            .padding()
        }
    }
}

#Preview("Compact", traits: .fixedLayout(width: 393, height: 852)) { PrinterSnippetSamples() }
#Preview("Compact height", traits: .fixedLayout(width: 852, height: 393)) { PrinterSnippetSamples() }
#Preview("Medium", traits: .fixedLayout(width: 744, height: 1133)) { PrinterSnippetSamples() }
#Preview("Expanded", traits: .fixedLayout(width: 1180, height: 820)) { PrinterSnippetSamples() }
#Preview("Large", traits: .fixedLayout(width: 1366, height: 1024)) { PrinterSnippetSamples() }
#Preview("Large text", traits: .fixedLayout(width: 393, height: 852)) {
    PrinterSnippetSamples().environment(\.dynamicTypeSize, .accessibility3)
}
#endif
