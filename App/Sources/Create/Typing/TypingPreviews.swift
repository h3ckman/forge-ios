// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import SwiftUI

// The typing page (C1) at each layout class and an accessibility size (SWIFTUI-3): empty,
// part-way, a Scan draft, and on a phone on its side.

private struct TypingPreview: View {
    var layout: WorkspaceLayout = .compact
    var session: CaptureSession = .sample()

    var body: some View {
        NavigationStack {
            TypingFormView()
        }
        .environment(CreateFlow(session: session))
        .environment(\.aiServices, AIServices())
        .environment(ProjectsStore.shared)
        .environment(\.workspaceLayout, layout)
        .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
    }
}

private extension CaptureSession {
    static func scanSample() -> CaptureSession {
        let session = CaptureSession()
        session.goal = .scan
        session.description = String(localized: "A vase")
        return session
    }
}

#Preview("Typing · empty") { TypingPreview(session: CaptureSession()) }
#Preview("Typing · part-way") { TypingPreview() }
#Preview("Typing · Scan") { TypingPreview(session: .scanSample()) }
#Preview("Typing · medium") { TypingPreview(layout: .medium) }
#Preview("Typing · expanded") { TypingPreview(layout: .expanded) }
#Preview("Typing · large") { TypingPreview(layout: .large) }
#Preview("Typing · AX5") { TypingPreview().dynamicTypeSize(.accessibility5) }
#Preview("Typing · landscape", traits: .landscapeLeft) { TypingPreview() }
#endif
