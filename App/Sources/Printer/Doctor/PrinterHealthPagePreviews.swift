// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import SwiftUI

// Printer Health and the log at every layout class (D-25) and an accessibility size, on the
// doctor's preview printer, whose last print Klipper stopped after a hotend glitch. The real
// checks run on its made-up log; nothing leaves the preview.

private struct DoctorPagePreview: View {
    enum Page { case health, log }
    let page: Page
    let layout: WorkspaceLayout
    @State private var store: PrinterStore?

    var body: some View {
        NavigationStack {
            if let store {
                Group {
                    switch page {
                    case .health: PrinterHealthPageView()
                    case .log: LogTextView(highlight: store.doctor.diagnosis?.findings.first?.evidence.first)
                    }
                }
                .navigationDestination(for: PrinterRoute.self) { route in
                    switch route {
                    case .log(let highlight): LogTextView(highlight: highlight)
                    case .logFile(let name): LogTextView(file: name)
                    default: EmptyView()
                    }
                }
                .environment(store)
            }
        }
        .environment(\.workspaceLayout, layout)
        .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
        .task { store = await PrinterStore.doctorPreview() }
    }
}

#Preview("Health · compact") { DoctorPagePreview(page: .health, layout: .compact) }
#Preview("Health · medium") { DoctorPagePreview(page: .health, layout: .medium) }
#Preview("Health · expanded") { DoctorPagePreview(page: .health, layout: .expanded) }
#Preview("Health · large") { DoctorPagePreview(page: .health, layout: .large) }
#Preview("Health · compact height") {
    DoctorPagePreview(page: .health, layout: .compact).environment(\.verticalSizeClass, .compact)
}
#Preview("Health · compact · AX5") { DoctorPagePreview(page: .health, layout: .compact).dynamicTypeSize(.accessibility5) }
#Preview("Log · compact") { DoctorPagePreview(page: .log, layout: .compact) }
#Preview("Log · medium") { DoctorPagePreview(page: .log, layout: .medium) }
#Preview("Log · expanded") { DoctorPagePreview(page: .log, layout: .expanded) }
#Preview("Log · large") { DoctorPagePreview(page: .log, layout: .large) }
#Preview("Log · compact height") {
    DoctorPagePreview(page: .log, layout: .compact).environment(\.verticalSizeClass, .compact)
}
#Preview("Log · compact · AX5") { DoctorPagePreview(page: .log, layout: .compact).dynamicTypeSize(.accessibility5) }
#endif
