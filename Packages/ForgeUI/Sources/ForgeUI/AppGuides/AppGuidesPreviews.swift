// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import SwiftUI
import TipKit

// One sample tip and one sample walkthrough, for previews only: real guides comes from
// forge `design/app-guides/` with the user paths that need it (forge D-49). The same samples
// are forge's `design/app-guides/examples/`.

extension GuideContent {
    static let previewSample = GuideContent(
        entries: [
            GuideEntry(
                id: "sample.holdToStop", kind: .tip,
                title: GuideText(key: "guides.sample.holdToStop.title", default: "Hold to stop the printer"),
                message: GuideText(key: "guides.sample.holdToStop.message",
                                      default: "Press and hold the stop button for a second. It stops at once, so a stray tap never does."),
                symbol: "exclamationmark.octagon",
                when: .all([.fact("printer.canEmergencyStop", is: .bool(true)), .event("printer.opened", atLeast: 2, withinDays: nil)]),
                maxDisplayCount: 1,
                actions: [GuideAction(id: "learnMore", title: GuideText(key: "guides.action.learnMore", default: "Learn more"),
                                         help: "sample-emergency-stop")],
                help: "sample-emergency-stop"),
            GuideEntry(
                id: "sample.checkPrinter", kind: .walkthrough,
                title: GuideText(key: "guides.sample.checkPrinter.title", default: "Check your printer"),
                steps: [
                    WalkthroughStep(id: "connect",
                                  title: GuideText(key: "guides.sample.checkPrinter.connect.title", default: "Connect"),
                                  message: GuideText(key: "guides.sample.checkPrinter.connect.message",
                                                        default: "Forge talks to your printer over the network."),
                                  check: "printer.connected"),
                    WalkthroughStep(id: "discovery",
                                  title: GuideText(key: "guides.sample.checkPrinter.discovery.title",
                                                      default: "Let apps find the printer"),
                                  message: GuideText(key: "guides.sample.checkPrinter.discovery.message",
                                                        default: "Turning on discovery lets Forge find the printer by itself next time."),
                                  doIt: "printer.enableDiscovery", help: "sample-discovery"),
                    WalkthroughStep(id: "camera",
                                  title: GuideText(key: "guides.sample.checkPrinter.camera.title", default: "Add a camera"),
                                  message: GuideText(key: "guides.sample.checkPrinter.camera.message",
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

    /// A guides store for previews, with its own defaults and every tip eligible.
    @MainActor static func previewGuides(connected: Bool = true) -> AppGuides {
        AppGuides.configureTips()
        Tips.showAllTipsForTesting()
        let defaults = UserDefaults(suiteName: "forge.appGuides.preview")!
        defaults.removePersistentDomain(forName: "forge.appGuides.preview")
        let guides = AppGuides(content: previewSample, defaults: defaults)
        guides.set("printer.canEmergencyStop", to: true)
        guides.set("printer.connected", to: connected)
        guides.donate("printer.opened")
        guides.donate("printer.opened")
        guides.performAction = { _ in
            try? await Task.sleep(for: .seconds(1))
            return true
        }
        return guides
    }
}

private struct TipGallery: View {
    var body: some View {
        PreviewGallery {
            PreviewCell(title: "Inline tip") { GuideTipView("sample.holdToStop") }
            PreviewCell(title: "Popover tip") {
                Image(systemName: "exclamationmark.octagon.fill").font(.title)
                    .foregroundStyle(Tokens.Color.Status.critical)
                    .guidePopoverTip("sample.holdToStop")
            }
        }
        .environment(\.appGuides, GuideContent.previewGuides())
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

private struct WalkthroughPreview: View {
    var body: some View {
        let guides = GuideContent.previewGuides()
        WalkthroughSheet(guides.walkthrough("sample.checkPrinter")!)
            .environment(\.appGuides, guides)
    }
}

#Preview("Walkthrough · compact", traits: .fixedLayout(width: 393, height: 852)) { WalkthroughPreview() }
#Preview("Walkthrough · compact height", traits: .fixedLayout(width: 852, height: 393)) { WalkthroughPreview() }
#Preview("Walkthrough · medium", traits: .fixedLayout(width: 744, height: 1133)) { WalkthroughPreview() }
#Preview("Walkthrough · expanded", traits: .fixedLayout(width: 1180, height: 820)) { WalkthroughPreview() }
#Preview("Walkthrough · large", traits: .fixedLayout(width: 1366, height: 1024)) { WalkthroughPreview() }
#Preview("Walkthrough · large text", traits: .fixedLayout(width: 393, height: 852)) {
    WalkthroughPreview().environment(\.dynamicTypeSize, .accessibility3)
}

private struct SpotlightPreview: View {
    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            Text("Printer").font(.largeTitle.bold()).frame(maxWidth: .infinity, alignment: .leading)
            Spacer()
            Button("Emergency stop", systemImage: "exclamationmark.octagon.fill") {}
                .buttonStyle(.borderedProminent)
                .tint(Color(Tokens.Color.Status.critical))
                .guideSpotlight("sample.holdToStop")
            Spacer()
        }
        .padding(Tokens.Spacing.l)
        .guideSpotlightHost()
        .environment(\.appGuides, GuideContent.previewGuides())
    }
}

#Preview("Spotlight · compact", traits: .fixedLayout(width: 393, height: 852)) { SpotlightPreview() }
#Preview("Spotlight · compact height", traits: .fixedLayout(width: 852, height: 393)) { SpotlightPreview() }
#Preview("Spotlight · medium", traits: .fixedLayout(width: 744, height: 1133)) { SpotlightPreview() }
#Preview("Spotlight · expanded", traits: .fixedLayout(width: 1180, height: 820)) { SpotlightPreview() }
#Preview("Spotlight · large", traits: .fixedLayout(width: 1366, height: 1024)) { SpotlightPreview() }
#Preview("Spotlight · compact, dark", traits: .fixedLayout(width: 393, height: 852)) {
    SpotlightPreview().preferredColorScheme(.dark)
}
#Preview("Spotlight · expanded, dark", traits: .fixedLayout(width: 1180, height: 820)) {
    SpotlightPreview().preferredColorScheme(.dark)
}
#Preview("Spotlight · Reduce Motion and Transparency", traits: .fixedLayout(width: 393, height: 852)) {
    SpotlightPreview().environment(\.guideReducesMotion, true).environment(\.guideReducesTransparency, true)
}
#Preview("Spotlight · large text", traits: .fixedLayout(width: 393, height: 852)) {
    SpotlightPreview().environment(\.dynamicTypeSize, .accessibility3)
}

private struct HelpPreview: View {
    var body: some View {
        NavigationStack { HelpLibraryView(Array(GuideContent.previewSample.helpPages.values)) }
            .environment(\.appGuides, GuideContent.previewGuides())
    }
}

#Preview("Help · compact", traits: .fixedLayout(width: 393, height: 852)) { HelpPreview() }
#Preview("Help · compact height", traits: .fixedLayout(width: 852, height: 393)) { HelpPreview() }
#Preview("Help · medium", traits: .fixedLayout(width: 744, height: 1133)) { HelpPreview() }
#Preview("Help · expanded", traits: .fixedLayout(width: 1180, height: 820)) { HelpPreview() }
#Preview("Help · large", traits: .fixedLayout(width: 1366, height: 1024)) { HelpPreview() }
#Preview("Help page · large text", traits: .fixedLayout(width: 393, height: 852)) {
    NavigationStack { HelpView(GuideContent.previewSample.helpPages["sample-emergency-stop"]!) }
        .environment(\.dynamicTypeSize, .accessibility3)
}
#endif
