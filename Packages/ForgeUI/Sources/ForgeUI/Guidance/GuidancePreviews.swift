// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import SwiftUI
import TipKit

// One sample tip and one sample assistant, for previews only: real guidance comes from
// forge `design/guidance/` with the user paths that need it (forge D-49). The same samples
// are forge's `design/guidance/examples/`.

extension GuidanceContent {
    static let previewSample = GuidanceContent(
        entries: [
            GuidanceEntry(
                id: "sample.holdToStop", kind: .tip,
                title: GuidanceText(key: "guidance.sample.holdToStop.title", default: "Hold to stop the printer"),
                message: GuidanceText(key: "guidance.sample.holdToStop.message",
                                      default: "Press and hold the stop button for a second. It stops at once, so a stray tap never does."),
                symbol: "exclamationmark.octagon",
                when: .all([.fact("printer.canEmergencyStop", is: .bool(true)), .event("printer.opened", atLeast: 2, withinDays: nil)]),
                maxDisplayCount: 1,
                actions: [GuidanceAction(id: "learnMore", title: GuidanceText(key: "guidance.action.learnMore", default: "Learn more"),
                                         help: "sample-emergency-stop")],
                help: "sample-emergency-stop"),
            GuidanceEntry(
                id: "sample.checkPrinter", kind: .assistant,
                title: GuidanceText(key: "guidance.sample.checkPrinter.title", default: "Check your printer"),
                steps: [
                    AssistantStep(id: "connect",
                                  title: GuidanceText(key: "guidance.sample.checkPrinter.connect.title", default: "Connect"),
                                  message: GuidanceText(key: "guidance.sample.checkPrinter.connect.message",
                                                        default: "Forge talks to your printer over the network."),
                                  check: "printer.connected"),
                    AssistantStep(id: "discovery",
                                  title: GuidanceText(key: "guidance.sample.checkPrinter.discovery.title",
                                                      default: "Let apps find the printer"),
                                  message: GuidanceText(key: "guidance.sample.checkPrinter.discovery.message",
                                                        default: "Turning on discovery lets Forge find the printer by itself next time."),
                                  doIt: "printer.enableDiscovery", help: "sample-discovery"),
                    AssistantStep(id: "camera",
                                  title: GuidanceText(key: "guidance.sample.checkPrinter.camera.title", default: "Add a camera"),
                                  message: GuidanceText(key: "guidance.sample.checkPrinter.camera.message",
                                                        default: "A webcam lets you watch prints from anywhere. You can add one later.")),
                ]),
        ],
        helpPages: [
            HelpPage(id: "sample-emergency-stop", markdown: """
                # The emergency stop
                The stop button cuts power to the heaters and motors **at once**. Use it when something is going wrong.

                ## Why hold?
                A tap could happen by accident, so the button acts only after a one-second hold.

                - It appears only on printers that stop immediately.
                - Afterwards the printer needs a restart; see [discovery](forge-help://sample-discovery).
                """),
            HelpPage(id: "sample-discovery", markdown: """
                # Printer discovery
                Printers can announce themselves on your network, so apps find them without an address.

                1. Open the printer's settings.
                2. Turn on discovery.
                3. Restart the printer's software.
                """),
        ])

    /// A guidance store for previews, with its own defaults and every tip eligible.
    @MainActor static func previewGuidance(connected: Bool = true) -> Guidance {
        Guidance.configureTips()
        Tips.showAllTipsForTesting()
        let defaults = UserDefaults(suiteName: "forge.guidance.preview")!
        defaults.removePersistentDomain(forName: "forge.guidance.preview")
        let guidance = Guidance(content: previewSample, defaults: defaults)
        guidance.set("printer.canEmergencyStop", to: true)
        guidance.set("printer.connected", to: connected)
        guidance.donate("printer.opened")
        guidance.donate("printer.opened")
        guidance.performAction = { _ in
            try? await Task.sleep(for: .seconds(1))
            return true
        }
        return guidance
    }
}

private struct TipGallery: View {
    var body: some View {
        PreviewGallery {
            PreviewCell(title: "Inline tip") { GuidanceTipView("sample.holdToStop") }
            PreviewCell(title: "Popover tip") {
                Image(systemName: "exclamationmark.octagon.fill").font(.title)
                    .foregroundStyle(Tokens.Color.Status.critical)
                    .guidancePopoverTip("sample.holdToStop")
            }
        }
        .environment(\.guidance, GuidanceContent.previewGuidance())
        .forgeTipStyle()
    }
}

#Preview("Tip · compact", traits: .fixedLayout(width: 393, height: 852)) { TipGallery() }
#Preview("Tip · compact height", traits: .fixedLayout(width: 852, height: 393)) { TipGallery() }
#Preview("Tip · medium", traits: .fixedLayout(width: 744, height: 1133)) { TipGallery() }
#Preview("Tip · expanded", traits: .fixedLayout(width: 1180, height: 820)) { TipGallery() }
#Preview("Tip · large", traits: .fixedLayout(width: 1366, height: 1024)) { TipGallery() }
#Preview("Tip · large text", traits: .fixedLayout(width: 393, height: 852)) {
    TipGallery().environment(\.dynamicTypeSize, .accessibility3)
}

private struct AssistantPreview: View {
    var body: some View {
        let guidance = GuidanceContent.previewGuidance()
        AssistantSheet(guidance.assistant("sample.checkPrinter")!)
            .environment(\.guidance, guidance)
    }
}

#Preview("Assistant · compact", traits: .fixedLayout(width: 393, height: 852)) { AssistantPreview() }
#Preview("Assistant · compact height", traits: .fixedLayout(width: 852, height: 393)) { AssistantPreview() }
#Preview("Assistant · medium", traits: .fixedLayout(width: 744, height: 1133)) { AssistantPreview() }
#Preview("Assistant · expanded", traits: .fixedLayout(width: 1180, height: 820)) { AssistantPreview() }
#Preview("Assistant · large", traits: .fixedLayout(width: 1366, height: 1024)) { AssistantPreview() }
#Preview("Assistant · large text", traits: .fixedLayout(width: 393, height: 852)) {
    AssistantPreview().environment(\.dynamicTypeSize, .accessibility3)
}

private struct HelpPreview: View {
    var body: some View {
        NavigationStack { HelpLibraryView(Array(GuidanceContent.previewSample.helpPages.values)) }
            .environment(\.guidance, GuidanceContent.previewGuidance())
    }
}

#Preview("Help · compact", traits: .fixedLayout(width: 393, height: 852)) { HelpPreview() }
#Preview("Help · compact height", traits: .fixedLayout(width: 852, height: 393)) { HelpPreview() }
#Preview("Help · medium", traits: .fixedLayout(width: 744, height: 1133)) { HelpPreview() }
#Preview("Help · expanded", traits: .fixedLayout(width: 1180, height: 820)) { HelpPreview() }
#Preview("Help · large", traits: .fixedLayout(width: 1366, height: 1024)) { HelpPreview() }
#Preview("Help page · large text", traits: .fixedLayout(width: 393, height: 852)) {
    NavigationStack { HelpView(GuidanceContent.previewSample.helpPages["sample-emergency-stop"]!) }
        .environment(\.dynamicTypeSize, .accessibility3)
}
#endif
