// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// Before iOS asks: what print notifications are for, and where they come from. A step of its
/// own, as Apple Support's notification pre-prompt is: the hero, the title, two rows, the
/// privacy note, Turn On Notifications filled and Not Now under it. iOS's alert is never drawn
/// here; it comes after Turn On.
struct NotificationPrimerView: View {
    /// True for Turn On Notifications, false for Not Now.
    let onAnswer: (Bool) -> Void

    /// The device by its own name: iPhone, iPad.
    private var device: String { UIDevice.current.localizedModel }

    var body: some View {
        WhatsNewSheet(
            title: Text("Know When a Print Is Done"),
            hero: .init(systemImages: ["bell.badge.fill", "checkmark.circle.fill", "flame.fill"], color: .red),
            features: [
                .init(id: "finished", title: Text("Finished or Stopped"),
                      detail: Text("The moment a print ends, or stops for something that needs you."),
                      systemImage: "bell.badge.fill", color: .red),
                .init(id: "ready", title: Text("Ready to Print"),
                      detail: Text("When the nozzle and bed are hot."),
                      systemImage: "flame.fill", color: Color(Tokens.Color.Printer.heating)),
            ],
            note: .init(Text("Notifications come from this \(device) while Thingforge is open or was just in use. Nothing about your prints passes through anyone's servers."),
                        systemImage: "hand.raised.fill"),
            openTitle: Text("Open"),
            continueTitle: Text("Turn On Notifications"),
            secondary: FlowAction(Text("Not Now")) { onAnswer(false) }
        ) {
            onAnswer(true)
        }
        .accessibilityIdentifier("notification-primer")
    }
}

#if DEBUG
#Preview("Primer · compact") { NotificationPrimerView { _ in } }
#Preview("Primer · expanded") {
    NotificationPrimerView { _ in }
        .environment(\.horizontalSizeClass, .regular)
        .environment(\.workspaceLayout, .expanded)
}
#Preview("Primer · AX5") { NotificationPrimerView { _ in }.dynamicTypeSize(.accessibility5) }
#endif
