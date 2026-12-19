// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The first-launch welcome (forge D-49), on the kit's `WelcomeScreen`: the icon printing
/// itself in, what Thingforge is for, three features as full-color tiles, what stays on the
/// device with Learn More (the privacy page, pushed here), and Continue pinned at the bottom.
/// The first time, Try the Demo Printer under Continue turns demo mode on (D-36). Reopened
/// from Settings › Help, its button reads Done.
struct WelcomeScreenView: View {
    var isRevisit = false
    @Environment(\.dismiss) private var dismiss
    @Environment(DemoMode.self) private var demo
    @State private var helpPage: HelpPage?

    /// The device by its own name: iPhone, iPad.
    private var device: String { UIDevice.current.localizedModel }

    var body: some View {
        NavigationStack {
            WelcomeScreen(
                title: Text("Welcome to Thingforge"),
                subtitle: Text("Every tab works on its own: no printer or account needed."),
                features: [
                    .init(id: "discover", title: Text("Discover"),
                          detail: Text("Find models to print, from Thingforge and the sites you like."),
                          systemImage: "sparkles", color: .orange),
                    .init(id: "create", title: Text("Create"),
                          detail: Text("Make a part from a photo, a measurement or a few words."),
                          systemImage: "square.stack.3d.up.fill", color: .teal),
                    .init(id: "print", title: Text("Print"),
                          detail: Text("Slice on this device, then send it to your printer or save the G-code."),
                          systemImage: "printer.fill", color: .blue),
                ],
                note: .init(Text("Your models, prints and printers stay on this \(device). Nothing leaves it unless you share it. [Learn More](forge-help://privacy)"),
                            systemImage: "hand.raised.fill"),
                continueTitle: isRevisit ? Text("Done") : Text("Continue"),
                secondary: tryDemo,
                onContinue: { dismiss() }
            ) {
                PrintedMark(.mark)
                    .accessibilityHidden(true)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $helpPage) { page in
                HelpArticleView(page)
                    .toolbar(.visible, for: .navigationBar)
            }
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == "forge-help", let topic = url.host() else { return .systemAction }
                helpPage = HelpPage(HelpTopic(rawValue: topic))
                return .handled
            })
        }
        .accessibilityIdentifier("welcome")
    }

    /// Only the first time, and only while demo mode is off.
    private var tryDemo: FlowAction? {
        guard !isRevisit, !demo.isOn else { return nil }
        return FlowAction(Text("Try the Demo Printer")) {
            demo.isOn = true
            dismiss()
        }
    }
}

#if DEBUG
#Preview("Welcome · compact") { WelcomeScreenView().environment(DemoMode.shared) }
#Preview("Welcome · expanded") {
    WelcomeScreenView()
        .environment(DemoMode.shared)
        .environment(\.horizontalSizeClass, .regular)
        .environment(\.workspaceLayout, .expanded)
}
#Preview("Welcome · reopened") { WelcomeScreenView(isRevisit: true).environment(DemoMode.shared) }
#Preview("Welcome · AX5") { WelcomeScreenView().environment(DemoMode.shared).dynamicTypeSize(.accessibility5) }
#Preview("Welcome · Reduce Motion") {
    WelcomeScreenView().environment(DemoMode.shared).motionPolicy(reduced: true)
}
#endif
