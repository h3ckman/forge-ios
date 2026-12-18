// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import PrinterKit
import SwiftUI

// Settings › Printers, adding a printer and a printer's settings at every layout class (D-25),
// at an accessibility size, and in their states, with made-up printers on a made-up network.
// Nothing leaves the preview, and nothing is saved outside it.

private enum SetupPreviewData {
    static let workshop = PrinterRecord(
        name: "Workshop", connection: .init(connector: .moonraker, address: "http://192.0.2.10:7125"),
        machine: MachineDefinition(model: "Ender-3 Pro", buildVolume: BuildVolume(x: 235, y: 235, z: 250), gcodeFlavor: "klipper"),
        hardware: HardwareSnapshot(nozzleDiameter: 0.4, nozzleMaterial: "Brass", loadedMaterial: "PLA", buildPlate: "Textured PEI"))
    static let studio = PrinterRecord(name: "Studio MK4", connection: .init(connector: .octoPrint, address: "octopi.local"),
                                      look: PrinterRecord.Look(color: "teal", symbol: "cube.fill", hero: "color"))

    static let announcements = [
        ServiceAnnouncement(name: "Moonraker @ workshop", service: .moonraker, host: "192.0.2.10", port: 7125),
        ServiceAnnouncement(name: "Moonraker @ garage-pi", service: .moonraker, host: "192.0.2.20", port: 7125),
        ServiceAnnouncement(name: "OctoPrint instance on octopi-2", service: .octoPrint, host: "192.0.2.11", port: 80, txt: ["path": "/"]),
        ServiceAnnouncement(name: "PrusaLink at mini", service: .prusaLink, host: "192.0.2.12", port: 80),
    ]
}

/// A network that answers at once, or a browse iOS doesn't allow, or one where nothing answers.
private struct SetupPreviewNetwork: PrinterDiscovery {
    enum Answer { case printers, blocked, nothing }
    let answer: Answer

    func printers() -> AsyncStream<[DiscoveredPrinter]> {
        AsyncStream { _ in }
    }

    func updates() -> AsyncStream<DiscoveryUpdate> {
        AsyncStream { continuation in
            switch answer {
            case .printers:
                continuation.yield(DiscoveryUpdate(printers: DiscoveredPrinter.merge(SetupPreviewData.announcements), access: .allowed))
            case .blocked: continuation.yield(DiscoveryUpdate(access: .blocked))
            case .nothing: continuation.yield(DiscoveryUpdate(access: .allowed))
            }
        }
    }
}

private struct SetupPreview<Content: View>: View {
    let layout: WorkspaceLayout
    @ViewBuilder var content: Content
    @State private var store = PrinterStore()

    var body: some View {
        content
            .environment(store)
            .environment(\.workspaceLayout, layout)
            .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
    }
}

private struct PrintersPreview: View {
    let layout: WorkspaceLayout
    @State private var library: PrinterLibrary

    init(_ layout: WorkspaceLayout, empty: Bool = false) {
        self.layout = layout
        _library = State(initialValue: empty ? PrinterLibrary(records: [])
            : PrinterLibrary(records: [SetupPreviewData.workshop, SetupPreviewData.studio], selectedID: SetupPreviewData.workshop.id))
    }

    var body: some View {
        SetupPreview(layout: layout) {
            NavigationStack { PrintersView(library: library, discovery: SetupPreviewNetwork(answer: .printers)) }
        }
    }
}

private struct AddPreview: View {
    let layout: WorkspaceLayout
    let answer: SetupPreviewNetwork.Answer
    @State private var library = PrinterLibrary(records: [SetupPreviewData.workshop])

    var body: some View {
        SetupPreview(layout: layout) {
            AddPrinterSheetView(library: library, discovery: SetupPreviewNetwork(answer: answer), patience: .zero)
        }
    }
}

private struct StepPreview: View {
    let layout: WorkspaceLayout
    @State private var draft = PrinterDraft(connector: .octoPrint, address: "octopi-2.local")

    var body: some View {
        SetupPreview(layout: layout) {
            NavigationStack { PrinterConnectionStepView(draft: $draft, id: UUID()) {} }
        }
    }
}

private struct SettingsPreview: View {
    let layout: WorkspaceLayout
    @State private var library = PrinterLibrary(records: [SetupPreviewData.workshop])

    var body: some View {
        SetupPreview(layout: layout) {
            PrinterSettingsSheetView(library: library, record: SetupPreviewData.workshop)
        }
    }
}

#Preview("Printers · compact") { PrintersPreview(.compact) }
#Preview("Printers · medium") { PrintersPreview(.medium) }
#Preview("Printers · expanded") { PrintersPreview(.expanded) }
#Preview("Printers · large") { PrintersPreview(.large) }
#Preview("Printers · compact height") { PrintersPreview(.compact).environment(\.verticalSizeClass, .compact) }
#Preview("Printers · compact · AX5") { PrintersPreview(.compact).dynamicTypeSize(.accessibility5) }
#Preview("Printers · empty · compact") { PrintersPreview(.compact, empty: true) }
#Preview("Printers · empty · expanded") { PrintersPreview(.expanded, empty: true) }

#Preview("Add · found · compact") { AddPreview(layout: .compact, answer: .printers) }
#Preview("Add · found · medium") { AddPreview(layout: .medium, answer: .printers) }
#Preview("Add · found · expanded") { AddPreview(layout: .expanded, answer: .printers) }
#Preview("Add · found · large") { AddPreview(layout: .large, answer: .printers) }
#Preview("Add · found · compact height") { AddPreview(layout: .compact, answer: .printers).environment(\.verticalSizeClass, .compact) }
#Preview("Add · found · compact · AX5") { AddPreview(layout: .compact, answer: .printers).dynamicTypeSize(.accessibility5) }
#Preview("Add · blocked · compact") { AddPreview(layout: .compact, answer: .blocked) }
#Preview("Add · nothing found · compact") { AddPreview(layout: .compact, answer: .nothing) }

#Preview("Connection step · compact") { StepPreview(layout: .compact) }
#Preview("Connection step · expanded") { StepPreview(layout: .expanded) }
#Preview("Connection step · compact · AX5") { StepPreview(layout: .compact).dynamicTypeSize(.accessibility5) }

#Preview("Settings · compact") { SettingsPreview(layout: .compact) }
#Preview("Settings · medium") { SettingsPreview(layout: .medium) }
#Preview("Settings · expanded") { SettingsPreview(layout: .expanded) }
#Preview("Settings · large") { SettingsPreview(layout: .large) }
#Preview("Settings · compact height") { SettingsPreview(layout: .compact).environment(\.verticalSizeClass, .compact) }
#Preview("Settings · compact · AX5") { SettingsPreview(layout: .compact).dynamicTypeSize(.accessibility5) }
#endif
